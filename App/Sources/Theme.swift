import SwiftUI

/// 夕方の石造りの鐘楼。灰色と蜂蜜色の石、木の梁、真鍮の鐘、象牙のドミノ、藍から琥珀の空。
/// 色・書体・角丸・影はここだけで決める。ダークモードでも同じ夕方の塔にする（世界観を時刻で固定するため）。
enum Theme {
    // 石（5 段階）
    static let stoneLight = Color(hex: 0xE3CFA8)   // 日の当たる蜂蜜色の石
    static let stone = Color(hex: 0xC4A97E)        // 石（主）
    static let stoneShade = Color(hex: 0x9A8160)   // 石の影
    static let stoneDeep = Color(hex: 0x5C4A38)    // 目地・奥の壁
    static let wall = Color(hex: 0x3B3029)         // 塔の中の暗い壁

    // 真鍮（鐘・強調）
    static let brass = Color(hex: 0xD3A24A)
    static let brassLight = Color(hex: 0xF4D98C)
    static let brassDeep = Color(hex: 0x8A5F1E)

    // 空（夕方）
    static let skyTop = Color(hex: 0x2F3B63)
    static let skyMid = Color(hex: 0x8C5A6E)
    static let skyLow = Color(hex: 0xE59A5C)
    static let sun = Color(hex: 0xFFD99A)

    // 駒
    static let ivory = Color(hex: 0xF5EDDC)
    static let ivoryShade = Color(hex: 0xD9CCB0)
    static let pip = Color(hex: 0x2B231D)
    static let ebony = Color(hex: 0x3A2A22)
    static let wood = Color(hex: 0x7A5434)
    static let woodLight = Color(hex: 0xA77A4F)

    // 花瓶（白磁と藍）
    static let porcelain = Color(hex: 0xF1F3F6)
    static let cobalt = Color(hex: 0x34508F)

    // 文字（暗い壁の上に明るい文字。明るい地の上に小さい灰色の文字を置かない）
    static let ink = Color(hex: 0xF6EEDD)
    static let inkSoft = Color(hex: 0xD8CBB2)
    static let inkDark = Color(hex: 0x2A2019)

    // 状態の色（小さな点だけ）
    static let danger = Color(hex: 0xC4553B)
    static let good = Color(hex: 0x8DBF7A)

    // 書体：見出しと数字はセリフ、本文は標準
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .semibold, design: .serif) }
    static func number(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .serif).monospacedDigit() }
    static let body = Font.system(.body)
    static let label = Font.system(.footnote, weight: .medium)
    static let caption = Font.system(.caption, weight: .medium)

    // 角丸：石の札 14、ボタン 12、小さな札 8
    static let radiusPanel: CGFloat = 14
    static let radiusButton: CGFloat = 12
    static let radiusChip: CGFloat = 8

    // 動き
    static let tick: Double = 0.26   // 1 こまの秒数
    static let press = Animation.spring(response: 0.22, dampingFraction: 0.6)
    static let settle = Animation.spring(response: 0.45, dampingFraction: 0.85)

    static var sky: LinearGradient {
        LinearGradient(colors: [skyTop, skyMid, skyLow], startPoint: .top, endPoint: .bottom)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

/// 石を積んだ札（パネル）。上の縁だけ明るく、下に厚み
struct StonePanel: ViewModifier {
    var padding: CGFloat = 14
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: Theme.radiusPanel, style: .continuous)
                    .fill(Theme.stoneDeep)
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.radiusPanel, style: .continuous)
                            .strokeBorder(Theme.stone.opacity(0.55), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.35), radius: 6, y: 3)
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    func stonePanel(padding: CGFloat = 14) -> some View { modifier(StonePanel(padding: padding)) }
}

/// 真鍮の押しボタン（主な操作）
struct BrassButtonStyle: ButtonStyle {
    var prominent = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .serif))
            .foregroundStyle(prominent ? Theme.inkDark : Theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.vertical, 13)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background {
                RoundedRectangle(cornerRadius: Theme.radiusButton, style: .continuous)
                    .fill(prominent
                          ? AnyShapeStyle(LinearGradient(colors: [Theme.brassLight, Theme.brass], startPoint: .top, endPoint: .bottom))
                          : AnyShapeStyle(Theme.wall))
                    .overlay(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: Theme.radiusButton, style: .continuous)
                            .strokeBorder(prominent ? Theme.brassDeep : Theme.stone.opacity(0.6), lineWidth: 1.5)
                    }
                    .allowsHitTesting(false)
            }
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(Theme.press, value: configuration.isPressed)
    }
}
