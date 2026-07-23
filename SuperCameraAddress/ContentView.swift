import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var camera = CameraManager()
    @StateObject private var location = LocationManager()
    @State private var selectedPreset: StampPreset = .accident
    @State private var showFlash = false
    @State private var showSaved = false
    @State private var showLastPhoto = false
    @State private var shutterPressed = false

    private var isScreenshotMode: Bool {
        ProcessInfo.processInfo.arguments.contains("-SCREENSHOT_MODE")
    }

    private var accent: Color { selectedPreset.accentColor }

    var body: some View {
        ZStack {
            cameraSurface

            ViewfinderOverlay(accent: accent)
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                topHud
                    .padding(.horizontal, 18)
                    .padding(.top, 12)

                presetSelector
                    .padding(.top, 10)

                Spacer()

                InfoPlate(
                    preset: selectedPreset,
                    postalCode: displayPostalCode,
                    address: displayAddress,
                    landmark: displayLandmark,
                    landmarkIcon: landmarkIcon,
                    weather: displayWeather,
                    coordinate: displayCoordinate,
                    altitudeHeading: displayAltitudeHeading
                )
                .padding(.horizontal, 16)
                .padding(.bottom, 14)

                captureDock
                    .padding(.horizontal, 18)
                    .padding(.bottom, 24)
            }

            if showFlash {
                Color.white
                    .ignoresSafeArea()
                    .transition(.opacity)
            }

            if showSaved {
                SavedToast(accent: accent)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .background(Color.black)
        .onAppear {
            if !isScreenshotMode {
                camera.start()
            }
        }
        .fullScreenCover(isPresented: $showLastPhoto) {
            if let photo = camera.lastPhoto {
                PhotoPreviewView(image: photo) {
                    showLastPhoto = false
                }
            }
        }
    }

    @ViewBuilder
    private var cameraSurface: some View {
        if isScreenshotMode {
            Image("DemoStreet")
                .resizable()
                .scaledToFill()
                .overlay(Color.black.opacity(0.08))
                .ignoresSafeArea()
        } else {
            CameraPreview(session: camera.session)
                .ignoresSafeArea()
        }
    }

    private var topHud: some View {
        HStack(spacing: 10) {
            HudPill(
                icon: selectedPreset.icon,
                title: selectedPreset.titleJa,
                subtitle: displayPostalCode.isEmpty ? "位置情報を取得中" : "〒\(displayPostalCode)",
                tint: accent
            )

            Spacer()

            HudIconButton(systemName: "scope", tint: accent)
        }
    }

    private var presetSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(StampPreset.allCases) { preset in
                    let isSelected = preset == selectedPreset
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            selectedPreset = preset
                        }
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: preset.icon)
                                .font(.system(size: 12, weight: .black))
                            Text(preset.menuLabel)
                                .font(.caption.weight(.bold))
                        }
                        .foregroundStyle(isSelected ? Color.black : Color.white.opacity(0.85))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            isSelected ? preset.accentColor : Color.black.opacity(0.4),
                            in: Capsule()
                        )
                        .overlay(
                            Capsule().stroke(.white.opacity(isSelected ? 0 : 0.16), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18)
        }
    }

    private var captureDock: some View {
        HStack(spacing: 18) {
            Button {
                if camera.lastPhoto != nil {
                    showLastPhoto = true
                }
            } label: {
                ThumbnailView(photo: camera.lastPhoto)
            }
            .buttonStyle(.plain)
            .disabled(camera.lastPhoto == nil)
            .accessibilityLabel("最後に撮影した写真を開く")

            Spacer()

            Button {
                takePhoto()
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.white, accent.opacity(0.4)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 82, height: 82)
                        .shadow(color: accent.opacity(0.44), radius: 22, y: 10)

                    Circle()
                        .stroke(Color.white.opacity(0.95), lineWidth: 4)
                        .frame(width: 94, height: 94)

                    Circle()
                        .fill(Color(hex: "101820"))
                        .frame(width: shutterPressed ? 38 : 44, height: shutterPressed ? 38 : 44)
                        .overlay(
                            Image(systemName: "camera.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(.white)
                        )
                }
                .scaleEffect(shutterPressed ? 0.92 : 1)
                .animation(.spring(response: 0.25, dampingFraction: 0.65), value: shutterPressed)
            }
            .accessibilityLabel("スタンプ付き写真を撮影")

            Spacer()

            VStack(spacing: 5) {
                Image(systemName: selectedPreset.icon)
                    .font(.system(size: 21, weight: .bold))
                Text("記録")
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(.white.opacity(0.92))
            .frame(width: 62, height: 62)
            .background(.black.opacity(0.34), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(.white.opacity(0.18), lineWidth: 1)
            )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(.black.opacity(0.46), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        )
    }

    // MARK: - 表示値（スクリーンショットモードはデモ値）

    private var displayPostalCode: String {
        isScreenshotMode ? "163-8001" : location.postalCode
    }

    private var displayAddress: String {
        isScreenshotMode ? "東京都新宿区西新宿2-8-1" : location.address
    }

    private var displayLandmark: String {
        isScreenshotMode ? "都庁前駅まで約120m" : location.landmark
    }

    private var displayWeather: String {
        isScreenshotMode ? "☀️ 28℃" : location.weather
    }

    private var displayCoordinate: String {
        if isScreenshotMode { return "N35.6896 E139.6917" }
        guard let c = location.coordinate else { return "" }
        let digits = selectedPreset.preciseCoordinate ? 6 : 4
        let latDir = c.latitude >= 0 ? "N" : "S"
        let lonDir = c.longitude >= 0 ? "E" : "W"
        return "\(latDir)\(String(format: "%.\(digits)f", abs(c.latitude))) \(lonDir)\(String(format: "%.\(digits)f", abs(c.longitude)))"
    }

    private var displayAltitudeHeading: String {
        if isScreenshotMode { return "標高40m ・ 北北東 30°" }
        var parts: [String] = []
        if let alt = location.altitude { parts.append("標高\(Int(alt.rounded()))m") }
        if !location.headingTextJa.isEmpty {
            if let deg = location.headingDegrees {
                parts.append("\(location.headingTextJa) \(Int(deg.rounded()))°")
            } else {
                parts.append(location.headingTextJa)
            }
        }
        return parts.joined(separator: " ・ ")
    }

    private var landmarkIcon: String {
        let landmark = displayLandmark
        if landmark.contains("駅") || landmark.contains("Station") { return "tram.fill" }
        if landmark.contains("公園") || landmark.contains("Park") { return "leaf.fill" }
        if landmark.contains("病院") || landmark.contains("Hospital") { return "cross.case.fill" }
        if landmark.contains("学校") || landmark.contains("School") { return "building.columns.fill" }
        if landmark.contains("警察") || landmark.contains("Police") { return "shield.fill" }
        if landmark.contains("神社") || landmark.contains("Shrine") { return "house.fill" }
        if landmark.contains("寺") || landmark.contains("Temple") { return "building.columns.fill" }
        return "mappin.circle.fill"
    }

    private func takePhoto() {
        shutterPressed = true
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        withAnimation(.easeOut(duration: 0.12)) {
            showFlash = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            withAnimation(.easeOut(duration: 0.22)) {
                showFlash = false
                shutterPressed = false
            }
        }

        let meta = location.snapshot(preset: selectedPreset)
        let presetAccent = selectedPreset.accentUIColor

        camera.capture { image in
            guard let image else { return }
            DispatchQueue.main.async {
                camera.lastPhoto = image
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                    showSaved = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        showSaved = false
                    }
                }
            }

            if let coord = meta.coordinate {
                MapSnapshot.make(coordinate: coord,
                                 size: CGSize(width: 260, height: 260),
                                 accent: presetAccent) { mapImage in
                    CameraManager.saveWithOverlay(image: image, meta: meta, mapImage: mapImage)
                }
            } else {
                CameraManager.saveWithOverlay(image: image, meta: meta, mapImage: nil)
            }
        }
    }
}

