import SwiftUI
import UIKit

struct RGB: Equatable {
    let r: Double
    let g: Double
    let b: Double
    init(_ hex: UInt32) {
        r = Double((hex >> 16) & 0xFF) / 255.0
        g = Double((hex >> 8) & 0xFF) / 255.0
        b = Double(hex & 0xFF) / 255.0
    }
    var hexString: String {
        String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
    init?(hexString: String) {
        let value = hexString.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "#", with: "")
        guard value.count == 6, let number = UInt32(value, radix: 16) else { return nil }
        self.init(number)
    }
    var ui: UIColor { UIColor(red: r, green: g, blue: b, alpha: 1) }
    var color: Color { Color(red: r, green: g, blue: b) }
    func mixed(with other: RGB, amount: Double) -> RGB {
        let t = max(0, min(1, amount))
        return RGB(r: r + (other.r - r) * t, g: g + (other.g - g) * t, b: b + (other.b - b) * t)
    }
    init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }
}

struct IDETheme: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let dark: Bool
    let bg: RGB
    let panel: RGB
    let base: RGB
    let keyword: RGB
    let type: RGB
    let method: RGB
    let string: RGB
    let number: RGB
    let comment: RGB
    let op: RGB
    let property: RGB
    let accent: RGB

    static let all: [IDETheme] = [
        IDETheme(name: "SharpLab Neon", dark: true, bg: RGB(0x0B0E17), panel: RGB(0x141A2A), base: RGB(0xD8DEEB), keyword: RGB(0xC792EA), type: RGB(0x4DE3C2), method: RGB(0xFFD479), string: RGB(0xA6E88A), number: RGB(0xFFAB70), comment: RGB(0x5F7A61), op: RGB(0x6FD3FF), property: RGB(0x8BF0B8), accent: RGB(0x2EE66B)),
        IDETheme(name: "SharpLab Dark", dark: true, bg: RGB(0x1E1F22), panel: RGB(0x18191C), base: RGB(0xD4D4D4), keyword: RGB(0xC586C0), type: RGB(0x4EC9B0), method: RGB(0xDCDCAA), string: RGB(0xCE9178), number: RGB(0xB5CEA8), comment: RGB(0x8B9B70), op: RGB(0xD4D4D4), property: RGB(0x9CDCFE), accent: RGB(0xE8A54B)),
        IDETheme(name: "SharpLab Light", dark: false, bg: RGB(0xFFFFFF), panel: RGB(0xF3F3F3), base: RGB(0x1F2328), keyword: RGB(0xAF00DB), type: RGB(0x2B91AF), method: RGB(0x795E26), string: RGB(0xA31515), number: RGB(0x098658), comment: RGB(0x008000), op: RGB(0x1F2328), property: RGB(0x001080), accent: RGB(0xC47B2B)),
        IDETheme(name: "Horror Ink", dark: true, bg: RGB(0x140C0E), panel: RGB(0x10090A), base: RGB(0xF2D6C9), keyword: RGB(0xE85D4C), type: RGB(0xE7C8B0), method: RGB(0xF2D6C9), string: RGB(0xE8A54B), number: RGB(0xC4A484), comment: RGB(0x6E5A55), op: RGB(0xE85D4C), property: RGB(0xE7C8B0), accent: RGB(0xE85D4C)),
        IDETheme(name: "Rider Dark", dark: true, bg: RGB(0x1E1F22), panel: RGB(0x2B2D30), base: RGB(0xBCBEC4), keyword: RGB(0xCF8E6D), type: RGB(0x56A8F5), method: RGB(0x56A8F5), string: RGB(0x6AAB73), number: RGB(0x2AACB8), comment: RGB(0x7A7E85), op: RGB(0xBCBEC4), property: RGB(0xC77DBB), accent: RGB(0x3574F0)),
        IDETheme(name: "VS Code Dark+", dark: true, bg: RGB(0x1E1E1E), panel: RGB(0x252526), base: RGB(0xD4D4D4), keyword: RGB(0x569CD6), type: RGB(0x4EC9B0), method: RGB(0xDCDCAA), string: RGB(0xCE9178), number: RGB(0xB5CEA8), comment: RGB(0x6A9955), op: RGB(0xD4D4D4), property: RGB(0x9CDCFE), accent: RGB(0x007ACC)),
        IDETheme(name: "Visual Studio Light", dark: false, bg: RGB(0xFFFFFF), panel: RGB(0xF3F3F3), base: RGB(0x1F1F1F), keyword: RGB(0x0000FF), type: RGB(0x267F99), method: RGB(0x74531F), string: RGB(0xA31515), number: RGB(0x098658), comment: RGB(0x008000), op: RGB(0x1F1F1F), property: RGB(0x001080), accent: RGB(0x5C2D91)),
        IDETheme(name: "Solarized Dark", dark: true, bg: RGB(0x002B36), panel: RGB(0x073642), base: RGB(0x839496), keyword: RGB(0x859900), type: RGB(0xB58900), method: RGB(0x268BD2), string: RGB(0x2AA198), number: RGB(0xD33682), comment: RGB(0x586E75), op: RGB(0x93A1A1), property: RGB(0x6C71C4), accent: RGB(0x268BD2)),
        IDETheme(name: "Solarized Light", dark: false, bg: RGB(0xFDF6E3), panel: RGB(0xEEE8D5), base: RGB(0x657B83), keyword: RGB(0x859900), type: RGB(0xB58900), method: RGB(0x268BD2), string: RGB(0x2AA198), number: RGB(0xD33682), comment: RGB(0x93A1A1), op: RGB(0x586E75), property: RGB(0x6C71C4), accent: RGB(0x268BD2)),
        IDETheme(name: "Monokai", dark: true, bg: RGB(0x272822), panel: RGB(0x3E3D32), base: RGB(0xF8F8F2), keyword: RGB(0xF92672), type: RGB(0x66D9EF), method: RGB(0xA6E22E), string: RGB(0xE6DB74), number: RGB(0xAE81FF), comment: RGB(0x75715E), op: RGB(0xF92672), property: RGB(0xFD971F), accent: RGB(0xA6E22E)),
        IDETheme(name: "Dracula", dark: true, bg: RGB(0x282A36), panel: RGB(0x343746), base: RGB(0xF8F8F2), keyword: RGB(0xFF79C6), type: RGB(0x8BE9FD), method: RGB(0x50FA7B), string: RGB(0xF1FA8C), number: RGB(0xBD93F9), comment: RGB(0x6272A4), op: RGB(0xFF79C6), property: RGB(0xFFB86C), accent: RGB(0xBD93F9)),
        IDETheme(name: "Nord", dark: true, bg: RGB(0x2E3440), panel: RGB(0x3B4252), base: RGB(0xD8DEE9), keyword: RGB(0x81A1C1), type: RGB(0x8FBCBB), method: RGB(0x88C0D0), string: RGB(0xA3BE8C), number: RGB(0xB48EAD), comment: RGB(0x616E88), op: RGB(0x81A1C1), property: RGB(0xEBCB8B), accent: RGB(0x88C0D0)),
        IDETheme(name: "One Dark", dark: true, bg: RGB(0x282C34), panel: RGB(0x21252B), base: RGB(0xABB2BF), keyword: RGB(0xC678DD), type: RGB(0xE5C07B), method: RGB(0x61AFEF), string: RGB(0x98C379), number: RGB(0xD19A66), comment: RGB(0x5C6370), op: RGB(0x56B6C2), property: RGB(0xE06C75), accent: RGB(0x61AFEF)),
        IDETheme(name: "GitHub Dark", dark: true, bg: RGB(0x0D1117), panel: RGB(0x161B22), base: RGB(0xC9D1D9), keyword: RGB(0xFF7B72), type: RGB(0x79C0FF), method: RGB(0xD2A8FF), string: RGB(0xA5D6FF), number: RGB(0x79C0FF), comment: RGB(0x8B949E), op: RGB(0xFF7B72), property: RGB(0x7EE787), accent: RGB(0x238636)),
        IDETheme(name: "GitHub Light", dark: false, bg: RGB(0xFFFFFF), panel: RGB(0xF6F8FA), base: RGB(0x24292F), keyword: RGB(0xCF222E), type: RGB(0x0550AE), method: RGB(0x8250DF), string: RGB(0x0A3069), number: RGB(0x0550AE), comment: RGB(0x6E7781), op: RGB(0xCF222E), property: RGB(0x116329), accent: RGB(0x1F883D)),
        IDETheme(name: "SharpLab Ocean", dark: true, bg: RGB(0x071826), panel: RGB(0x0D2A3F), base: RGB(0xCFE8F5), keyword: RGB(0x4CC9F0), type: RGB(0x72EFDD), method: RGB(0xFFD166), string: RGB(0x80ED99), number: RGB(0xFF9E6D), comment: RGB(0x4E7A8A), op: RGB(0x90E0EF), property: RGB(0xB8F2E6), accent: RGB(0x00B4D8)),
        IDETheme(name: "SharpLab Sunset", dark: true, bg: RGB(0x22131F), panel: RGB(0x35202E), base: RGB(0xF5DFD5), keyword: RGB(0xFF7B9C), type: RGB(0xFFC46B), method: RGB(0xFFD166), string: RGB(0xB8E986), number: RGB(0xFF9E6D), comment: RGB(0x8A6A72), op: RGB(0xFFB4A2), property: RGB(0xF9C6D3), accent: RGB(0xFF6B6B)),
        IDETheme(name: "SharpLab Forest", dark: true, bg: RGB(0x0E1F16), panel: RGB(0x183325), base: RGB(0xDDEEDD), keyword: RGB(0x95D5B2), type: RGB(0x74C69D), method: RGB(0xF4D35E), string: RGB(0xB7E4C7), number: RGB(0xF2CC8F), comment: RGB(0x5A7A64), op: RGB(0xA7C957), property: RGB(0xD8F3DC), accent: RGB(0x2D6A4F)),
        IDETheme(name: "SharpLab Mono", dark: true, bg: RGB(0x111111), panel: RGB(0x1E1E1E), base: RGB(0xE8E8E8), keyword: RGB(0xFFFFFF), type: RGB(0xCFCFCF), method: RGB(0xE8E8E8), string: RGB(0xB8B8B8), number: RGB(0xD8D8D8), comment: RGB(0x6E6E6E), op: RGB(0xA8A8A8), property: RGB(0xD0D0D0), accent: RGB(0xF5F5F5))
    ]

    static func named(_ name: String?) -> IDETheme {
        all.first { $0.name == name } ?? all[0]
    }

    var json: String {
        let roles: [(String, RGB)] = [
            ("bg", bg), ("panel", panel), ("base", base), ("keyword", keyword),
            ("type", type), ("method", method), ("string", string), ("number", number),
            ("comment", comment), ("op", op), ("property", property), ("accent", accent)
        ]
        let body = roles.map { "  \"\($0.0)\": \"\($0.1.hexString)\"" }.joined(separator: ",\n")
        return "{\n  \"name\": \"\(name)\",\n  \"dark\": \(dark),\n\(body)\n}"
    }

    static func fromJSON(_ text: String) -> IDETheme? {
        guard let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        func role(_ key: String, fallback: RGB) -> RGB {
            if let value = object[key] as? String, let rgb = RGB(hexString: value) { return rgb }
            return fallback
        }
        let baseTheme = all[0]
        return IDETheme(
            name: (object["name"] as? String) ?? "Моя тема",
            dark: (object["dark"] as? Bool) ?? true,
            bg: role("bg", fallback: baseTheme.bg),
            panel: role("panel", fallback: baseTheme.panel),
            base: role("base", fallback: baseTheme.base),
            keyword: role("keyword", fallback: baseTheme.keyword),
            type: role("type", fallback: baseTheme.type),
            method: role("method", fallback: baseTheme.method),
            string: role("string", fallback: baseTheme.string),
            number: role("number", fallback: baseTheme.number),
            comment: role("comment", fallback: baseTheme.comment),
            op: role("op", fallback: baseTheme.op),
            property: role("property", fallback: baseTheme.property),
            accent: role("accent", fallback: baseTheme.accent)
        )
    }
}
