import SwiftUI
import MapKit

struct ContentView: View {
    @State private var controller = MapController()

    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("mapStyle") private var mapStyle = "standard"
    @AppStorage("showTraffic") private var showTraffic = false
    @AppStorage("showBuildings") private var showBuildings = true

    @State private var query = ""
    @State private var results: [MKMapItem] = []
    @State private var selected: MKMapItem?
    @State private var pitch: Double = 60
    @State private var routeInfo: String?
    @State private var showSettings = false

    var body: some View {
        ZStack {
            MapCanvas(controller: controller)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                searchBar
                if !results.isEmpty { resultsList }
                Spacer()
                if let selected { selectedCard(selected) }
                controls
            }
            .padding()
        }
        .onAppear(perform: configure)
        .onChange(of: appearance) { value in controller.applyAppearance(value) }
        .onChange(of: mapStyle) { value in controller.setStyle(value) }
        .onChange(of: showTraffic) { value in controller.setTraffic(value) }
        .onChange(of: showBuildings) { value in controller.setBuildings(value) }
        .onChange(of: pitch) { value in controller.setPitch(value, animated: false) }
        .sheet(isPresented: $showSettings) { SettingsView() }
    }

    // MARK: Setup

    private func configure() {
        controller.onSearchResults = { items in results = items }
        controller.onRouteInfo = { info in routeInfo = info }
        controller.applyAppearance(appearance)
        controller.setStyle(mapStyle)
        controller.setTraffic(showTraffic)
        controller.setBuildings(showBuildings)
        controller.setPitch(pitch, animated: false)
        controller.locateMe()
    }

    // MARK: Search

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search places", text: $query)
                .textFieldStyle(.plain)
                .onSubmit { runSearch() }
            if !query.isEmpty {
                Button { clearAll() } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
            Button { showSettings = true } label: {
                Image(systemName: "gearshape.fill")
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .glassCard()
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

    private func selectedCard(_ item: MKMapItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name ?? "Selected place")
                        .font(.headline)
                        .lineLimit(1)
                    if let routeInfo {
                        Text(routeInfo)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button { clearAll() } label: {
                    Image(systemName: "xmark.circle.fill").font(.title3)
                }
                .buttonStyle(.plain)
            }
            HStack {
                directionButton("Drive", "car.fill", .automobile, item)
                directionButton("Walk", "figure.walk", .walking, item)
                directionButton("Transit", "tram.fill", .transit, item)
            }
        }
        .padding(14)
        .glassCard()
    }

    private func directionButton(_ title: String, _ icon: String,
                                 _ type: MKDirectionsTransportType,
                                 _ item: MKMapItem) -> some View {
        Button {
            controller.route(to: item, transport: type)
        } label: {
            Label(title, systemImage: icon).frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
    }

    // MARK: Controls

    private var controls: some View {
        HStack(spacing: 14) {
            Image(systemName: "cube").foregroundStyle(.secondary)
            Slider(value: $pitch, in: 0...75)
            Text("\(Int(pitch))°")
                .font(.caption.monospacedDigit())
                .frame(width: 36)
            Menu {
                ForEach(MapStyleOption.all) { style in
                    Button(style.title) { mapStyle = style.id }
                }
            } label: {
                Image(systemName: "square.2.layers.3d")
            }
            Button { controller.locateMe() } label: {
                Image(systemName: "location.fill")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassCard()
    }

    // MARK: Actions

    private func runSearch() {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        selected = nil
        controller.search(text)
    }

    private func select(_ item: MKMapItem) {
        selected = item
        results = []
        controller.focus(on: item)
    }

    private func clearAll() {
        query = ""
        results = []
        selected = nil
        routeInfo = nil
        controller.clearRoute()
        controller.clearSearch()
    }
}
