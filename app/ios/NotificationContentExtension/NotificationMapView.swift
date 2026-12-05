import SwiftUI
import UIKit

struct NotificationMapContent: Equatable {
    struct Wave: Equatable {
        let origin: Date
        let depth: Int
        let isWarning: Bool
    }

    var fills: [String: IntensityValue] = [:]
    var fillOpacity = NotificationMapStyle.observedFillOpacity
    var focusCodes: Set<String>?
    var hypocenter: GeoPoint?
    var isLowPreciseHypocenter = false
    var wave: Wave?
}

enum NotificationMapStyle {
    static let background = Color(rgb: 0x0A1540)
    static let land = Color(rgb: 0x2B3744)
    static let line = Color(rgb: 0xF3F6FA)
    static let pWave = Color(rgb: 0x0000FF)
    static let sWaveWarning = Color(rgb: 0xFF0000)
    static let sWaveForecast = Color(rgb: 0xFFA500)
    static let forecastFillOpacity = 0.7
    static let observedFillOpacity = 0.6
    static let lineWidth: CGFloat = 0.5
    static let fillLine = Color(rgb: 0xFFFFFF)
    static let fillLineOpacity = 0.8

    static func regionLineOpacity(zoom: Double) -> Double {
        let stops: [(zoom: Double, opacity: Double)] = [(3, 0), (5, 0.2), (5.5, 1)]
        guard let first = stops.first, let last = stops.last else { return 1 }
        if zoom <= first.zoom { return first.opacity }
        if zoom >= last.zoom { return last.opacity }
        for (lower, upper) in zip(stops, stops.dropFirst()) where zoom <= upper.zoom {
            let ratio = (zoom - lower.zoom) / (upper.zoom - lower.zoom)
            return lower.opacity + (upper.opacity - lower.opacity) * ratio
        }
        return last.opacity
    }
    static let hypocenterSize: CGFloat = 28
    static let minimumSpanDegrees = 2.4
    static let focusIntensitySpan = 5
    static let paddingRatio = 0.18
    static let japanBounds: GeoBounds = {
        var bounds = GeoBounds(GeoPoint(longitude: 128.5, latitude: 30.5))
        bounds.extend(GeoPoint(longitude: 146, latitude: 45.8))
        return bounds
    }()
}

struct NotificationMapView: View {
    let content: NotificationMapContent
    var geometry: RegionGeometry = .bundled
    var travelTime: TravelTimeTable?
    var clockOffset: TimeInterval = 0
    var fixedDate: Date?

    var body: some View {
        if let fixedDate {
            canvas(now: fixedDate)
        } else if content.wave != nil, content.hypocenter != nil {
            TimelineView(.animation(minimumInterval: 0.1)) { timeline in
                canvas(now: timeline.date.addingTimeInterval(clockOffset))
            }
        } else {
            canvas(now: Date())
        }
    }

