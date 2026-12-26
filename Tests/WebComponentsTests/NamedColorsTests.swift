import CSSBuilder
import DesignTokens
import Foundation
import WebTypes
import XCTest

/// The named colors (user, 2026-10-11): twelve OKLCH hues 30° apart from
/// pure red's, and gray, each at its scheme's APCA level against the
/// page—Lc 60 by default, Lc 75 for increased contrast—with the most chroma
/// Display P3 allows at that lightness; the sRGB value is its clip (2026-10-14).
final class NamedColorsTests: XCTestCase {
  func testEditorLineMirrorsItsSurfaceContrast() {
    let light = NamedColors.currentLineGray(.light)
    let dark = NamedColors.currentLineGray(.dark)
    XCTAssertEqual(light, 248)
    XCTAssertEqual(dark, 10)
    XCTAssertEqual(NamedColors.wcag(light, 255), NamedColors.wcag(dark, 0), accuracy: 0.005)
    XCTAssertEqual(NamedColors.currentLineGray(.lightMoreContrast), light)
    XCTAssertEqual(NamedColors.currentLineGray(.darkMoreContrast), dark)
  }
  func testTheHuesStepThirtyDegreesFromRed() {
    XCTAssertEqual(
      NamedColors.names,
      ["red", "orange", "yellow", "lime", "green", "mint", "cyan", "blue", "indigo", "violet", "magenta", "pink",
       "gray"])
    XCTAssertEqual(NamedColors.redHue, 29.2339, accuracy: 0.0001)
    for (index, name) in NamedColors.hueNames.enumerated() {
      XCTAssertEqual(NamedColors.hue(name), (NamedColors.redHue + 30 * Double(index)).truncatingRemainder(dividingBy: 360))
    }
  }

  /// By APCA in Display P3 (user, 2026-10-12; P3 only 2026-10-14): each hue
  /// at APCA's own level against the page by APCA's P3 luminance—Lc 60 by
  /// default, Lc 75 in increased contrast—its hue kept, the most P3 chroma,
  /// written inside P3; gray achromatic at its level in 8-bit sRGB.
  func testEachStandsAtItsAPCALevelInP3() {
    for scheme in NamedColors.Scheme.allCases {
      let page = scheme.isDark ? 0 : 255
      let level = scheme.isMoreContrast ? NamedColors.namedLcMoreContrast : NamedColors.namedLc
      for name in NamedColors.names {
        let color = NamedColors.color(name, scheme)
        let css = NamedColors.css(name, scheme)
        let parts = css.dropFirst(6).dropLast().split(separator: " ").compactMap { Double($0) }
        XCTAssertEqual(parts.count, 3, css)
        if name == "gray" {
          XCTAssertEqual(color.c, 0)
          let lc = abs(NamedColors.APCA.lc(text: NamedColors.rgb(color), background: (page, page, page)))
          XCTAssertEqual(lc, level, accuracy: 1, "gray \(scheme)")
          XCTAssertNil(NamedColors.cssP3(name, scheme))
          continue
        }
        let p3 = NamedColors.cssP3(name, scheme)!
        XCTAssertEqual(p3, NamedColors.cssP3(color))
        let p3Parts = p3.dropFirst(6).dropLast().split(separator: " ").compactMap { Double($0) }
        XCTAssertEqual(p3Parts[0], color.l, accuracy: 1e-12)
        XCTAssertEqual(p3Parts[1], color.c, accuracy: 1e-12)
        // The sRGB value is the clip, exactly.
        XCTAssertEqual(NamedColors.hex(NamedColors.OKLCH(parts[0], parts[1], parts[2])), NamedColors.clipHex(name, scheme))
        XCTAssertTrue(NamedColors.inDisplayP3(color, tolerance: 1e-12), "\(name) \(scheme) \(css)")
        XCTAssertEqual(color.h, NamedColors.hue(name), accuracy: 1e-4, "\(name) keeps its hue")
        XCTAssertEqual(color.c, NamedColors.maxChromaP3(l: color.l, h: color.h), accuracy: 2e-4, "\(name) most P3 chroma")
        XCTAssertEqual(abs(NamedColors.lcP3(color, on: page)), level, accuracy: 0.1, "\(name) \(scheme) \(css)")
        let clip = NamedColors.rgb(color)
        print(
          "COLOR \(scheme) \(name) \(p3) clip \(NamedColors.clipHex(name, scheme))",
          String(format: "clip Lc %.1f", NamedColors.APCA.lc(text: clip, background: (page, page, page))))
      }
    }
  }

