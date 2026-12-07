//
//  DesignTokens.swift
//  Shared (WidgetExtension / AppIntentExtension)
//
//  アプリ本体のデザイントークンと同値の定義。変更時は両方更新すること。
//  - 色: lib/core/designsystem/extensions/color_theme_extension.dart /
//        text_color_theme_extension.dart / color_palette.dart
//  - フォント: pubspec.yaml (GoogleSansFlex / GoogleSansCode / NotoSansJP)
//

import SwiftUI
import UIKit
import CoreText

enum DesignTokens {
    // MARK: ColorThemeExtension

    static let bg = dynamic(light: 0xF5F8FC, dark: 0x0F141A)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x171E26)
    static let card = dynamic(light: 0xEAF0F7, dark: 0x232D38)
    static let outlineSoft = dynamic(light: 0xD3DDE8, dark: 0x3A4654)

    // MARK: ColorPalette

    static let brand = dynamic(light: 0x2F6FE4, dark: 0x4D8DFF)
    static let brandContainer = dynamic(light: 0xDCE8FF, dark: 0x24344A)

    // MARK: TextColorThemeExtension

    static let textPrimary = dynamic(light: 0x10151C, dark: 0xF3F6FA)
    static let textSecondary = dynamic(light: 0x4A5A6D, dark: 0xC4CCD7)
    static let textTertiary = dynamic(light: 0x738294, dark: 0x98A5B5)

    // MARK: Radius

    static let radiusCard: CGFloat = 24
    static let radiusMd: CGFloat = 16
    static let radiusSm: CGFloat = 12
    static let radiusXs: CGFloat = 8

    /// ライト/ダークで切り替わる動的カラーを生成する
    static func dynamic(light: UInt, dark: UInt) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(
                rgb: traits.userInterfaceStyle == .dark ? dark : light
            )
        })
    }
}

private extension UIColor {
    convenience init(rgb: UInt) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255.0,
            green: CGFloat((rgb >> 8) & 0xFF) / 255.0,
            blue: CGFloat(rgb & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}

// MARK: - App Fonts

/// アプリと同じ GoogleSans 系フォント。拡張のバンドルに可変TTFを同梱し、
/// 実行時登録して使う（拡張では Info.plist の UIAppFonts が効かないため）
enum AppFonts {
    private static let registerOnce: Void = {
        let resources = [
            "GoogleSansFlex[GRAD,ROND,opsz,slnt,wdth,wght]",
            "GoogleSansCode[MONO,wght]",
            "NotoSansJP-Medium",
            "NotoSansJP-Bold",
            "EQBlink",
            "EQBlinkHalf",
            "EQCountdown",
        ]
        for name in resources {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }()

    static func registerIfNeeded() {
        _ = registerOnce
    }

    /// 見出し・本文用（アプリの GoogleSansFlex 相当）。日本語はシステムにフォールバック
    static func flex(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        registerIfNeeded()
        return .custom("Google Sans Flex", size: size).weight(weight)
    }

    /// `Text(appFlex:size:weight:)` が日本語に使う Noto Sans JP。アプリが同梱するのは Medium と Bold だけで、
    /// Flutter は semibold 以上を Bold で描く。同梱していない拡張ではシステムの日本語フォントになる
    static func notoSansJP(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        registerIfNeeded()
        let isBold = [Font.Weight.semibold, .bold, .heavy, .black].contains(weight)
        return .custom(isBold ? "NotoSansJP-Bold" : "NotoSansJP-Medium", size: size)
    }

    /// Google Sans Flex だけで組んだときの行の高さ
    static func flexLineHeight(size: CGFloat) -> CGFloat {
        registerIfNeeded()
        let font = CTFontCreateWithName("Google Sans Flex" as CFString, size, nil)
        return CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font)
    }

    /// 仮名・漢字・和文の約物と全角形。Google Sans Flex に字形が無い範囲
    static func isJapanese(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x3000...0x30FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0xFF00...0xFFEF:
            true
        default:
            false
        }
    }

    /// 1 秒おきの点滅用。偶数の数字が塗りつぶし、奇数の数字が空（`BlinkBlock` 専用）
    static func blink(size: CGFloat) -> Font {
        registerIfNeeded()
        return .custom("EQ Blink", size: size)
    }

    /// 0.5 秒おきの点滅用。0〜4 が塗りつぶし、5〜9 が空（`BlinkBlock` 専用）
    static func blinkHalf(size: CGFloat) -> Font {
        registerIfNeeded()
        return .custom("EQ Blink Half", size: size)
    }

    /// 到達カウントダウン用。システムが描く `0:08.5` を置き換え規則で `8.5秒` に見せる
    static func countdown(size: CGFloat) -> Font {
        registerIfNeeded()
        return .custom("EQ Countdown", size: size)
    }

    /// 数値・時刻など等幅用（アプリの GoogleSansCode 相当）
    static func code(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        registerIfNeeded()
        return .custom("Google Sans Code", size: size).weight(weight)
    }
}

extension Text {
    /// 日本語を Noto Sans JP、それ以外を Google Sans Flex で描く（アプリの EEW カードと同じ組み合わせ）。
    /// `Font.custom` はフォールバック先を指定できず、カスケードリスト付きの `CTFont` は Live Activity の描画で無視される。
    /// Noto Sans JP は行が高く、そのままでは Lock Screen の上限を超えるため、行の高さを固定できる iOS 26 以降に限る
    init(appFlex string: String, size: CGFloat, weight: Font.Weight = .regular) {
        guard #available(iOS 26.0, *) else {
            self = Text(string).font(AppFonts.flex(size: size, weight: weight))
            return
        }
        var attributed = AttributedString()
        var run = ""
        var runIsJapanese = false
        func flush() {
            guard !run.isEmpty else { return }
            var part = AttributedString(run)
            part.font = runIsJapanese
                ? AppFonts.notoSansJP(size: size, weight: weight)
                : AppFonts.flex(size: size, weight: weight)
            attributed.append(part)
            run = ""
        }
        for character in string {
            let isJapanese = character.unicodeScalars.contains { AppFonts.isJapanese($0) }
            if isJapanese != runIsJapanese {
                flush()
                runIsJapanese = isJapanese
            }
            run.append(character)
        }
        flush()
        attributed.lineHeight = .exact(points: AppFonts.flexLineHeight(size: size))
        self.init(attributed)
    }
}
