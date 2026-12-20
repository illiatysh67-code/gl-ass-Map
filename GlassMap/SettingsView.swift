import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("mapStyle") private var mapStyle = "standard"
    @AppStorage("showTraffic") private var showTraffic = false
    @AppStorage("showBuildings") private var showBuildings = true
    @AppStorage("voiceGuidance") private var voiceGuidance = true
    @AppStorage("liquidGlass") private var liquidGlass = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Theme", selection: $appearance) {
                        Text("Match Device").tag("system")
                        Text("Light").tag("light")
                        Text("Dark").tag("dark")
                    }
                }
                Section("Map") {
                    Picker("Style", selection: $mapStyle) {
                        ForEach(MapStyleOption.all) { Text($0.title).tag($0.id) }
                    }
                    Toggle("Traffic", isOn: $showTraffic)
                    Toggle("3D Buildings", isOn: $showBuildings)
                    Toggle("Voice Directions", isOn: $voiceGuidance)
                }
                Section {
                    Toggle("Liquid Glass", isOn: $liquidGlass)
                } header: {
                    Text("Interface")
                } footer: {
                    Text("Liquid Glass needs iOS 26 or macOS 26 and later. Older systems use a frosted material.")
                }
                Section("About") {
                    LabeledContent("Version", value: "1.0")
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