  /// The brand blue (user, 2026-10-14): its P3 value, and its sRGB clip,
  /// the sRGB value everywhere.
  func testTheBrandBlue() {
    XCTAssertEqual(NamedColors.namedLc, 60)
    XCTAssertEqual(NamedColors.namedLcMoreContrast, 75)
    XCTAssertEqual(NamedColors.cssP3("blue", .light), "oklch(0.6374 0.1884 239.2339)")
    XCTAssertEqual(NamedColors.cssP3("blue", .dark), "oklch(0.7528 0.1547 239.2339)")
    XCTAssertEqual(NamedColors.clipHex("blue", .light), "#0095EF")
    XCTAssertEqual(NamedColors.clipHex("blue", .dark), "#34BAFF")
    XCTAssertEqual(NamedColors.clipHex("blue", .lightMoreContrast), "#0074BB")
    XCTAssertEqual(NamedColors.clipHex("blue", .darkMoreContrast), "#8BD3FF")
  }

  /// The sRGB clip is the P3 color in linear sRGB, each channel clipped to
  /// [0, 1], then encoded (as Chrome and Safari draw it on sRGB screens).
  func testTheClipClipsEachChannel() {
    for scheme in NamedColors.Scheme.allCases {
      for name in NamedColors.hueNames {
        let linear = NamedColors.linearSRGB(NamedColors.color(name, scheme))
        func encode(_ v: Double) -> Int {
          let x = min(1, max(0, v))
          return Int(((x <= 0.0031308 ? 12.92 * x : 1.055 * pow(x, 1 / 2.4) - 0.055) * 255).rounded())
        }
        XCTAssertEqual(
          NamedColors.clipHex(name, scheme),
          String(format: "#%02X%02X%02X", encode(linear.r), encode(linear.g), encode(linear.b)), "\(name) \(scheme)")
      }
    }
  }

  /// The final ramp (user, 2026-10-12).
  func testTheNeutralRampsValues() {
    let order: [NamedColors.Neutral] = [
      .fillSecondary, .fillTertiary, .fillGrayQuaternary, .fillQuaternary, .fillGrayTertiary,
      .border, .glyphGrayQuaternary, .glyphGrayTertiary, .glyphGraySecondary, .glyphGray,
    ]
    let light = NamedColors.neutralRamp(.light), dark = NamedColors.neutralRamp(.dark)
    XCTAssertEqual(order.map { light[$0]! }, [248, 241, 234, 227, 220, 148, 127, 105, 104, 21])
    XCTAssertEqual(order.map { dark[$0]! }, [39, 56, 68, 80, 91, 172, 190, 207, 208, 251])
    for scheme in NamedColors.Scheme.allCases {
      let ramp = NamedColors.neutralRamp(scheme)
      print("RAMP \(scheme)", order.map { ramp[$0]! }, "subtle border", ramp[.borderSecondary]!)
    }
  }

  func testIncreasedContrastSubtleFillsCarryBaseTextAtSevenToOne() {
    for scheme in [NamedColors.Scheme.lightMoreContrast, .darkMoreContrast] {
      let base = NamedColors.neutral(.glyphGray, scheme)
      for name in NamedColors.names {
        let subtle = NamedColors.subtle(name, scheme)
        XCTAssertGreaterThanOrEqual(NamedColors.contrast(subtle, base), 7, "\(name) \(scheme) subtle")
      }
    }
  }

  /// Colored fills match the contrast of Neutral Fill 2. Increased contrast
  /// changes the text while keeping the same light or dark fill.
  func testNamedSubtleFillsMatchNeutralFillTwo() {
    let target = NamedColors.apca(NamedColors.neutralRamp(.light)[.fillTertiary]!, on: 255)
    for scheme in NamedColors.Scheme.allCases {
      let standard: NamedColors.Scheme = scheme.isDark ? .dark : .light
      let page = scheme.isDark ? 0.0 : 1.0
      for name in NamedColors.names {
        let subtle = NamedColors.subtle(name, scheme)
        XCTAssertEqual(NamedColors.cssP3(subtle), NamedColors.cssP3(NamedColors.subtle(name, standard)))
        XCTAssertGreaterThanOrEqual(
          NamedColors.contrast(subtle, NamedColors.neutral(.glyphGraySecondary, scheme)),
          scheme.isMoreContrast ? 7 : 4.5, "\(name) \(scheme)")
        if name == "gray" {
          // The sRGB to OKLCH matrix leaves a tiny chroma on equal RGB channels.
          XCTAssertEqual(subtle.c, 0, accuracy: 1e-7)
          XCTAssertEqual(NamedColors.hex(subtle), NamedColors.hex(NamedColors.neutral(.fillTertiary, standard)))
        } else {
          XCTAssertTrue(NamedColors.inDisplayP3(subtle, tolerance: 1e-12), "\(name) \(scheme)")
          XCTAssertEqual(abs(NamedColors.APCA.sapcP3(subtle, background: page)), target, accuracy: 0.03, "\(name) \(scheme)")
        }
      }
    }
  }

