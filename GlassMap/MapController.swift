import MapKit
import CoreLocation

struct MapStyleOption: Identifiable {
    let id: String
    let title: String
    let type: MKMapType

    static let all: [MapStyleOption] = [
        MapStyleOption(id: "standard", title: "Standard", type: .standard),
        MapStyleOption(id: "satellite", title: "Satellite", type: .satellite),
        MapStyleOption(id: "hybrid", title: "Hybrid", type: .hybrid),
        MapStyleOption(id: "flyover", title: "3D Flyover", type: .satelliteFlyover),
        MapStyleOption(id: "hybridFlyover", title: "Hybrid 3D", type: .hybridFlyover)
    ]
}

/// Owns the MKMapView and everything that happens on it.
/// Shared by iOS and macOS.
final class MapController: NSObject, MKMapViewDelegate {
    let mapView = MKMapView()
    private let locationManager = CLLocationManager()

    var onSearchResults: (([MKMapItem]) -> Void)?
    var onRouteInfo: ((String?) -> Void)?

    override init() {
        super.init()
        mapView.delegate = self
        mapView.showsCompass = true
        mapView.showsScale = true
        mapView.showsBuildings = true
        mapView.showsUserLocation = true
        mapView.isPitchEnabled = true
        mapView.isRotateEnabled = true
        mapView.pointOfInterestFilter = .includingAll
        mapView.camera = MKMapCamera(
            lookingAtCenter: CLLocationCoordinate2D(latitude: 20, longitude: 0),
            fromDistance: 18_000_000, pitch: 0, heading: 0)
        locationManager.requestWhenInUseAuthorization()
    }

    // MARK: Appearance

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
            MKMapCamera(lookingAtCenter: pin.coordinate, fromDistance: 1500, pitch: 60, heading: 0),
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

    // MARK: Directions

    func route(to item: MKMapItem, transport: MKDirectionsTransportType) {
        let request = MKDirections.Request()
        request.source = MKMapItem.forCurrentLocation()
        request.destination = item
        request.transportType = transport
        MKDirections(request: request).calculate { [weak self] response, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                guard let route = response?.routes.first else {
                    self.onRouteInfo?("No route found")
                    return
                }
                self.clearRoute()
                self.mapView.addOverlay(route.polyline, level: .aboveRoads)
                self.mapView.setVisibleMapRect(route.polyline.boundingMapRect, animated: true)
                let minutes = Int(route.expectedTravelTime / 60)
                let km = route.distance / 1000
                self.onRouteInfo?(String(format: "%d min · %.1f km", minutes, km))
            }
        }
    }

    func clearRoute() {
        mapView.removeOverlays(mapView.overlays)
        onRouteInfo?(nil)
    }

    // MARK: MKMapViewDelegate

    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        let renderer = MKPolylineRenderer(overlay: overlay)
        #if os(iOS)
        renderer.strokeColor = .systemBlue
        #else
        renderer.strokeColor = .systemBlue
        #endif
        renderer.lineWidth = 6
        return renderer
    }
}
