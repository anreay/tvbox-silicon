import Foundation

extension Data {
    /// Base64 as web pages and tokens write it: "-" and "_" for "+" and "/", no padding needed.
    init?(base64URL text: String) {
        var plain = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        plain += String(repeating: "=", count: (4 - plain.count % 4) % 4)
        self.init(base64Encoded: plain)
    }
}