  /// An sRGB fallback must render the same 8-bit color as the clip of its P3 fill.
  func testTheSRGBValuesRoundTripToTheSameBytes() {
    for scheme in NamedColors.Scheme.allCases {
      // Every name's sRGB value: the clip's 8 bits.
      var colors = NamedColors.names.map { ($0, NamedColors.oklch(NamedColors.rgb(NamedColors.color($0, scheme)))) }
      colors += NamedColors.names.map {
        ("\($0) subtle", NamedColors.oklch(NamedColors.rgb(NamedColors.subtle($0, scheme))))
      }
      for (name, color) in colors {
        let css = NamedColors.css(color)
        XCTAssertTrue(css.hasPrefix("oklch(") && css.hasSuffix(")"), css)
        let parts = css.dropFirst(6).dropLast().split(separator: " ").compactMap { Double($0) }
        XCTAssertEqual(parts.count, 3, css)
        let value = NamedColors.OKLCH(parts[0], parts[1], parts[2])
        XCTAssertTrue(NamedColors.inGamut(value, tolerance: 1e-12), "\(name) \(scheme) \(css)")
        XCTAssertEqual(NamedColors.hex(value), NamedColors.hex(color), "\(name) \(scheme) \(css)")
      }
    }
  }

  /// APCA 0.0.98G-4g: the reference contrasts.
  func testAPCAMatchesItsReference() {
    let white = (255, 255, 255), black = (0, 0, 0)
    XCTAssertEqual(NamedColors.APCA.lc(text: black, background: white), 106.04, accuracy: 0.01)
    XCTAssertEqual(NamedColors.APCA.lc(text: white, background: black), -107.88, accuracy: 0.01)
    XCTAssertEqual(NamedColors.APCA.lc(text: (248, 248, 248), background: white), 0)
    XCTAssertGreaterThan(NamedColors.APCA.sapc(text: (248, 248, 248), background: white), 0)
  }

  /// The neutral ramp (user, 2026-10-12): achromatic grays, set in light and
  /// mirrored to dark by equal APCA; five fills evenly spaced; WCAG 2 floors.
  func testTheNeutralRampMirrorsByAPCA() {
    let light = NamedColors.neutralRamp(.light), dark = NamedColors.neutralRamp(.dark)
    let fills: [NamedColors.Neutral] = [.fillSecondary, .fillTertiary, .fillGrayQuaternary, .fillQuaternary, .fillGrayTertiary]
    XCTAssertEqual(fills.map { light[$0]! }, [248, 241, 234, 227, 220])
    XCTAssertEqual(fills.map { dark[$0]! }, [39, 56, 68, 80, 91])
    for scheme in NamedColors.Scheme.allCases {
      let ramp = NamedColors.neutralRamp(scheme)
      // The fills stay in increased contrast.
      for fill in fills { XCTAssertEqual(ramp[fill], (scheme.isDark ? dark : light)[fill], "\(fill) \(scheme)") }
      let page = scheme.isDark ? 0 : 255
      func wcag(_ a: Int, _ b: Int) -> Double { NamedColors.wcag(a, b) }
      XCTAssertGreaterThanOrEqual(wcag(ramp[.border]!, page), scheme.isMoreContrast ? 6.9 : 3, "\(scheme) border")
      XCTAssertGreaterThanOrEqual(wcag(ramp[.glyphGrayTertiary]!, page), 4.5, "\(scheme) placeholder")
      XCTAssertGreaterThanOrEqual(wcag(ramp[.glyphGrayTertiary]!, ramp[.fillGrayQuaternary]!), 4.5, "\(scheme) placeholder on subtle")
    }
  }

