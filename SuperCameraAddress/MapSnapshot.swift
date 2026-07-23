import MapKit
import UIKit

/// 撮影地点のピン付きミニ地図をオンデバイスで生成する。
enum MapSnapshot {
    static func make(coordinate: CLLocationCoordinate2D,
                     size: CGSize,
                     accent: UIColor,
                     completion: @escaping (UIImage?) -> Void) {
        let options = MKMapSnapshotter.Options()
        options.region = MKCoordinateRegion(
            center: coordinate,
            latitudinalMeters: 300,
            longitudinalMeters: 300
        )
        options.size = size
        options.scale = UIScreen.main.scale
        options.mapType = .standard

        let snapshotter = MKMapSnapshotter(options: options)
        snapshotter.start(with: .global(qos: .userInitiated)) { snapshot, _ in
            guard let snapshot else {
                completion(nil)
                return
            }

            let renderer = UIGraphicsImageRenderer(size: size)
            let image = renderer.image { ctx in
                snapshot.image.draw(at: .zero)

                // 中央にピンを描く
                let point = snapshot.point(for: coordinate)
                let pinRadius: CGFloat = size.width * 0.09
                let dotRadius: CGFloat = pinRadius * 0.42

                let outer = CGRect(
                    x: point.x - pinRadius,
                    y: point.y - pinRadius,
                    width: pinRadius * 2,
                    height: pinRadius * 2
                )
                accent.withAlphaComponent(0.35).setFill()
                ctx.cgContext.fillEllipse(in: outer)

                let inner = CGRect(
                    x: point.x - dotRadius,
                    y: point.y - dotRadius,
                    width: dotRadius * 2,
                    height: dotRadius * 2
                )
                accent.setFill()
                ctx.cgContext.fillEllipse(in: inner)
                UIColor.white.setStroke()
                ctx.cgContext.setLineWidth(size.width * 0.02)
                ctx.cgContext.strokeEllipse(in: inner)
            }
            completion(image)
        }
    }
}
