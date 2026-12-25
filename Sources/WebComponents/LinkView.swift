import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

/// Navigates the user to another page, view or section—or, as a form's
/// submit control (`init(_: .submit, …)`), posts its form while reading exactly
/// as a link: a row of links whose acts are POSTs (Nullify) stays one
/// row of links. As a page's control (`.button`) it acts on the page and
/// never navigates: a term that opens its preview (user, 2026-11-01).
public struct LinkView: HTMLContent {
  public enum LinkWeight: String, Sendable {
    case `default`
    case plain
  }

  /// A link drawn as a button: a form's submit control (`<button
  /// type="submit">`), or a control acting on the page (`<button
  /// type="button">`).
  public enum Submit: Sendable {
    case submit
    case button
  }

  let url: String
  let submits: Bool
  /// As a button, which kind: nil for a link.
  let control: Submit?
  let underlined: Bool
  let redLink: Bool
  let redHover: Bool
  let external: Bool
  /// Opens in a new tab (`target=_blank rel="noopener noreferrer"`), without the external mark.
  let newTab: Bool
  let weight: LinkWeight
  let linkHeight: CSS.Length?
  let content: [DOM.Node]
  let `class`: String
  let title: String?
  /// The link's accessible name where its visible words do not tell it apart
  /// from its neighbors'.
  let ariaLabel: String?
  /// `data-*` attributes on the link, by name without the prefix.
  let data: [(String, String)]

  public init(
    url: String,
    underlined: Bool = false,
    redLink: Bool = false,
    redHover: Bool = false,
    external: Bool = false,
    newTab: Bool = false,
    weight: LinkWeight = .default,
    linkHeight: CSS.Length? = nil,
    class: String = "",
    title: String? = nil,
    ariaLabel: String? = nil,
    data: [(String, String)] = [],
    @HTMLBuilder content: () -> [DOM.Node]
  ) {
    self.url = url
    self.newTab = newTab
    self.data = data
    self.submits = false
    self.control = nil
    self.underlined = underlined
    self.redLink = redLink
    self.redHover = redHover
    self.external = external
    self.weight = weight
    self.linkHeight = linkHeight
    self.content = content()
    self.`class` = `class`
    self.title = title
    self.ariaLabel = ariaLabel
  }

  /// A form's submit control with this link's look: the form posts, the
  /// reader sees a link like those beside it.
  public init(
    _ submit: Submit,
    underlined: Bool = false,
    redLink: Bool = false,
    redHover: Bool = false,
    weight: LinkWeight = .default,
    linkHeight: CSS.Length? = nil,
    class: String = "",
    title: String? = nil,
    ariaLabel: String? = nil,
    data: [(String, String)] = [],
    @HTMLBuilder content: () -> [DOM.Node]
  ) {
    self.url = ""
    self.data = data
    self.submits = true
    self.control = submit
    self.underlined = underlined
    self.redLink = redLink
    self.redHover = redHover
    self.external = false
    self.newTab = false
    self.weight = weight
    self.linkHeight = linkHeight
    self.content = content()
    self.`class` = `class`
    self.title = title
    self.ariaLabel = ariaLabel
  }

  public func build() -> DOM.Node {
    if submits {
      let acts: Bool = {
        if case .button? = self.control { return true }
        return false
      }()
      var control = button { content }
        .type(acts ? .button : .submit)
        .class(stringJoin([linkClasses, "link-submit"], separator: " "))
        .data("height", linkHeight?.value ?? "auto")
      if let title { control = control.title(title) }
      if let ariaLabel { control = control.ariaLabel(ariaLabel) }
      for (name, value) in data { control = control.data(name, value) }
      return control.styleSheet { linkStyle() }
    }
    let safeURL = Self.isSafeURL(url, externalOnly: external)
    var link = a {
      content

      if external && safeURL {
        span { "↗" }
          .class("link-external-icon")
          .ariaHidden(true)
      }
    }
    .class(linkClasses)
    .data("height", linkHeight?.value ?? "auto")
    if safeURL {
      link = link.href(url)
    }

    if let title {
      link = link.title(title)
    }
    if let ariaLabel { link = link.ariaLabel(ariaLabel) }
    for (name, value) in data { link = link.data(name, value) }

    if safeURL {
      if external {
        link =
          link
          .target(.blank)
          .rel(.noopener, .noreferrer)
      } else if newTab {
        link = link.target(.blank).rel(.noopener, .noreferrer)
      }
    }

    return link.styleSheet { linkStyle() }
  }

