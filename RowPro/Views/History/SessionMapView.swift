import SwiftUI
import MapKit

struct SessionMapView: UIViewRepresentable {
    let locationPoints: [LocationPoint]
    @State private var mapType: MKMapType = .standard

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        mapView.showsCompass = true
        mapView.showsScale = true
        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        mapView.removeOverlays(mapView.overlays)
        mapView.removeAnnotations(mapView.annotations)
        mapView.mapType = mapType

        guard locationPoints.count >= 2 else { return }

        let coordinates = locationPoints.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }

        let segmentSize = max(1, locationPoints.count / 50)
        var segmentStart = 0
        while segmentStart < locationPoints.count - 1 {
            let segmentEnd = min(segmentStart + segmentSize, locationPoints.count - 1)
            let segmentCoords = Array(coordinates[segmentStart...segmentEnd])

            let avgSpeed = locationPoints[segmentStart...segmentEnd]
                .map(\.speed)
                .reduce(0, +) / Double(segmentEnd - segmentStart + 1)

            let polyline = SpeedPolyline(coordinates: segmentCoords, count: segmentCoords.count)
            polyline.speed = avgSpeed

            mapView.addOverlay(polyline)
            segmentStart = segmentEnd
        }

        if let first = coordinates.first {
            let startAnnotation = MKPointAnnotation()
            startAnnotation.coordinate = first
            startAnnotation.title = "Départ"
            mapView.addAnnotation(startAnnotation)
        }

        if let last = coordinates.last {
            let endAnnotation = MKPointAnnotation()
            endAnnotation.coordinate = last
            endAnnotation.title = "Arrivée"
            mapView.addAnnotation(endAnnotation)
        }

        let rect = mapView.overlays.reduce(MKMapRect.null) { $0.union($1.boundingMapRect) }
        let padded = rect.insetBy(dx: -rect.size.width * 0.1, dy: -rect.size.height * 0.1)
        mapView.setVisibleMapRect(padded, animated: false)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator: NSObject, MKMapViewDelegate {
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let polyline = overlay as? SpeedPolyline {
                let renderer = MKPolylineRenderer(polyline: polyline)
                renderer.strokeColor = polyline.color
                renderer.lineWidth = 4
                renderer.lineCap = .round
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard !annotation.isKind(of: MKUserLocation.self) else { return nil }

            let identifier = "pin"
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? MKMarkerAnnotationView
                ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: identifier)

            view.annotation = annotation
            if annotation.title == "Départ" {
                view.markerTintColor = .systemGreen
                view.glyphImage = UIImage(systemName: "play.fill")
            } else {
                view.markerTintColor = .systemRed
                view.glyphImage = UIImage(systemName: "flag.checkered")
            }
            return view
        }
    }
}

class SpeedPolyline: MKPolyline {
    var speed: Double = 0

    var color: UIColor {
        let maxSpeed: Double = 20.0
        let ratio = min(speed / maxSpeed, 1.0)
        if ratio < 0.5 {
            return UIColor(red: ratio * 2, green: 1.0, blue: 0, alpha: 1.0)
        } else {
            return UIColor(red: 1.0, green: 2.0 * (1.0 - ratio), blue: 0, alpha: 1.0)
        }
    }
}

struct MapTypeToggle: View {
    @Binding var mapType: MKMapType

    var body: some View {
        Picker("Vue", selection: $mapType) {
            Text("Standard").tag(MKMapType.standard)
            Text("Satellite").tag(MKMapType.satellite)
            Text("Hybride").tag(MKMapType.hybrid)
        }
        .pickerStyle(.segmented)
    }
}
