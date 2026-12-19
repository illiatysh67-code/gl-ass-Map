import SwiftUI
import MapKit

#if os(iOS)
struct MapCanvas: UIViewRepresentable {
    let controller: MapController
    func makeUIView(context: Context) -> MKMapView { controller.mapView }
    func updateUIView(_ uiView: MKMapView, context: Context) {}
}
#else
struct MapCanvas: NSViewRepresentable {
    let controller: MapController
    func makeNSView(context: Context) -> MKMapView { controller.mapView }
    func updateNSView(_ nsView: MKMapView, context: Context) {}
}
#endif