  /// Strict URL allowlist for `<a href>` / `<img src>` attributes (WASM-safe,
  /// pure UTF-8 scan). Rejects control characters, protocol-relative URLs
  /// (`//`, `/\`, `\/`, `\\`), and non-allowlisted schemes (`javascript:`,
  /// `data:`, `vbscript:`, etc.). When `externalOnly` is true, requires an
  /// explicit `http://` or `https://` URL with a non-empty host.
  public static func isSafeURL(_ raw: String, externalOnly: Bool = false) -> Bool {
    let bytes = Array(raw.utf8)
    var start = 0
    var end = bytes.count
    while start < end && bytes[start] == 0x20 { start += 1 }
    while end > start && bytes[end - 1] == 0x20 { end -= 1 }
    guard start < end else { return false }
    for i in start..<end {
      let b = bytes[i]
      if b < 0x20 || b == 0x7F { return false }
    }
    let count = end - start
    // Reject protocol-relative and backslash-prefixed paths (`//`, `/\`, `\/`, `\\`).
    if count >= 2 {
      let b0 = bytes[start]
      let b1 = bytes[start + 1]
      if (b0 == 0x2F || b0 == 0x5C) && (b1 == 0x2F || b1 == 0x5C) { return false }
    }
    // Scan up to the first `:`, `/`, `?`, or `#` to determine if a scheme is present.
    var colonIndex: Int? = nil
    for i in start..<end {
      let b = bytes[i]
      if b == 0x3A {
        colonIndex = i
        break
      }
      if b == 0x2F || b == 0x3F || b == 0x23 {
        break
      }
    }
    guard let colon = colonIndex else {
      return !externalOnly
    }
    let schemeLen = colon - start
    // Lowercase ASCII scheme comparison without stdlib Unicode normalization.
    func schemeEquals(_ ascii: [UInt8]) -> Bool {
      guard schemeLen == ascii.count else { return false }
      for i in 0..<schemeLen {
        var b = bytes[start + i]
        if b >= 0x41 && b <= 0x5A { b += 32 }
        if b != ascii[i] { return false }
      }
      return true
    }
    if schemeEquals([0x68, 0x74, 0x74, 0x70]) || schemeEquals([0x68, 0x74, 0x74, 0x70, 0x73]) {
      // Require `://` followed by a non-empty host byte (not `/`, `\`, `?`, `#`, or space).
      guard colon + 3 < end, bytes[colon + 1] == 0x2F, bytes[colon + 2] == 0x2F else { return false }
      let hostByte = bytes[colon + 3]
      return hostByte != 0x2F && hostByte != 0x5C && hostByte != 0x3F && hostByte != 0x23 && hostByte != 0x20
    }
    if !externalOnly && schemeEquals([0x6D, 0x61, 0x69, 0x6C, 0x74, 0x6F]) {
      return colon + 1 < end
    }
    return false
  }

  private var linkClasses: String {
    var classes: [String] = ["link-view"]
    switch weight {
    case .plain: classes.append("link-plain")
    case .default: break
    }
    if underlined { classes.append("link-underlined") }
    if redLink { classes.append("link-red") }
    if redHover { classes.append("link-red-hover") }
    if external { classes.append("link-external") }
    if !stringIsEmpty(`class`) { classes.append(`class`) }
    return stringJoin(classes, separator: " ")
  }

  @CSSBuilder
  private func linkStyle() -> [CSSOM.CSSRule] {
    selector("&:not(.link-plain)") {
      cursor(cursorBaseHover)
      color(colorLink)
      textDecoration(.none)
    }
    selector("&.link-red:not(.link-plain)") { color(colorRed) }
    selector("&.link-underlined:not(.link-plain)") { textDecoration(.underline) }
    selector("&:not(.link-plain):hover") { color(colorLinkHover).important() }
    selector("&:not(.link-plain):active") { color(colorLinkActive).important() }
    selector("&.link-red:not(.link-plain):hover") { color(colorRedHover).important() }
    selector("&.link-red:not(.link-plain):active") { color(colorRedActive).important() }
    selector("&.link-red:not(.link-plain):visited") { color(colorRed).important() }
    // A link to a destructive action's page: the link color at rest, red
    // (icon too, through currentColor) once hovered or focused, so it says
    // where it leads. The action itself is the red button on that page.
    selector("&.link-red-hover:not(.link-plain):hover", "&.link-red-hover:not(.link-plain):focus-visible") {
      color(colorRed).important()
    }
    selector("&.link-red-hover:not(.link-plain):active") { color(colorRedActive).important() }
    selector("&.link-plain") {
      display(.flex)
      alignItems(.center)
      gap(spacing8)
      height(.auto)
      fontFamily(typographyFontSans)
      fontSize(fontSizeMedium16)
      fontWeight(fontWeightNormal)
      color(colorBase).important()
      textDecoration(.none)
      borderRadius(borderRadiusBase)
      cursor(cursorBaseHover)
    }
    selector("&.link-plain:hover") { color(colorBlue).important() }
    selector("&.link-plain:active") { color(colorBlue).important() }
    // A plain link to a destructive action's page: base color at rest,
    // red once hovered or focused (user, 2026-10-10).
    selector("&.link-plain.link-red-hover:hover", "&.link-plain.link-red-hover:focus-visible") {
      color(colorRed).important()
    }
    selector("&.link-plain.link-red-hover:active") { color(colorRedActive).important() }
    selector("&.scroll-spy-view[data-active='true']") { fontWeight(fontWeightSemiBold) }
    if let linkHeight {
      selector("&.link-plain[data-height='\(linkHeight.value)']") { height(linkHeight) }
    }
    // :focus-visible, not :focus. A plain :focus rule fires on a mouse
    // click as well as on keyboard navigation, so Chromium drew a ring
    // around every link the moment it was clicked. :focus-visible is the
    // selector that means "focused, and the browser judges a ring useful"—keyboard
    // users keep it, mouse users never see it.
    selector("&:focus-visible") {
      outline(borderWidthThick, .solid, borderColorBlue).important()
      outlineOffset(px(-2)).important()
      borderRadius(borderRadiusBase).important()
    }
    descendant(".link-external-icon") {
      display(.inlineBlock)
      width(sizeIconSmall)
      height(sizeIconSmall)
      marginInlineStart(spacing4)
      verticalAlign(.middle)
      fontSize(sizeIconSmall)
    }
    // As a form's submit control, a button wearing the link: no
    // button box of its own, the link's type and color.
    selector("&.link-submit") {
      CSS.Property("appearance", "none")
      backgroundColor(.transparent)
      border(.none)
      padding(0)
      margin(0)
      fontFamily(typographyFontSans)
      fontSize(fontSizeMedium16)
      CSS.Property("line-height", "inherit")
      cursor(cursorBaseHover)
    }
  }
}
