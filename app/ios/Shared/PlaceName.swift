import Foundation

enum PlaceName {
    static func halfWidth(_ name: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in name.unicodeScalars {
            switch scalar.value {
            case 0x3000:
                scalars.append(" ")
            case 0xFF01...0xFF5E:
                scalars.append(Unicode.Scalar(scalar.value - 0xFEE0) ?? scalar)
            default:
                scalars.append(scalar)
            }
        }
        return String(scalars)
    }
}