  /// Fills and foreground strictly ordered by APCA in every scheme: fills,
  /// then border < disabled < placeholder < subtle < base.
  func testTheNeutralRampKeepsItsOrder() {
    let order: [NamedColors.Neutral] = [
      .fillSecondary, .fillTertiary, .fillGrayQuaternary, .fillQuaternary, .fillGrayTertiary,
      .borderSecondary, .border, .glyphGrayQuaternary, .glyphGrayTertiary, .glyphGraySecondary, .glyphGray,
    ]
    for scheme in NamedColors.Scheme.allCases {
      let ramp = NamedColors.neutralRamp(scheme), page = scheme.isDark ? 0 : 255
      let values = order.map { NamedColors.apca(ramp[$0]!, on: page) }
      for (a, b) in zip(values, values.dropFirst()) { XCTAssertLessThan(a, b, "\(scheme) \(order.map { ramp[$0]! })") }
    }
  }

  // MARK: - Wave 47 WP-47A (F15 Guard, F16 Inverted Tokens, F17 Binary Input Border)

  private static func customProperties(in css: String) -> [String: String] {
    var result: [String: String] = [:]
    for line in css.split(whereSeparator: \.isNewline) {
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      guard trimmed.hasPrefix("--"), trimmed.hasSuffix(";"), let colon = trimmed.firstIndex(of: ":") else {
        continue
      }
      let name = String(trimmed[..<colon])
      let value = trimmed[trimmed.index(after: colon)..<trimmed.index(before: trimmed.endIndex)]
      result[name] = value.trimmingCharacters(in: .whitespaces)
    }
    return result
  }

  /// F15 regression guard: default light blue stays at APCA Lc 60 (`#0095EF`),
  /// while increased-contrast light and both dark schemes meet WCAG 2 normal-text
  /// contrast (>= 4.5:1) against the page.
  func testBlueIncreasedContrastAndDarkSchemesMeetWCAGNormalText() {
    XCTAssertEqual(NamedColors.namedLc, 60)
    XCTAssertEqual(NamedColors.namedLcMoreContrast, 75)
    XCTAssertEqual(NamedColors.clipHex(.blue, .light), "#0095EF")
    for scheme in [NamedColors.Scheme.lightMoreContrast, .dark, .darkMoreContrast] {
      XCTAssertGreaterThanOrEqual(
        NamedColors.contrast(NamedColors.color(.blue, scheme), scheme.page),
        4.5,
        "\(scheme) blue must meet WCAG >= 4.5:1 on page"
      )
    }
  }

  /// F17 / Contract 2: `inputBinaryBorderGray` meets WCAG >= 3.0:1 against the
  /// page and every table-row surface (stripe, stripe hover, stripe active) across
  /// all four schemes, while keeping increased-contrast >= 6.9:1 on the page and
  /// leaving `Neutral.allCases` and `--border` untouched.
  func testInputBinaryBorderMeetsThreeToOneAcrossRowSurfaces() {
    XCTAssertEqual(NamedColors.Neutral.allCases.count, 11)
    for scheme in NamedColors.Scheme.allCases {
      let gray = NamedColors.inputBinaryBorderGray(scheme)
      let ramp = NamedColors.neutralRamp(scheme)
      let page = scheme.isDark ? 0 : 255
      let surfaces: [(String, Int)] = [
        ("page", page),
        ("fillSecondary", ramp[.fillSecondary]!),
        ("fillTertiary", ramp[.fillTertiary]!),
        ("fillGrayQuaternary", ramp[.fillGrayQuaternary]!),
      ]
      for (label, surface) in surfaces {
        XCTAssertGreaterThanOrEqual(
          NamedColors.wcag(gray, surface),
          3.0,
          "\(scheme) inputBinaryBorderGray (\(gray)) on \(label) (\(surface))"
        )
      }
      if scheme.isMoreContrast {
        XCTAssertGreaterThanOrEqual(
          NamedColors.wcag(gray, page),
          6.9,
          "\(scheme) inputBinaryBorderGray on page"
        )
      }
      let baseBorder = ramp[.border]!
      if scheme.isDark {
        XCTAssertGreaterThanOrEqual(gray, baseBorder, "\(scheme) at least as strong as base border")
      } else {
        XCTAssertLessThanOrEqual(gray, baseBorder, "\(scheme) at least as strong as base border")
      }
    }
    // Tightest away-from-page gray in standard light: 134 meets >= 3:1 on fill 3 (234), 135 does not.
    XCTAssertEqual(NamedColors.inputBinaryBorderGray(.light), 134)
    XCTAssertLessThan(NamedColors.wcag(135, NamedColors.neutralRamp(.light)[.fillGrayQuaternary]!), 3.0)
  }

