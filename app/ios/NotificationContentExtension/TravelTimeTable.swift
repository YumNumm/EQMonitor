import Foundation

struct WaveRadius: Equatable {
    let pKilometers: Double?
    let sKilometers: Double?
}

struct TravelTimeTable {
    private struct Row {
        let p: Double
        let s: Double
        let distance: Double
    }

    private let rowsByDepth: [Int: [Row]]

    static let bundled: TravelTimeTable = {
        guard let url = Bundle.main.url(forResource: "tjma2001", withExtension: "csv"),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else { return TravelTimeTable(csv: "") }
        return TravelTimeTable(csv: text)
    }()

    init(csv: String) {
        var rows: [Int: [Row]] = [:]
        for line in csv.split(whereSeparator: \.isNewline) {
            let columns = line.split(separator: ",")
            guard columns.count == 4,
                  let p = Double(columns[0]),
                  let s = Double(columns[1]),
                  let depth = Int(columns[2]),
                  let distance = Double(columns[3])
            else { continue }
            rows[depth, default: []].append(Row(p: p, s: s, distance: distance))
        }
        rowsByDepth = rows
    }

    func radius(depth: Int, elapsed: Double) -> WaveRadius {
        guard let rows = rowsByDepth[depth] else {
            return WaveRadius(pKilometers: nil, sKilometers: nil)
        }
        return WaveRadius(
            pKilometers: Self.distance(rows, elapsed: elapsed, time: \.p),
            sKilometers: Self.distance(rows, elapsed: elapsed, time: \.s)
        )
    }

    private static func distance(
        _ rows: [Row],
        elapsed: Double,
        time: KeyPath<Row, Double>
    ) -> Double? {
        guard let lower = rows.last(where: { $0[keyPath: time] <= elapsed }),
              let upper = rows.first(where: { $0[keyPath: time] >= elapsed })
        else { return nil }
        let lowerTime = lower[keyPath: time]
        let upperTime = upper[keyPath: time]
        if lowerTime == upperTime { return lower.distance }
        return (elapsed - lowerTime) / (upperTime - lowerTime)
            * (upper.distance - lower.distance) + lower.distance
    }
}

enum Geodesic {
    private static let earthRadiusKilometers = 6371.0088

    static func circle(center: GeoPoint, radiusKilometers: Double, vertices: Int = 90) -> [GeoPoint] {
        let angular = radiusKilometers / earthRadiusKilometers
        let latitude = center.latitude * .pi / 180
        let longitude = center.longitude * .pi / 180
        return (0..<vertices).map { index in
            let bearing = Double(index) / Double(vertices) * 2 * .pi
            let pointLatitude = asin(
                sin(latitude) * cos(angular) + cos(latitude) * sin(angular) * cos(bearing)
            )
            let pointLongitude = longitude + atan2(
                sin(bearing) * sin(angular) * cos(latitude),
                cos(angular) - sin(latitude) * sin(pointLatitude)
            )
            return GeoPoint(
                longitude: pointLongitude * 180 / .pi,
                latitude: pointLatitude * 180 / .pi
            )
        }
    }
}
