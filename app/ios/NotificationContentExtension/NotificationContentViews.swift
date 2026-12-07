import SwiftUI

extension LocationInfo {
    init?(report: EewReport, regionCode: String?) {
        guard !report.isCanceled, let regionCode,
              let region = report.forecastIntensity?.regions.first(where: { $0.code == regionCode })
        else { return nil }
        let isPlum = region.isPlum == true
        self.init(
            regionName: region.name,
            forecastIntensity: region.intensity.value,
            forecastLpgmIntensity: nil,
            arrivalTime: isPlum || region.arrivalTime?.type != "TIME" ? nil : region.arrivalTime?.value,
            isWarning: region.isWarning == true ? true : nil,
            isPlum: isPlum ? true : nil
        )
    }
}

enum CurrentLocationRegion {
    static func code() -> String? {
        let code = UserDefaults(suiteName: WidgetRegionResolver.appGroupSuiteName)?
            .string(forKey: "currentLocationRegionCode")
        return code?.isEmpty == false ? code : nil
    }
}

extension EewContentState {
    init(report: EewReport, currentLocationRegionCode: String? = nil) {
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
            location: LocationInfo(report: report, regionCode: currentLocationRegionCode)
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
        // 弱い揺れは遠くまで広がる。最大震度に近い区域と震源へ寄せる。
        let cases = IntensityValue.allCases
        if let strongest = fills.values.max(), let index = cases.firstIndex(of: strongest) {
            let threshold = cases[max(0, index - NotificationMapStyle.focusIntensitySpan)]
            focusCodes = Set(fills.filter { $0.value >= threshold }.keys)
        }
    }
}

enum NotificationContentStyle {
    static let cornerRadius: CGFloat = 16
    static let mapAspectRatio: CGFloat = 1.5
    static let eewPlaceholderHeight: CGFloat = 104
    static let earthquakePlaceholderHeight: CGFloat = 84
}

struct NotificationContentView: View {
    @ObservedObject var model: NotificationContentModel
    var fixedDate: Date?

    var body: some View {
        NotificationContentBody(
            payload: model.payload,
            detail: model.detail,
            clockOffset: model.clockOffset,
            fixedDate: fixedDate
        )
    }
}

struct NotificationContentBody: View {
    let payload: NotificationPayload?
    let detail: NotificationContentModel.Detail
    var clockOffset: TimeInterval = 0
    var fixedDate: Date?
    var currentLocationRegionCode: String? = CurrentLocationRegion.code()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch detail {
            case .eew(let report):
                EewLockScreenView(state: eewState(report))
                    .containerShape(shape)
                    .clipShape(shape)
                if !report.isCanceled {
                    map(NotificationMapContent(report: report))
                }
            case .earthquake(let earthquake):
                EarthquakeSummaryView(earthquake: earthquake)
                map(NotificationMapContent(earthquake: earthquake))
            case .none:
                if let kind = payload?.kind, payload?.eventId != nil {
                    shape
                        .fill(kind == .eew ? Color.black : EarthquakeSummaryStyle.surface)
                        .frame(height: kind == .eew
                            ? NotificationContentStyle.eewPlaceholderHeight
                            : NotificationContentStyle.earthquakePlaceholderHeight)
                    map(NotificationMapContent())
                }
            }
            if let payload {
                NotificationTextView(payload: payload)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liveActivityFixedTypeSize()
    }

    private func eewState(_ report: EewReport) -> EewContentState {
        var state = EewContentState(report: report, currentLocationRegionCode: currentLocationRegionCode)
        if let fixedDate, let arrival = state.location?.arrivalDate {
            state.fixedRemainingSeconds = max(0, arrival.timeIntervalSince(fixedDate))
        }
        return state
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: NotificationContentStyle.cornerRadius, style: .continuous)
    }

    private func map(_ content: NotificationMapContent) -> some View {
        NotificationMapView(content: content, clockOffset: clockOffset, fixedDate: fixedDate)
            .aspectRatio(NotificationContentStyle.mapAspectRatio, contentMode: .fit)
            .clipShape(shape)
    }
}

struct NotificationTextView: View {
    let payload: NotificationPayload

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if !payload.title.isEmpty {
                Text(payload.title).font(AppFonts.flex(size: 15, weight: .semibold))
            }
            if !payload.subtitle.isEmpty {
                Text(payload.subtitle).font(AppFonts.flex(size: 15, weight: .medium))
            }
            if !payload.body.isEmpty {
                Text(payload.body).font(AppFonts.flex(size: 15))
            }
        }
        .foregroundStyle(.primary)
        .fixedSize(horizontal: false, vertical: true)
    }
}
