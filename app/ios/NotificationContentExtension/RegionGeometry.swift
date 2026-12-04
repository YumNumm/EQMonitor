import CoreGraphics
import Foundation

struct GeoPoint: Equatable {
    let longitude: Double
    let latitude: Double
}

struct GeoBounds: Equatable {
    var minLongitude: Double
    var minLatitude: Double
    var maxLongitude: Double
    var maxLatitude: Double

    init(_ point: GeoPoint) {
        minLongitude = point.longitude
        maxLongitude = point.longitude
        minLatitude = point.latitude
        maxLatitude = point.latitude
    }

    mutating func extend(_ point: GeoPoint) {
        minLongitude = min(minLongitude, point.longitude)
        maxLongitude = max(maxLongitude, point.longitude)
        minLatitude = min(minLatitude, point.latitude)
        maxLatitude = max(maxLatitude, point.latitude)
    }

    mutating func extend(_ other: GeoBounds) {
        extend(GeoPoint(longitude: other.minLongitude, latitude: other.minLatitude))
        extend(GeoPoint(longitude: other.maxLongitude, latitude: other.maxLatitude))
    }
}

struct RegionShape {
    let code: String
    let rings: [[GeoPoint]]
    let bounds: GeoBounds
}

struct RegionGeometry {
    let regions: [RegionShape]

    static let bundled: RegionGeometry = {
        guard let url = Bundle.main.url(forResource: "area_forecast_local_e", withExtension: "topojson"),
              let data = try? Data(contentsOf: url),
              let geometry = try? RegionGeometry(topoJSON: data)
        else { return RegionGeometry(regions: []) }
        return geometry
    }()

    init(regions: [RegionShape]) {
        self.regions = regions
    }

    init(topoJSON data: Data) throws {
        let topology = try JSONDecoder().decode(Topology.self, from: data)
        let scale = topology.transform.scale
        let translate = topology.transform.translate
        let arcs: [[GeoPoint]] = topology.arcs.map { arc in
            var x = 0
            var y = 0
            return arc.compactMap { delta in
                guard delta.count >= 2 else { return nil }
                x += delta[0]
                y += delta[1]
                return GeoPoint(
                    longitude: Double(x) * scale[0] + translate[0],
                    latitude: Double(y) * scale[1] + translate[1]
                )
            }
        }

        func ring(_ indexes: [Int]) -> [GeoPoint] {
            var points: [GeoPoint] = []
            for index in indexes {
                let arc = index >= 0 ? arcs[index] : Array(arcs[~index].reversed())
                points.append(contentsOf: points.isEmpty ? arc : Array(arc.dropFirst()))
            }
            return points
        }

        regions = topology.objects.regions.geometries.compactMap { geometry in
            let polygons: [[[Int]]]
            switch geometry.arcs {
            case .polygon(let value): polygons = [value]
            case .multiPolygon(let value): polygons = value
            case .none: polygons = []
            }
            let rings = polygons.flatMap { $0.map(ring) }.filter { $0.count >= 3 }
            guard let first = rings.first?.first else { return nil }
            var bounds = GeoBounds(first)
            for point in rings.joined() {
                bounds.extend(point)
            }
            return RegionShape(code: geometry.properties.code, rings: rings, bounds: bounds)
        }
    }

    private struct Topology: Decodable {
        struct Transform: Decodable {
            let scale: [Double]
            let translate: [Double]
        }

        struct Objects: Decodable {
            let regions: Collection
        }

        struct Collection: Decodable {
            let geometries: [Geometry]
        }

        struct Properties: Decodable {
            let code: String
        }

        enum Arcs: Decodable {
            case polygon([[Int]])
            case multiPolygon([[[Int]]])

            init(from decoder: Decoder) throws {
                let container = try decoder.singleValueContainer()
                if let polygon = try? container.decode([[Int]].self) {
                    self = .polygon(polygon)
                } else {
                    self = .multiPolygon(try container.decode([[[Int]]].self))
                }
            }
        }

        struct Geometry: Decodable {
            let arcs: Arcs?
            let properties: Properties
        }

        let transform: Transform
        let objects: Objects
        let arcs: [[[Int]]]
    }
}

struct MapProjection {
    private let scale: Double
    private let originX: Double
    private let originY: Double

    init(bounds: GeoBounds, size: CGSize) {
        let minX = Self.mercatorX(bounds.minLongitude)
        let maxX = Self.mercatorX(bounds.maxLongitude)
        let minY = Self.mercatorY(bounds.maxLatitude)
        let maxY = Self.mercatorY(bounds.minLatitude)
        let width = max(maxX - minX, 1e-9)
        let height = max(maxY - minY, 1e-9)
        scale = min(Double(size.width) / width, Double(size.height) / height)
        originX = (minX + maxX) / 2 - Double(size.width) / scale / 2
        originY = (minY + maxY) / 2 - Double(size.height) / scale / 2
    }

    // MapLibre のズームは 512px のタイルを基準にする。
    var zoom: Double {
        log2(2 * .pi * scale / 512)
    }

    func point(_ geo: GeoPoint) -> CGPoint {
        CGPoint(
            x: (Self.mercatorX(geo.longitude) - originX) * scale,
            y: (Self.mercatorY(geo.latitude) - originY) * scale
        )
    }

    private static func mercatorX(_ longitude: Double) -> Double {
        longitude * .pi / 180
    }

    private static func mercatorY(_ latitude: Double) -> Double {
        let clamped = min(max(latitude, -85), 85) * .pi / 180
        return -log(tan(.pi / 4 + clamped / 2))
    }
}