private struct InfoPlate: View {
    let preset: StampPreset
    let postalCode: String
    let address: String
    let landmark: String
    let landmarkIcon: String
    let weather: String
    let coordinate: String
    let altitudeHeading: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(preset.accentColor)
                Text("\(preset.titleJa) / \(preset.titleEn)")
                    .font(.caption.weight(.black))
                    .foregroundStyle(.white.opacity(0.72))
                Spacer()
                if !postalCode.isEmpty {
                    Text("〒\(postalCode)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white.opacity(0.82))
                }
            }

            Text(address.isEmpty ? "現在地の住所を取得しています" : address)
                .font(.system(.title3, design: .rounded).weight(.heavy))
                .foregroundStyle(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.78)

            // メタ情報タグ群
            FlowRow {
                if preset.showLandmark, !landmark.isEmpty {
                    Tag(icon: landmarkIcon, text: landmark, color: Color(hex: "FDE68A"))
                }
                if preset.showWeather, !weather.isEmpty {
                    Tag(icon: "thermometer.medium", text: weather, color: .white)
                }
                if !coordinate.isEmpty {
                    Tag(icon: "location.north.line.fill", text: coordinate, color: .white)
                }
                if preset.showAltitudeHeading, !altitudeHeading.isEmpty {
                    Tag(icon: "mountain.2.fill", text: altitudeHeading, color: .white)
                }
                if preset.showHash {
                    Tag(icon: "lock.fill", text: "改ざん防止スタンプ", color: preset.accentColor)
                }
            }
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.66), preset.accentColor.opacity(0.16)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(preset.accentColor.opacity(0.35), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
    }
}

