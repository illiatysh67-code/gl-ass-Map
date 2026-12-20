import SwiftUI
import MapKit

/// Hashable travel modes for the Picker (MKDirectionsTransportType is not Hashable).
enum TravelMode: String, CaseIterable, Hashable {
    case drive, transit, walk

    var transport: MKDirectionsTransportType {
        switch self {
        case .drive: return .automobile
        case .transit: return .transit
        case .walk: return .walking
        }
    }
}

/// Which bottom panel is showing.
private enum Panel: Hashable {
    case explore, place, route, navigation
}

struct ContentView: View {
    @State private var controller = MapController()

    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("mapStyle") private var mapStyle = "standard"
    @AppStorage("showTraffic") private var showTraffic = false
    @AppStorage("showBuildings") private var showBuildings = true
    @AppStorage("voiceGuidance") private var voiceGuidance = true

    @State private var query = ""
    @State private var searching = false
    @FocusState private var searchFocused: Bool
    @State private var results: [MKMapItem] = []
    @State private var place: MKMapItem?
    @State private var routes: [MKRoute] = []
    @State private var routeIndex = 0
    @State private var routeError: String?
    @State private var travelMode: TravelMode = .drive
    @State private var navigation: NavigationState?
    @State private var report: WeatherReport?
    @State private var pitch: Double = 60
    @State private var heading: Double = 0
    @State private var showSettings = false
    @State private var showForecast = false

    private var panel: Panel {
        if navigation != nil { return .navigation }
        if !routes.isEmpty { return .route }
        if place != nil { return .place }
        return .explore
    }