    private func canvas(now: Date) -> some View {
        Canvas { context, size in
            let projection = MapProjection(bounds: cameraBounds, size: size)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(NotificationMapStyle.background))

            var land = Path()
            var filled = Path()
            var fills: [IntensityValue: Path] = [:]
            for region in geometry.regions {
                let path = Self.path(for: region, projection: projection)
                land.addPath(path)
                if let intensity = content.fills[region.code] {
                    fills[intensity, default: Path()].addPath(path)
                    filled.addPath(path)
                }
            }
            let lineStyle = StrokeStyle(
                lineWidth: NotificationMapStyle.lineWidth,
                lineCap: .round,
                lineJoin: .round
            )
            context.fill(land, with: .color(NotificationMapStyle.land), style: FillStyle(eoFill: true))
            for (intensity, path) in fills.sorted(by: { $0.key < $1.key }) {
                context.fill(
                    path,
                    with: .color(intensity.backgroundColor.opacity(content.fillOpacity)),
                    style: FillStyle(eoFill: true)
                )
            }
            context.stroke(
                land,
                with: .color(NotificationMapStyle.line.opacity(
                    NotificationMapStyle.regionLineOpacity(zoom: projection.zoom)
                )),
                style: lineStyle
            )
            context.stroke(
                filled,
                with: .color(NotificationMapStyle.fillLine.opacity(NotificationMapStyle.fillLineOpacity)),
                style: lineStyle
            )

            guard let hypocenter = content.hypocenter else { return }
            if let wave = content.wave {
                drawWave(wave, center: hypocenter, now: now, projection: projection, context: &context)
            }
            guard let icon = Self.hypocenterImage(isLowPrecise: content.isLowPreciseHypocenter) else { return }
            let image = context.resolve(Image(uiImage: icon))
            let side = NotificationMapStyle.hypocenterSize
            let center = projection.point(hypocenter)
            context.draw(image, in: CGRect(
                x: center.x - side / 2,
                y: center.y - side / 2,
                width: side,
                height: side
            ))
        }
        .accessibilityHidden(true)
    }

    private func drawWave(
        _ wave: NotificationMapContent.Wave,
        center: GeoPoint,
        now: Date,
        projection: MapProjection,
        context: inout GraphicsContext
    ) {
        let radius = (travelTime ?? .bundled).radius(depth: wave.depth, elapsed: now.timeIntervalSince(wave.origin))
        if let kilometers = radius.sKilometers, kilometers > 0 {
            let color = wave.isWarning
                ? NotificationMapStyle.sWaveWarning : NotificationMapStyle.sWaveForecast
            let path = Self.circlePath(center: center, kilometers: kilometers, projection: projection)
            context.fill(path, with: .color(color.opacity(0.2)))
            context.stroke(path, with: .color(color), lineWidth: 2)
        }
        if let kilometers = radius.pKilometers, kilometers > 0 {
            let path = Self.circlePath(center: center, kilometers: kilometers, projection: projection)
            context.stroke(path, with: .color(NotificationMapStyle.pWave), lineWidth: 1)
        }
    }

    private var cameraBounds: GeoBounds {
        var bounds: GeoBounds?
        func extend(_ other: GeoBounds) {
            if bounds == nil {
                bounds = other
            } else {
                bounds?.extend(other)
            }
        }
        let focus = content.focusCodes ?? Set(content.fills.keys)
        for region in geometry.regions where focus.contains(region.code) {
            extend(region.bounds)
        }
        if let hypocenter = content.hypocenter {
            extend(GeoBounds(hypocenter))
        }
        guard var result = bounds else { return NotificationMapStyle.japanBounds }

        let minimum = NotificationMapStyle.minimumSpanDegrees
        let longitudeSpan = max(result.maxLongitude - result.minLongitude, minimum)
        let latitudeSpan = max(result.maxLatitude - result.minLatitude, minimum)
        let centerLongitude = (result.minLongitude + result.maxLongitude) / 2
        let centerLatitude = (result.minLatitude + result.maxLatitude) / 2
        let scale = (1 + NotificationMapStyle.paddingRatio * 2) / 2
        result.minLongitude = centerLongitude - longitudeSpan * scale
        result.maxLongitude = centerLongitude + longitudeSpan * scale
        result.minLatitude = centerLatitude - latitudeSpan * scale
        result.maxLatitude = centerLatitude + latitudeSpan * scale
        return result
    }

    private static func hypocenterImage(isLowPrecise: Bool) -> UIImage? {
        let name = isLowPrecise ? "low_precise_hypocenter" : "normal_hypocenter"
        return Bundle.main.path(forResource: name, ofType: "png").flatMap(UIImage.init(contentsOfFile:))
    }

    private static func path(for region: RegionShape, projection: MapProjection) -> Path {
        var path = Path()
        for ring in region.rings {
            path.addLines(ring.map(projection.point))
            path.closeSubpath()
        }
        return path
    }

    private static func circlePath(
        center: GeoPoint,
        kilometers: Double,
        projection: MapProjection
    ) -> Path {
        var path = Path()
        path.addLines(
            Geodesic.circle(center: center, radiusKilometers: kilometers).map(projection.point)
        )
        path.closeSubpath()
        return path
    }
}