private struct Tag: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .bold))
            Text(text)
                .font(.caption2.weight(.bold))
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.12), in: Capsule())
    }
}

/// タグを折り返して並べる簡易フローレイアウト。
private struct FlowRow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth == .infinity ? x : maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

private struct HudPill: View {
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .black))
                .foregroundStyle(.black)
                .frame(width: 30, height: 30)
                .background(tint, in: Circle())

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption.weight(.black))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.68))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.black.opacity(0.40), in: Capsule())
        .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
    }
}

private struct HudIconButton: View {
    let systemName: String
    let tint: Color

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 17, weight: .black))
            .foregroundStyle(tint)
            .frame(width: 46, height: 46)
            .background(.black.opacity(0.40), in: Circle())
            .overlay(Circle().stroke(.white.opacity(0.14), lineWidth: 1))
    }
}

private struct ThumbnailView: View {
    let photo: UIImage?

    var body: some View {
        ZStack {
            if let photo {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(
                    colors: [Color.white.opacity(0.18), Color.white.opacity(0.06)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .frame(width: 62, height: 62)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(photo == nil ? 0.18 : 0.95), lineWidth: photo == nil ? 1 : 2)
        )
    }
}

private struct SavedToast: View {
    let accent: Color

    var body: some View {
        VStack {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("保存しました")
                        .font(.headline.weight(.heavy))
                    Text("位置情報スタンプ付きで保存しました")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.72))
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(.white.opacity(0.16), lineWidth: 1)
            )
            .padding(.top, 18)

            Spacer()
        }
    }
}

private struct ViewfinderOverlay: View {
    let accent: Color

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height

            ZStack {
                LinearGradient(colors: [.black.opacity(0.42), .clear, .black.opacity(0.54)], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()

                Path { path in
                    let inset: CGFloat = 28
                    let top = height * 0.24
                    let bottom = height * 0.64
                    let corner: CGFloat = 34

                    path.move(to: CGPoint(x: inset, y: top + corner))
                    path.addLine(to: CGPoint(x: inset, y: top))
                    path.addLine(to: CGPoint(x: inset + corner, y: top))

                    path.move(to: CGPoint(x: width - inset - corner, y: top))
                    path.addLine(to: CGPoint(x: width - inset, y: top))
                    path.addLine(to: CGPoint(x: width - inset, y: top + corner))

                    path.move(to: CGPoint(x: inset, y: bottom - corner))
                    path.addLine(to: CGPoint(x: inset, y: bottom))
                    path.addLine(to: CGPoint(x: inset + corner, y: bottom))

                    path.move(to: CGPoint(x: width - inset - corner, y: bottom))
                    path.addLine(to: CGPoint(x: width - inset, y: bottom))
                    path.addLine(to: CGPoint(x: width - inset, y: bottom - corner))
                }
                .stroke(accent.opacity(0.5), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            }
        }
    }
}