  /// F16 / Contract 1: `Scheme.inverted` pairs opposite polarity at the same
  /// contrast level, yielding APCA Lc 60 / Lc 75 against the inverted surface
  /// (`scheme.inverted.page`) for blue, orange, green, red, and gray, plus
  /// WCAG >= 4.5:1 for blue on `.light`, `.lightMoreContrast`, and `.darkMoreContrast`.
  func testInvertedSchemePairingMeetsAPCAAndWCAGOnInvertedSurfaces() {
    XCTAssertEqual(NamedColors.Scheme.light.inverted, .dark)
    XCTAssertEqual(NamedColors.Scheme.lightMoreContrast.inverted, .darkMoreContrast)
    XCTAssertEqual(NamedColors.Scheme.dark.inverted, .light)
    XCTAssertEqual(NamedColors.Scheme.darkMoreContrast.inverted, .lightMoreContrast)

    let checkedNames: [NamedColors.Name] = [.blue, .orange, .green, .red, .gray]
    for scheme in NamedColors.Scheme.allCases {
      let inverted = scheme.inverted
      XCTAssertEqual(inverted.inverted, scheme)
      let invertedPage = inverted.isDark ? 0 : 255
      let level = scheme.isMoreContrast ? NamedColors.namedLcMoreContrast : NamedColors.namedLc
      for name in checkedNames {
        let color = NamedColors.color(name, inverted)
        if name == .gray {
          let lc = abs(
            NamedColors.APCA.lc(
              text: NamedColors.rgb(color),
              background: (invertedPage, invertedPage, invertedPage)
            )
          )
          XCTAssertEqual(lc, level, accuracy: 1, "\(scheme) inverted gray")
        } else {
          XCTAssertEqual(
            abs(NamedColors.lcP3(color, on: invertedPage)),
            level,
            accuracy: 0.1,
            "\(scheme) inverted \(name)"
          )
        }
      }
    }

    for scheme in [NamedColors.Scheme.light, .lightMoreContrast, .darkMoreContrast] {
      let inverted = scheme.inverted
      XCTAssertGreaterThanOrEqual(
        NamedColors.contrast(NamedColors.color(.blue, inverted), inverted.page),
        4.5,
        "\(scheme) inverted blue WCAG on \(inverted) surface"
      )
    }
  }

