import Foundation

struct ApiIntensity: Decodable, Equatable {
    let value: String
}

struct ApiCoordinates: Decodable, Equatable {
    let latitude: Double
    let longitude: Double
}

struct EewReport: Decodable, Equatable {
    struct Hypocenter: Decodable, Equatable {
        let name: String?
        let coordinates: ApiCoordinates?
        let magnitude: Double?
        let depth: Double?
    }

    struct ArrivalTime: Decodable, Equatable {
        let type: String
        let value: String?
    }

    struct Region: Decodable, Equatable {
        let code: String
        let name: String
        let isPlum: Bool?
        let isWarning: Bool?
        let intensity: ApiIntensity
        let arrivalTime: ArrivalTime?
    }

    struct Forecast: Decodable, Equatable {
        let maxIntensity: ApiIntensity?
        let regions: [Region]
    }

    struct Accuracy: Decodable, Equatable {
        let epicenter: Double?
    }

    let eventId: String
    let serialNo: Double
    let headline: String?
    let isCanceled: Bool
    let isWarning: Bool?
    let isLastInfo: Bool
    let isPlum: Bool
    let originTime: String?
    let arrivalTime: String?
    let reportTime: String
    let hypocenter: Hypocenter?
    let forecastIntensity: Forecast?
    let accuracy: Accuracy?

    var isLevelMethod: Bool { accuracy?.epicenter == 1 && originTime == nil }
    var isOnePointDetection: Bool { accuracy?.epicenter == 1 && originTime != nil && !isPlum }

    func isNewer(than other: EewReport) -> Bool {
        serialNo > other.serialNo
    }
}

struct EewListResponse: Decodable {
    let items: [EewReport]
}

struct EarthquakeDetail: Decodable, Equatable {
    struct Quantity: Decodable, Equatable {
        let type: String
        let value: Double?
    }

    struct Detailed: Decodable, Equatable {
        let name: String?
    }

    struct Hypocenter: Decodable, Equatable {
        let name: String?
        let detailed: Detailed?
        let coordinates: ApiCoordinates?
        let magnitude: Quantity?
        let depth: Quantity?
    }

    struct IntensityGroup: Decodable, Equatable {
        let intensity: String
        let regions: [String]
    }

    struct Intensity: Decodable, Equatable {
        let maxIntensity: String?
        let intensityTree: [IntensityGroup]?
    }

    let eventId: String
    let earthquakeType: String?
    let originTime: String?
    let arrivalTime: String?
    let hypocenter: Hypocenter?
    let intensity: Intensity?
}

struct EarthquakeResponse: Decodable {
    let earthquake: EarthquakeDetail
}

enum NotificationJSON {
    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }
}
