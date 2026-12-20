import MapKit
import CoreLocation
import AVFoundation
#if os(iOS)
import UIKit
typealias PColor = UIColor
#else
import AppKit
typealias PColor = NSColor
#endif

struct MapStyleOption: Identifiable {
    let id: String
    let title: String
    let type: MKMapType

    static let all: [MapStyleOption] = [
        MapStyleOption(id: "standard", title: "Standard", type: .standard),
        MapStyleOption(id: "satellite", title: "Satellite", type: .satellite),
        MapStyleOption(id: "hybrid", title: "Hybrid", type: .hybrid),
        MapStyleOption(id: "flyover", title: "3D Flyover", type: .satelliteFlyover),
    ]
}

struct NavigationState {
    var currentInstruction: String
    var nextInstruction: String?
    var remainingKm: Double
    var minutesLeft: Int
    var arrival: Date
}

/// Owns the MKMapView, routes, location, voice guidance, re-routing and the Live Activity.
final class MapController: NSObject, MKMapViewDelegate, CLLocationManagerDelegate {
    let mapView = MKMapView()
    private let locationManager = CLLocationManager()
    private let speaker = AVSpeechSynthesizer()
    private lazy var arrowImage: PlatformImage? = MarkerRenderer.arrowImage()
    #if os(iOS)
    private let liveActivity = NavigationLiveActivity()
    private var liveActivityStarted = false
    #endif

    var voiceEnabled = true

    var onSearchResults: (([MKMapItem]) -> Void)?
    var onRoutes: (([MKRoute], Int) -> Void)?
    var onRouteError: ((String) -> Void)?
    var onNavigation: ((NavigationState?) -> Void)?
    var onLocation: ((CLLocation) -> Void)?
    var onHeading: ((Double) -> Void)?

    private(set) var routes: [MKRoute] = []
    private(set) var selectedRouteIndex = 0
    private(set) var isNavigating = false

    private var stepIndex = 0
    private var spokenSteps = Set<Int>()
    private var lastLocation: CLLocation?
    private var didReportLocation = false
    private var destinationItem: MKMapItem?
    private var transportType: MKDirectionsTransportType = .automobile
    private var offRouteCount = 0
    private var lastReroute = Date.distantPast

    override init() {
        super.init()
        mapView.delegate = self
        mapView.showsCompass = false   // our own compass button sits in the side column
        mapView.showsScale = true
        mapView.showsBuildings = true
        mapView.showsUserLocation = true
        mapView.isPitchEnabled = true
        mapView.isRotateEnabled = true
        mapView.pointOfInterestFilter = .includingAll
        mapView.camera = MKMapCamera(
            lookingAtCenter: CLLocationCoordinate2D(latitude: 20, longitude: 0),
            fromDistance: 18_000_000, pitch: 0, heading: 0)

        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.activityType = .automotiveNavigation
        #if os(iOS)
        locationManager.requestAlwaysAuthorization()
        #else
        locationManager.requestWhenInUseAuthorization()
        #endif
        locationManager.startUpdatingLocation()
    }

    // MARK: Appearance and settings

    func applyAppearance(_ raw: String) {
        #if os(iOS)
        switch raw {
        case "light": mapView.overrideUserInterfaceStyle = .light
        case "dark": mapView.overrideUserInterfaceStyle = .dark
        default: mapView.overrideUserInterfaceStyle = .unspecified
        }
        #else
        switch raw {
        case "light": mapView.appearance = NSAppearance(named: .aqua)
        case "dark": mapView.appearance = NSAppearance(named: .darkAqua)
        default: mapView.appearance = nil
        }
        #endif
    }

    func setStyle(_ id: String) {
        mapView.mapType = MapStyleOption.all.first { $0.id == id }?.type ?? .standard
    }

    func setTraffic(_ on: Bool) { mapView.showsTraffic = on }
    func setBuildings(_ on: Bool) { mapView.showsBuildings = on }

