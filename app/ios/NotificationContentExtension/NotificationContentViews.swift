import SwiftUI

extension EewContentState {
    init(report: EewReport) {
        let serialNo = Int(report.serialNo)
        self.init(
            eventId: report.eventId,
            type: nil,
            hypocenterName: report.hypocenter?.name,
            magnitude: report.hypocenter?.magnitude,
            depth: report.hypocenter?.depth,
            time: report.originTime ?? report.arrivalTime ?? report.reportTime,
            isOriginTime: report.originTime != nil,
            maxIntensity: report.forecastIntensity?.maxIntensity?.value,
            // バックエンドは取消報の情報番号に 1 を足して保存している。
            serialNo: report.isCanceled ? serialNo - 1 : serialNo,
            isFinal: report.isLastInfo,
            isWarning: report.isWarning,
            isCanceled: report.isCanceled,
            headline: report.headline,
            isPlum: report.isPlum,
            isLevel: report.isLevelMethod,
            isOnePoint: report.isOnePointDetection,
            location: nil
        )
    }
}

extension NotificationMapContent {
    init(report: EewReport) {
        self.init()
        fillOpacity = NotificationMapStyle.forecastFillOpacity
        for region in report.forecastIntensity?.regions ?? [] {
            guard let intensity = IntensityValue(rawValue: region.intensity.value) else { continue }
            if let current = fills[region.code], current >= intensity { continue }
            fills[region.code] = intensity
        }
        guard let coordinates = report.hypocenter?.coordinates else { return }
        hypocenter = GeoPoint(longitude: coordinates.longitude, latitude: coordinates.latitude)
        isLowPreciseHypocenter = report.isPlum || report.accuracy == nil
            || report.accuracy?.epicenter == 1
        guard !report.isPlum,
              let origin = LiveActivityDate.parse(report.originTime),
              let depth = report.hypocenter?.depth
        else { return }
        wave = Wave(origin: origin, depth: Int(depth), isWarning: report.isWarning == true)
    }

    init(earthquake: EarthquakeDetail) {
        self.init()
        for group in earthquake.intensity?.intensityTree ?? [] {
            guard let intensity = IntensityValue(rawValue: group.intensity) else { continue }
            for code in group.regions {
                if let current = fills[code], current >= intensity { continue }
                fills[code] = intensity
            }
        }
        if let coordinates = earthquake.hypocenter?.coordinates {
            hypocenter = GeoPoint(longitude: coordinates.longitude, latitude: coordinates.latitude)
        }
    }
}

enum NotificationContentStyle {
    static let cornerRadius: CGFloat = 16
    static let mapAspectRatio: CGFloat = 1.5
    static let surface = Color(red: 0.11, green: 0.11, blue: 0.12)
}

struct NotificationContentView: View {
    @ObservedObject var model: NotificationContentModel
    var fixedDate: Date?

    var body: some View {
        NotificationContentBody(payload: model.payload, detail: model.detail, fixedDate: fixedDate)
    }
}

struct NotificationContentBody: View {
    let payload: NotificationPayload?
    let detail: NotificationContentModel.Detail
    var fixedDate: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch detail {
            case .eew(let report):
                EewLockScreenView(state: EewContentState(report: report))
                    .containerShape(shape)
                    .clipShape(shape)
                if !report.isCanceled {
                    map(NotificationMapContent(report: report))
                }
            case .earthquake(let earthquake):
                EarthquakeSummaryView(earthquake: earthquake)
                    .clipShape(shape)
                map(NotificationMapContent(earthquake: earthquake))
            case .none:
                EmptyView()
            }
            if let payload {
                NotificationTextView(payload: payload)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liveActivityFixedTypeSize()
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: NotificationContentStyle.cornerRadius, style: .continuous)
    }

    private func map(_ content: NotificationMapContent) -> some View {
        NotificationMapView(content: content, fixedDate: fixedDate)
            .aspectRatio(NotificationContentStyle.mapAspectRatio, contentMode: .fit)
            .clipShape(shape)
    }
}

struct NotificationTextView: View {
    let payload: NotificationPayload

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if !payload.title.isEmpty {
                Text(payload.title).font(.subheadline.weight(.semibold))
            }
            if !payload.subtitle.isEmpty {
                Text(payload.subtitle).font(.subheadline.weight(.medium))
            }
            if !payload.body.isEmpty {
                Text(payload.body).font(.subheadline)
            }
        }
        .foregroundStyle(.primary)
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct EarthquakeSummaryView: View {
    let earthquake: EarthquakeDetail

    var body: some View {
        let appearance = IntensityBadgeAppearance(
            intensity: earthquake.intensity?.maxIntensity.flatMap(IntensityValue.init(rawValue:))
        )
        HStack(alignment: .center, spacing: 12) {
            VStack(spacing: 2) {
                Text("最大震度")
                    .font(AppFonts.flex(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                IntensityBadge(
                    intensity: (appearance.main, appearance.sub),
                    backgroundColor: appearance.backgroundColor,
                    textColor: appearance.textColor,
                    size: 44
                )
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(earthquake.hypocenter?.name.map(PlaceName.halfWidth) ?? "震源 調査中")
                    .font(AppFonts.flex(size: 17, weight: .heavy))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let date = LiveActivityDate.parse(earthquake.originTime ?? earthquake.arrivalTime) {
                    Text("\(JSTDateFormat.monthDay(date)) \(JSTDateFormat.timeShort(date))ごろ")
                        .font(AppFonts.code(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                }
                if earthquake.hypocenter != nil {
                    SourceMetricsView(magnitude: magnitudeText, depth: depthValue, size: 20)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .foregroundStyle(.white)
        .background(NotificationContentStyle.surface)
    }

    private var magnitudeText: String? {
        guard let magnitude = earthquake.hypocenter?.magnitude else { return nil }
        switch magnitude.type {
        case "NORMAL": return magnitude.value.map { String(format: "%.1f", $0) }
        case "OVER_M8": return "8以上"
        default: return "不明"
        }
    }

    private var depthValue: Double? {
        guard let depth = earthquake.hypocenter?.depth else { return nil }
        switch depth.type {
        case "SHALLOW": return 0
        case "OVER_700": return 700
        case "NORMAL": return depth.value
        default: return nil
        }
    }
}