  /// Contracts 1 & 2: Verify `NamedColorTokensCSS`, `NamedColorTokensP3CSS`,
  /// `NeutralTokensCSS`, `AppliedTokensCSS`, and `WebConstants` emit and export
  /// every inverted color and binary-input border token verbatim.
  func testContract1AndContract2TokensEmittedInCSS() {
    for scheme in NamedColors.Scheme.allCases {
      let namedDecls = Self.customProperties(
        in: CSSBuilder.render { pseudoClass(.root) { NamedColorTokensCSS(scheme) } }
      )
      for name in NamedColors.Name.allCases {
        XCTAssertEqual(
          namedDecls["--glyph-inverted-\(name.rawValue)"],
          NamedColors.css(name, scheme.inverted),
          "\(scheme) --glyph-inverted-\(name.rawValue)"
        )
      }

      let p3Decls = Self.customProperties(
        in: CSSBuilder.render { pseudoClass(.root) { NamedColorTokensP3CSS(scheme) } }
      )
      for hue in NamedColors.Hue.allCases {
        XCTAssertEqual(
          p3Decls["--glyph-inverted-\(hue.rawValue)"],
          NamedColors.cssP3(hue: hue, scheme.inverted),
          "\(scheme) P3 --glyph-inverted-\(hue.rawValue)"
        )
      }
      XCTAssertNil(p3Decls["--glyph-inverted-gray"], "\(scheme) gray keeps achromatic sRGB value in P3")

      let neutralDecls = Self.customProperties(
        in: CSSBuilder.render { pseudoClass(.root) { NeutralTokensCSS(scheme) } }
      )
      let binaryGray = NamedColors.inputBinaryBorderGray(scheme)
      XCTAssertEqual(
        neutralDecls["--border-input-binary"],
        NamedColors.css(NamedColors.oklch((binaryGray, binaryGray, binaryGray))),
        "\(scheme) --border-input-binary"
      )
      XCTAssertEqual(
        neutralDecls["--border"],
        NamedColors.css(NamedColors.neutral(.border, scheme)),
        "\(scheme) --border unchanged"
      )
      XCTAssertEqual(
        neutralDecls["--border-secondary"],
        NamedColors.css(NamedColors.neutral(.borderSecondary, scheme)),
        "\(scheme) --border-secondary unchanged"
      )
    }

    let appliedDecls = Self.customProperties(
      in: CSSBuilder.render { pseudoClass(.root) { AppliedTokensCSS() } }
    )
    let expectedInvertedApplied: [(String, String, CSS.Color)] = [
      ("--color-link-inverted", "var(--glyph-inverted-blue)", colorLinkInverted),
      (
        "--color-link-inverted-hover",
        "color-mix(in oklab, var(--glyph-inverted-blue) 80%, var(--extreme-inverted))",
        colorLinkInvertedHover
      ),
      (
        "--color-link-inverted-active",
        "color-mix(in oklab, var(--glyph-inverted-blue) 65%, var(--extreme-inverted))",
        colorLinkInvertedActive
      ),
      ("--color-link-inverted-focus", "var(--glyph-inverted-blue)", colorLinkInvertedFocus),
      ("--color-link-inverted-visited", "var(--glyph-inverted-orange)", colorLinkInvertedVisited),
      (
        "--color-link-inverted-visited-hover",
        "color-mix(in oklab, var(--glyph-inverted-orange) 80%, var(--extreme-inverted))",
        colorLinkInvertedVisitedHover
      ),
      (
        "--color-link-inverted-visited-active",
        "color-mix(in oklab, var(--glyph-inverted-orange) 65%, var(--extreme-inverted))",
        colorLinkInvertedVisitedActive
      ),
      ("--color-green-inverted", "var(--glyph-inverted-green)", colorGreenInverted),
      (
        "--color-green-inverted-hover",
        "color-mix(in oklab, var(--glyph-inverted-green) 80%, var(--extreme-inverted))",
        colorGreenInvertedHover
      ),
      (
        "--color-green-inverted-active",
        "color-mix(in oklab, var(--glyph-inverted-green) 65%, var(--extreme-inverted))",
        colorGreenInvertedActive
      ),
      ("--color-red-inverted", "var(--glyph-inverted-red)", colorRedInverted),
      (
        "--color-red-inverted-hover",
        "color-mix(in oklab, var(--glyph-inverted-red) 80%, var(--extreme-inverted))",
        colorRedInvertedHover
      ),
      (
        "--color-red-inverted-active",
        "color-mix(in oklab, var(--glyph-inverted-red) 65%, var(--extreme-inverted))",
        colorRedInvertedActive
      ),
      ("--color-gray-inverted", "var(--glyph-inverted-gray)", colorGrayInverted),
      (
        "--color-gray-inverted-hover",
        "color-mix(in oklab, var(--glyph-inverted-gray) 80%, var(--extreme-inverted))",
        colorGrayInvertedHover
      ),
      (
        "--color-gray-inverted-active",
        "color-mix(in oklab, var(--glyph-inverted-gray) 65%, var(--extreme-inverted))",
        colorGrayInvertedActive
      ),
    ]
    for (token, expectedValue, constant) in expectedInvertedApplied {
      XCTAssertEqual(appliedDecls[token], expectedValue, token)
      XCTAssertEqual(constant.value, "var(\(token))", token)
    }

    XCTAssertEqual(borderInputBinary.value, "var(--border-input-binary)")
    XCTAssertEqual(appliedDecls["--border-color-input-binary"], "var(--border-input-binary)")
    XCTAssertEqual(
      appliedDecls["--border-color-input-binary-hover"],
      glyphColor(from: borderColorInputBinary, lShift: glyphLHoverOffset).value
    )
    XCTAssertEqual(
      appliedDecls["--border-color-input-binary-active"],
      glyphColor(from: borderColorInputBinary, lShift: glyphLActiveOffset).value
    )
    XCTAssertEqual(appliedDecls["--border-color-base"], "var(--border)")
    XCTAssertEqual(appliedDecls["--border-color-subtle"], "var(--border-secondary)")
  }
}