    // MARK: Camera

    func setPitch(_ pitch: Double, animated: Bool = true) {
        let camera = MKMapCamera(
            lookingAtCenter: mapView.centerCoordinate,
            fromDistance: mapView.camera.centerCoordinateDistance,
            pitch: CGFloat(pitch),
            heading: mapView.camera.heading)
        mapView.setCamera(camera, animated: animated)
    }

    func zoom(by factor: Double) {
        let camera = mapView.camera
        let distance = max(150, camera.centerCoordinateDistance * factor)
        mapView.setCamera(
            MKMapCamera(lookingAtCenter: mapView.centerCoordinate,
                        fromDistance: distance,
                        pitch: camera.pitch,
                        heading: camera.heading),
            animated: true)
    }

    func resetNorth() {
        let camera = MKMapCamera(
            lookingAtCenter: mapView.centerCoordinate,
            fromDistance: mapView.camera.centerCoordinateDistance,
            pitch: mapView.camera.pitch,
            heading: 0)
        mapView.setCamera(camera, animated: true)
    }

    func locateMe() {
        mapView.setUserTrackingMode(.follow, animated: true)
    }

    // MARK: Search

    func search(_ text: String) {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = text
        request.region = mapView.region
        MKLocalSearch(request: request).start { [weak self] response, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                let items = response?.mapItems ?? []
                self.clearSearch()
                let pins = items.map { self.pin(for: $0) }
                self.mapView.addAnnotations(pins)
                if !pins.isEmpty {
                    self.mapView.showAnnotations(pins, animated: true)
                }
                self.onSearchResults?(items)
            }
        }
    }

    func focus(on item: MKMapItem) {
        clearSearch()
        let pin = pin(for: item)
        mapView.addAnnotation(pin)
        mapView.setCamera(
            MKMapCamera(lookingAtCenter: pin.coordinate, fromDistance: 900, pitch: 60, heading: 0),
            animated: true)
    }

    func clearSearch() {
        mapView.removeAnnotations(mapView.annotations.filter { !($0 is MKUserLocation) })
    }

    private func pin(for item: MKMapItem) -> MKPointAnnotation {
        let pin = MKPointAnnotation()
        pin.coordinate = item.placemark.coordinate
        pin.title = item.name
        return pin
    }

    // MARK: Routes (several options per request)

    func requestRoutes(to item: MKMapItem, transport: MKDirectionsTransportType, fitMap: Bool = true) {
        destinationItem = item
        transportType = transport
        clearRoute()
        let request = MKDirections.Request()
        request.source = MKMapItem.forCurrentLocation()
        request.destination = item
        request.transportType = transport
        request.requestsAlternateRoutes = true
        MKDirections(request: request).calculate { [weak self] response, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                let found = response?.routes ?? []
                guard !found.isEmpty else {
                    self.onRouteError?("No route found for this mode")
                    return
                }
                self.routes = found
                self.selectedRouteIndex = 0
                self.drawRoutes()

                if fitMap {
                    #if os(iOS)
                    let padding = UIEdgeInsets(top: 140, left: 60, bottom: 340, right: 60)
                    #else
                    let padding = NSEdgeInsets(top: 140, left: 60, bottom: 340, right: 60)
                    #endif
                    self.mapView.setVisibleMapRect(found[0].polyline.boundingMapRect,
                                                   edgePadding: padding, animated: true)
                }

                if self.isNavigating {
                    // Re-route in progress: continue guidance on the new route.
                    self.stepIndex = self.firstInstructionIndex(in: found[0])
                    self.spokenSteps.removeAll()
                    self.speak("Recalculating")
                    self.emitNavigation()
                }
                self.onRoutes?(found, 0)
            }
        }
    }

    func selectRoute(at index: Int) {
        guard routes.indices.contains(index) else { return }
        selectedRouteIndex = index
        drawRoutes()
        onRoutes?(routes, index)
    }

    func clearRoute() {
        routes = []
        selectedRouteIndex = 0
        mapView.removeOverlays(mapView.overlays)
        onRoutes?([], 0)
    }

    private func drawRoutes() {
        mapView.removeOverlays(mapView.overlays)
        for (index, route) in routes.enumerated() where index != selectedRouteIndex {
            mapView.addOverlay(route.polyline, level: .aboveRoads)
        }
        if routes.indices.contains(selectedRouteIndex) {
            mapView.addOverlay(routes[selectedRouteIndex].polyline, level: .aboveRoads)
        }
    }

    // MARK: Navigation

    /// Size of the location arrow in points: small while exploring, larger while navigating.
    private var markerSize: CGFloat { isNavigating ? 64 : 36 }

    func updateUserMarker() {
        let size = markerSize
        mapView.view(for: mapView.userLocation)?.frame = CGRect(x: 0, y: 0, width: size, height: size)
    }

    func startNavigation() {
        guard routes.indices.contains(selectedRouteIndex) else { return }
        isNavigating = true
        updateUserMarker()
        stepIndex = firstInstructionIndex(in: routes[selectedRouteIndex])
        spokenSteps.removeAll()
        #if os(iOS)
        mapView.setUserTrackingMode(.followWithHeading, animated: true)
        #else
        mapView.setUserTrackingMode(.follow, animated: true)
        #endif
        #if os(iOS)
        configureAudioSession()
        if let loc = lastLocation {
            mapView.setCamera(
                MKMapCamera(lookingAtCenter: loc.coordinate, fromDistance: 350, pitch: 60,
                            heading: max(loc.course, 0)),
                animated: true)
        }
        locationManager.allowsBackgroundLocationUpdates = true
        locationManager.pausesLocationUpdatesAutomatically = false
        locationManager.showsBackgroundLocationIndicator = true
        #endif
        emitNavigation()
    }

    func stopNavigation() {
        isNavigating = false
        updateUserMarker()
        spokenSteps.removeAll()
        destinationItem = nil
        speaker.stopSpeaking(at: .immediate)
        mapView.setUserTrackingMode(.none, animated: true)
        #if os(iOS)
        locationManager.allowsBackgroundLocationUpdates = false
        if liveActivityStarted {
            liveActivity.end()
            liveActivityStarted = false
        }
        #endif
        onNavigation?(nil)
    }

    private func firstInstructionIndex(in route: MKRoute) -> Int {
        route.steps.firstIndex(where: { !$0.instructions.isEmpty }) ?? 0
    }

    #if os(iOS)
    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers])
        try? session.setActive(true)
    }
    #endif

    private func speak(_ text: String) {
        guard voiceEnabled, !text.isEmpty else { return }
        speaker.speak(AVSpeechUtterance(string: text))
    }

    /// Distance from the last known location to the end of a step's maneuver point.
    private func stepEndDistance(_ step: MKRoute.Step) -> Double? {
        guard let location = lastLocation, step.polyline.pointCount > 0 else { return nil }
        let end = step.polyline.points()[step.polyline.pointCount - 1].coordinate
        return location.distance(from: CLLocation(latitude: end.latitude, longitude: end.longitude))
    }

    private func advanceStep() {
        guard routes.indices.contains(selectedRouteIndex) else { return }
        let steps = routes[selectedRouteIndex].steps
        while stepIndex < steps.count - 1 {
            guard let distance = stepEndDistance(steps[stepIndex]), distance < 35 else { break }
            stepIndex += 1
        }
    }

    /// Distance in meters from a location to the closest point of the selected route.
    private func distanceToRoute(_ location: CLLocation) -> Double {
        let polyline = routes[selectedRouteIndex].polyline
        let point = MKMapPoint(location.coordinate)
        let points = polyline.points()
        var best = Double.greatestFiniteMagnitude
        for i in 0..<polyline.pointCount {
            best = min(best, point.distance(to: points[i]))
        }
        return best
    }

    /// Re-routes after several consecutive off-route readings, at most every 20 seconds.
    private func rerouteIfOffRoute(_ location: CLLocation) {
        guard routes.indices.contains(selectedRouteIndex), let destinationItem else { return }
        if distanceToRoute(location) > 60 {
            offRouteCount += 1
        } else {
            offRouteCount = 0
        }
        guard offRouteCount >= 3, Date().timeIntervalSince(lastReroute) > 20 else { return }
        lastReroute = Date()
        offRouteCount = 0
        requestRoutes(to: destinationItem, transport: transportType, fitMap: false)
    }

    private func emitNavigation() {
        guard isNavigating, routes.indices.contains(selectedRouteIndex) else { return }
        let route = routes[selectedRouteIndex]
        let steps = route.steps
        guard !steps.isEmpty else { return }

        let current = steps.indices.first(where: { $0 >= stepIndex && !steps[$0].instructions.isEmpty })
        let currentText = current.map { steps[$0].instructions } ?? "Continue straight"

        var nextText: String?
        if let current,
           let next = steps.indices.first(where: { $0 > current && !steps[$0].instructions.isEmpty }) {
            nextText = steps[next].instructions
        }

        // Voice: announce each upcoming maneuver once, about 300 m before it.
        if let current, !spokenSteps.contains(current),
           let distance = stepEndDistance(steps[current]), distance < 300 {
            spokenSteps.insert(current)
            speak(steps[current].instructions)
        }

        let remaining = steps.dropFirst(stepIndex).reduce(0.0) { $0 + $1.distance }
        let fraction = route.distance > 0 ? min(remaining / route.distance, 1) : 0
        let seconds = route.expectedTravelTime * fraction

        let state = NavigationState(
            currentInstruction: currentText,
            nextInstruction: nextText,
            remainingKm: remaining / 1000,
            minutesLeft: Int(seconds / 60),
            arrival: Date().addingTimeInterval(seconds))

        onNavigation?(state)

        #if os(iOS)
        if liveActivityStarted {
            liveActivity.update(state)
        } else {
            liveActivity.start(destination: destinationItem?.name ?? "Destination", state: state)
            liveActivityStarted = true
        }
        #endif
    }

    // MARK: CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        lastLocation = location
        if !didReportLocation {
            didReportLocation = true
            onLocation?(location)
            mapView.setCamera(
                MKMapCamera(lookingAtCenter: location.coordinate, fromDistance: 700, pitch: 45, heading: 0),
                animated: true)
            mapView.setUserTrackingMode(.follow, animated: true)
        }
        guard isNavigating else { return }
        advanceStep()
        rerouteIfOffRoute(location)
        emitNavigation()
    }

    // MARK: MKMapViewDelegate

    func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
        onHeading?(mapView.camera.heading)
    }


    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        let renderer = MKPolylineRenderer(overlay: overlay)
        let isSelected = routes.indices.contains(selectedRouteIndex)
            && overlay === routes[selectedRouteIndex].polyline
        renderer.strokeColor = isSelected
            ? PColor(red: 0.55, green: 0.80, blue: 1.0, alpha: 1)
            : PColor(white: 0.6, alpha: 0.7)
        renderer.lineWidth = isSelected ? 7 : 5
        renderer.lineCap = .round
        return renderer
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        guard annotation is MKUserLocation else { return nil }
        let identifier = "userArrow"
        let view = mapView.dequeueReusableAnnotationView(withIdentifier: identifier)
            ?? MKAnnotationView(annotation: annotation, reuseIdentifier: identifier)
        view.annotation = annotation
        view.image = arrowImage
        view.canShowCallout = false
        let size = markerSize
        view.frame = CGRect(x: 0, y: 0, width: size, height: size)
        return view
    }
}