    var body: some View {
        ZStack {
            MapCanvas(controller: controller)
                .ignoresSafeArea()

            VStack(spacing: 10) {
                if panel == .navigation {
                    navigationBanner
                        .transition(.move(edge: .top).combined(with: .opacity))
                } else {
                    searchHeader
                }

                Spacer()

                HStack(alignment: .bottom) {
                    Spacer()
                    if panel == .explore || panel == .navigation {
                        sideColumn
                            .transition(.opacity)
                    }
                }

                bottomPanel
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .animation(.spring(response: 0.3, dampingFraction: 0.85), value: panel)
            .animation(.easeOut(duration: 0.2), value: searching)
        }
        .onAppear(perform: configure)
        .onChange(of: appearance) { value in controller.applyAppearance(value) }
        .onChange(of: mapStyle) { value in controller.setStyle(value) }
        .onChange(of: showTraffic) { value in controller.setTraffic(value) }
        .onChange(of: showBuildings) { value in controller.setBuildings(value) }
        .onChange(of: voiceGuidance) { value in controller.voiceEnabled = value }
        .onChange(of: pitch) { value in controller.setPitch(value, animated: false) }
        .onChange(of: travelMode) { _ in
            if let place { requestRoutes(place) }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showForecast) { WeatherForecastView(report: report) }
    }

    // MARK: Setup

    private func configure() {
        controller.onSearchResults = { items in results = items }
        controller.onRoutes = { list, index in
            routes = list
            routeIndex = index
            if !list.isEmpty { routeError = nil }
        }
        controller.onRouteError = { message in routeError = message }
        controller.onNavigation = { state in navigation = state }
        controller.onHeading = { value in heading = value }
        controller.onLocation = { location in
            Task { @MainActor in
                do {
                    report = try await WeatherService.fetch(
                        latitude: location.coordinate.latitude,
                        longitude: location.coordinate.longitude)
                } catch {
                    report = nil
                }
            }
        }
        controller.applyAppearance(appearance)
        controller.setStyle(mapStyle)
        controller.setTraffic(showTraffic)
        controller.setBuildings(showBuildings)
        controller.voiceEnabled = voiceGuidance
        controller.setPitch(pitch, animated: false)
        controller.locateMe()
    }

    // MARK: Top search header (weather chip replaces the Google logo)

    private var searchHeader: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button { showForecast = true } label: {
                    weatherChip
                }
                .buttonStyle(.plain)

                if searching {
                    TextField("Search here", text: $query)
                        .textFieldStyle(.plain)
                        .focused($searchFocused)
                        .onSubmit { runSearch(query) }
                    Button { stopSearch() } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                } else {
                    Button { startSearch() } label: {
                        Text("Search here")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .glassCard(radius: 30)

            if searching {
                if !results.isEmpty {
                    resultsList
                } else {
                    quickChips
                }
            }
        }
    }

    private var weatherChip: some View {
        HStack(spacing: 6) {
            Image(systemName: report?.current.symbol ?? "cloud.fill")
                .foregroundStyle(Theme.accent)
            Text(report.map { "\(Int($0.current.temperature.rounded()))°" } ?? "--°")
                .font(.subheadline.bold())
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Theme.accent.opacity(0.2), in: Capsule())
    }

    private var quickChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(["Restaurants", "Coffee", "Gas", "Groceries", "Parking"], id: \.self) { term in
                    Button { runSearch(term) } label: {
                        Text(term)
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                    .glassCard(radius: 30, interactive: true)
                }
            }
        }
    }

    private var resultsList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(results, id: \.self) { item in
                    Button { select(item) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name ?? "Place").font(.headline)
                            if let subtitle = item.placemark.title {
                                Text(subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                    Divider()
                }
            }
            .padding(12)
        }
        .frame(maxHeight: 280)
        .glassCard()
    }

    // MARK: Right-side column: compass, 3D slider, map style, locate

    private var sideColumn: some View {
        VStack(spacing: 10) {
            Button { controller.resetNorth() } label: {
                Text("N")
                    .font(.caption.bold())
                    .foregroundStyle(.red)
                    .rotationEffect(.degrees(-heading))
                    .animation(.easeOut(duration: 0.2), value: heading)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .glassCard(radius: 20, interactive: true)

            VStack(spacing: 4) {
                Text("3D")
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)
                Slider(value: $pitch, in: 0...75)
                    .frame(width: 110)
                    .rotationEffect(.degrees(-90))
                    .frame(width: 26, height: 110)
                Text("\(Int(pitch))°")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 8)
            .glassCard(radius: 18)

            Menu {
                ForEach(MapStyleOption.all) { style in
                    Button(style.title) { mapStyle = style.id }
                }
            } label: {
                Image(systemName: "square.2.layers.3d")
                    .font(.body)
                    .frame(width: 40, height: 40)
            }
            .glassCard(radius: 20, interactive: true)

            Button { controller.locateMe() } label: {
                Image(systemName: "location.fill")
                    .font(.body)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .glassCard(radius: 20, interactive: true)
        }
    }

    // MARK: Bottom panel

    private var bottomPanel: some View {
        Group {
            switch panel {
            case .explore:
                tabRow
            case .navigation:
                navigationBar
            case .route:
                routePanel
            case .place:
                if let place {
                    placeCard(place)
                }
            }
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    /// Smaller iOS 26-style tab pill with a round search button, both Liquid Glass.
    private var tabRow: some View {
        HStack {
            GlassGroup(spacing: 10) {
                HStack(spacing: 10) {
                    HStack(spacing: 4) {
                        tabButton("Explore", "map.fill", selected: true) {}
                        tabButton("Settings", "gearshape.fill", selected: false) {
                            showSettings = true
                        }
                    }
                    .padding(5)
                    .glassCard(radius: 26, interactive: true)

                    Button { startSearch() } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 17, weight: .semibold))
                            .frame(width: 46, height: 46)
                    }
                    .buttonStyle(.plain)
                    .glassCard(radius: 23, interactive: true)
                }
            }
            Spacer()
        }
    }

    private func tabButton(_ title: String, _ icon: String, selected: Bool,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                Text(title)
                    .font(.caption2.weight(.medium))
            }
            .foregroundStyle(selected ? Theme.accent : Color.secondary)
            .frame(width: 76, height: 40)
            .background(selected ? Theme.accent.opacity(0.18) : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func placeCard(_ item: MKMapItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name ?? "Place")
                        .font(.title3.bold())
                        .lineLimit(1)
                    if let address = item.placemark.title {
                        Text(address)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
                Spacer()
                Button { clearAll() } label: {
                    Image(systemName: "xmark.circle.fill").font(.title2)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
            if let routeError {
                Text(routeError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Button { requestRoutes(item) } label: {
                Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                    .font(.headline)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .background(Theme.accent, in: Capsule())
            .buttonStyle(.plain)
        }
        .padding(16)
        .glassCard()
    }

    private var routePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(place?.name ?? "Route")
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                Button { clearAll() } label: {
                    Image(systemName: "xmark.circle.fill").font(.title2)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }

            Picker("Mode", selection: $travelMode) {
                Label("Drive", systemImage: "car.fill").tag(TravelMode.drive)
                Label("Transit", systemImage: "tram.fill").tag(TravelMode.transit)
                Label("Walk", systemImage: "figure.walk").tag(TravelMode.walk)
            }
            .pickerStyle(.segmented)

            ScrollView {
                VStack(spacing: 6) {
                    ForEach(Array(routes.enumerated()), id: \.offset) { index, route in
                        routeRow(route, index: index)
                    }
                }
            }
            .frame(maxHeight: 200)

            Button { controller.startNavigation() } label: {
                Label("Start", systemImage: "location.north.fill")
                    .font(.headline)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .background(Theme.accent, in: Capsule())
            .buttonStyle(.plain)
        }
        .padding(16)
        .glassCard()
    }

    private func routeRow(_ route: MKRoute, index: Int) -> some View {
        Button { controller.selectRoute(at: index) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(durationText(route.expectedTravelTime))
                        .font(.title3.bold())
                        .foregroundStyle(index == routeIndex ? Theme.accent : Color.primary)
                    Text("Route \(index + 1)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(String(format: "%.1f km", route.distance / 1000))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .background(
                index == routeIndex ? Theme.accent.opacity(0.2) : Color.clear,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Navigation UI

    private var navigationBanner: some View {
        VStack(spacing: 8) {
            HStack(spacing: 14) {
                Image(systemName: maneuverIcon(navigation?.currentInstruction ?? ""))
                    .font(.largeTitle.bold())
                    .foregroundStyle(.black)
                Text(navigation?.currentInstruction ?? "")
                    .font(.title3.bold())
                    .foregroundStyle(.black)
                    .lineLimit(2)
                Spacer()
            }
            .padding(16)
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

            if let next = navigation?.nextInstruction {
                HStack {
                    Text("Then").font(.subheadline.bold())
                    Image(systemName: maneuverIcon(next))
                    Text(next).lineLimit(1)
                    Spacer()
                }
                .padding(12)
                .glassCard(radius: 16)
            }
        }
    }

    private var navigationBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(navigation?.arrival.formatted(date: .omitted, time: .shortened) ?? "")
                    .font(.title2.bold())
                    .foregroundStyle(Theme.accent)
                Text("\(navigation?.minutesLeft ?? 0) min · \(String(format: "%.1f km", navigation?.remainingKm ?? 0))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button { clearAll() } label: {
                Text("Exit")
                    .font(.headline)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 26)
                    .padding(.vertical, 12)
            }
            .background(Theme.accent, in: Capsule())
            .buttonStyle(.plain)
        }
        .padding(16)
        .glassCard()
    }

    // MARK: Actions

    private func startSearch() {
        searching = true
        DispatchQueue.main.async { searchFocused = true }
    }

    private func stopSearch() {
        searching = false
        searchFocused = false
        query = ""
        results = []
        controller.clearSearch()
    }

    private func runSearch(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        query = trimmed
        searchFocused = false
        place = nil
        routes = []
        controller.clearRoute()
        controller.search(trimmed)
    }

    private func select(_ item: MKMapItem) {
        place = item
        results = []
        searching = false
        searchFocused = false
        routeError = nil
        controller.focus(on: item)
    }

    private func requestRoutes(_ item: MKMapItem) {
        routeError = nil
        controller.requestRoutes(to: item, transport: travelMode.transport)
    }

    private func clearAll() {
        query = ""
        searching = false
        searchFocused = false
        results = []
        place = nil
        routes = []
        routeError = nil
        controller.stopNavigation()
        controller.clearRoute()
        controller.clearSearch()
    }

    // MARK: Helpers

    private func durationText(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        return minutes >= 60 ? "\(minutes / 60) hr \(minutes % 60) min" : "\(minutes) min"
    }

    private func maneuverIcon(_ text: String) -> String {
        let t = text.lowercased()
        if t.contains("u-turn") || t.contains("turn around") { return "arrow.uturn.up" }
        if t.contains("left") { return "arrow.turn.up.left" }
        if t.contains("right") { return "arrow.turn.up.right" }
        return "arrow.up"
    }
}
