import Foundation

/// Turns byte counts into short labels the way Finder does (1 KB = 1000 bytes).
public enum SizeFormat {
    private static let units = ["bytes", "KB", "MB", "GB", "TB", "PB"]

    /// "1.2 GB", "980 MB", "12 bytes". Matches Finder's rounding closely.
    public static func string(_ bytes: Int64) -> String {
        if bytes < 1000 { return bytes == 1 ? "1 byte" : "\(max(bytes, 0)) bytes" }
        var value = Double(bytes)
        var unit = 0
        while value >= 1000 && unit < units.count - 1 {
            value /= 1000
            unit += 1
        }
        // Finder shows three significant figures, but whole numbers for KB.
        let text: String
        if unit == 1 || value >= 100 {
            text = String(format: "%.0f", value.rounded())
        } else if value >= 10 {
            text = String(format: "%.1f", value)
        } else {
            text = String(format: "%.2f", value)
        }
        return "\(trimZeros(text)) \(units[unit])"
    }

    /// "12,345 items" or "1 item".
    public static func items(_ count: Int64) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        let number = formatter.string(from: NSNumber(value: count)) ?? "\(count)"
        return count == 1 ? "1 item" : "\(number) items"
    }

    /// A growth amount with a sign, like "+4.2 GB".
    public static func growth(_ bytes: Int64) -> String {
        bytes >= 0 ? "+" + string(bytes) : "-" + string(-bytes)
    }

    private static func trimZeros(_ text: String) -> String {
        guard text.contains(".") else { return text }
        var result = text
        while result.hasSuffix("0") { result.removeLast() }
        if result.hasSuffix(".") { result.removeLast() }
        return result
    }
}
