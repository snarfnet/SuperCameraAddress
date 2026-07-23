import AVFoundation
import UIKit
import Photos
import CryptoKit

class CameraManager: NSObject, ObservableObject {
    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private var completion: ((UIImage?) -> Void)?

    @Published var lastPhoto: UIImage?
    @Published var isCaptured = false

    override init() {
        super.init()
        setupSession()
    }

    private func setupSession() {
        session.beginConfiguration()
        session.sessionPreset = .photo

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device) else {
            session.commitConfiguration()
            return
        }

        if session.canAddInput(input) { session.addInput(input) }
        if session.canAddOutput(output) { session.addOutput(output) }

        session.commitConfiguration()
    }

    func start() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.session.startRunning()
        }
    }

    func stop() {
        session.stopRunning()
    }

    func capture(completion: @escaping (UIImage?) -> Void) {
        self.completion = completion
        let settings = AVCapturePhotoSettings()
        output.capturePhoto(with: settings, delegate: self)
    }
}

extension CameraManager: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            completion?(nil)
            return
        }
        completion?(image)
    }
}

extension CameraManager {
    /// メタデータ全部入りのスタンプ＋ミニ地図を焼き込んで保存する。
    /// mapImage は事前に MapSnapshot で生成して渡す（nil可）。
    static func saveWithOverlay(image: UIImage, meta: CaptureMetadata, mapImage: UIImage?) {
        let size = image.size
        let scale = size.width / 390.0
        let preset = meta.preset
        let accent = preset.accentUIColor

        // 焼き込む行を組み立てる
        struct Row { let text: String; let color: UIColor }
        var rows: [Row] = []
        let secondary = UIColor.white.withAlphaComponent(0.86)

        if preset.showLandmark, !meta.landmark.isEmpty {
            rows.append(Row(text: meta.landmark, color: UIColor(red: 0.99, green: 0.9, blue: 0.54, alpha: 1)))
        }
        if preset.showWeather, !meta.weather.isEmpty {
            rows.append(Row(text: meta.weather, color: secondary))
        }
        let coordText = meta.coordinateText(precise: preset.preciseCoordinate)
        if !coordText.isEmpty {
            rows.append(Row(text: coordText, color: secondary))
        }
        if preset.showAltitudeHeading {
            var parts: [String] = []
            if let alt = meta.altitude { parts.append("標高\(Int(alt.rounded()))m") }
            if !meta.headingTextJa.isEmpty {
                if let deg = meta.headingDegrees {
                    parts.append("\(meta.headingTextJa) \(Int(deg.rounded()))°")
                } else {
                    parts.append(meta.headingTextJa)
                }
            }
            if !parts.isEmpty {
                rows.append(Row(text: parts.joined(separator: " ・ "), color: secondary))
            }
        }
        rows.append(Row(text: meta.dateText(), color: secondary))
        if preset.showHash {
            let hash = shortHash(of: image)
            rows.append(Row(text: "SHA256: \(hash)", color: UIColor.white.withAlphaComponent(0.6)))
        }

        // レイアウト定数
        let outerPadding = 16.0 * scale
        let innerPadding = 14.0 * scale
        let cardWidth = size.width - outerPadding * 2
        let titleFontSize = 12.0 * scale
        let addressFontSize = 18.0 * scale
        let rowFontSize = 13.0 * scale
        let rowGap = 6.0 * scale
        let lineGap = 7.0 * scale

        let mapSide = mapImage != nil ? cardWidth * 0.30 : 0
        let textAreaWidth = cardWidth - innerPadding * 2 - (mapImage != nil ? mapSide + innerPadding : 0)

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: titleFontSize, weight: .black),
            .foregroundColor: accent
        ]
        let addressAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: addressFontSize, weight: .heavy),
            .foregroundColor: UIColor.white
        ]
        let metaAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: rowFontSize, weight: .bold),
            .foregroundColor: UIColor.white.withAlphaComponent(0.84)
        ]

        let addressText = meta.address.isEmpty ? "住所を取得できませんでした" : meta.address
        let addressRect = NSString(string: addressText).boundingRect(
            with: CGSize(width: textAreaWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: addressAttrs,
            context: nil
        )

        let rowsHeight = CGFloat(rows.count) * (rowFontSize + rowGap)
        let textColumnHeight = 16.0 * scale + lineGap + ceil(addressRect.height) + lineGap + rowsHeight
        let contentHeight = max(textColumnHeight, mapSide)
        let cardHeight = innerPadding * 2 + contentHeight

        let renderer = UIGraphicsImageRenderer(size: size)
        let result = renderer.image { _ in
            image.draw(at: .zero)

            let cardRect = CGRect(
                x: outerPadding,
                y: size.height - outerPadding - cardHeight,
                width: cardWidth,
                height: cardHeight
            )

            let path = UIBezierPath(roundedRect: cardRect, cornerRadius: 22.0 * scale)
            UIColor.black.withAlphaComponent(0.62).setFill()
            path.fill()
            accent.withAlphaComponent(0.5).setStroke()
            path.lineWidth = 1.2 * scale
            path.stroke()

            // ミニ地図（右側）
            if let mapImage {
                let mapRect = CGRect(
                    x: cardRect.maxX - innerPadding - mapSide,
                    y: cardRect.minY + innerPadding,
                    width: mapSide,
                    height: mapSide
                )
                let mapPath = UIBezierPath(roundedRect: mapRect, cornerRadius: 12.0 * scale)
                mapPath.addClip()
                mapImage.draw(in: mapRect)
                mapPath.lineWidth = 1.0 * scale
                UIColor.white.withAlphaComponent(0.4).setStroke()
                UIBezierPath(roundedRect: mapRect, cornerRadius: 12.0 * scale).stroke()
            }

            // タイトル行
            var y = cardRect.minY + innerPadding
            let titleX = cardRect.minX + innerPadding
            NSString(string: "\(preset.titleJa) / \(preset.titleEn)").draw(
                at: CGPoint(x: titleX, y: y),
                withAttributes: titleAttrs
            )

            if !meta.postalCode.isEmpty {
                let postal = NSString(string: "〒\(meta.postalCode)")
                let postalSize = postal.size(withAttributes: metaAttrs)
                let postalX = (mapImage != nil ? cardRect.maxX - innerPadding - mapSide - innerPadding : cardRect.maxX - innerPadding) - postalSize.width
                postal.draw(at: CGPoint(x: postalX, y: y), withAttributes: metaAttrs)
            }

            // 住所
            y += 16.0 * scale + lineGap
            NSString(string: addressText).draw(
                with: CGRect(x: titleX, y: y, width: textAreaWidth, height: ceil(addressRect.height)),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: addressAttrs,
                context: nil
            )
            y += ceil(addressRect.height) + lineGap

            // メタ行
            for row in rows {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: rowFontSize, weight: .bold),
                    .foregroundColor: row.color
                ]
                NSString(string: row.text).draw(
                    at: CGPoint(x: titleX, y: y),
                    withAttributes: attrs
                )
                y += rowFontSize + rowGap
            }
        }

        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else { return }
            PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(
                    with: .photo,
                    data: result.jpegData(compressionQuality: 0.9)!,
                    options: nil
                )
            }
        }
    }

    private static func shortHash(of image: UIImage) -> String {
        guard let data = image.jpegData(compressionQuality: 0.9) else { return "--------" }
        let digest = SHA256.hash(data: data)
        return digest.prefix(4).map { String(format: "%02x", $0) }.joined()
    }
}
