import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes
#if SERVER
  import Foundation
#endif

/// Editable page control: previous / `[n]` of `M` / next.
///
/// - ``Size/normal``—table / list footers (44px targets, spaced layout)
/// - ``Size/medium``—chrome pagers (session, artifact, instance switcher,
///   legends): ButtonView's medium, 40px targets, 16px text, 16px chevrons;
///   on a phone small, as every control (`ButtonView.phoneStep`): 32px
///   targets, 14px text
///
/// URL mode (`previousUrl` / `nextUrl`) is hydrated by
/// ``PaginationHydration``. Query / custom mode sets `kind` and prev/next
/// `data` attributes; the host page binds those (e.g. SessionHydration).
public struct PaginationView: HTMLContent {
  public enum Size: String, Sendable {
    case normal
    case medium
    /// A dialog's table's pager (user, 2026-10-12): its text a large
    /// control's 18px, its targets and number box 48; on a phone, medium
    /// (`ButtonView.phoneStep`).
    case large
  }

  /// Rows a page, every paged list and table on the site alike (user,
  /// 2026-10-11): the one number each pages by.
  public static let perPage = 100

  /// Options a dropdown or combobox lists at most, every option list on
  /// the site alike: as many as a page's rows (user, 2026-11-05). A list
  /// cut short ends in a note ("Showing the first 100.").
  public static let perList = perPage

  public let currentPage: Int
  public let totalPages: Int
  public let previousUrl: String?
  public let nextUrl: String?
  public let baseURL: String?
  public let canonicalPage: Int?
  public let size: Size
  public let showControls: Bool
  public let kind: String
  public let queryParam: String
  public let stripParams: [String]
  public let fragment: String?
  public let inputID: String?
  public let totalID: String?
  public let totalDisplay: String?
  public let ariaLabel: String
  public let inputAriaLabel: String
  public let previousAriaLabel: String
  public let nextAriaLabel: String
  public let previousDisabled: Bool
  public let nextDisabled: Bool
  public let previousData: [(String, String)]
  public let nextData: [(String, String)]
  /// What stands between the chevrons in place of the page number and its
  /// total, itself and unwrapped: a stepper's own control (a tree's "+
  /// Testament 1.2." button, user 2026-11-03). Empty draws the page number.
  let indicator: [DOM.Node]
  let `class`: String

  public init(
    currentPage: Int? = nil,
    totalPages: Int = 0,
    previousUrl: String? = nil,
    nextUrl: String? = nil,
    baseURL: String? = nil,
    canonicalPage: Int? = nil,
    size: Size = .normal,
    showControls: Bool = true,
    kind: String = "",
    queryParam: String = "page",
    stripParams: [String] = [],
    fragment: String? = nil,
    inputID: String? = nil,
    totalID: String? = nil,
    totalDisplay: String? = nil,
    ariaLabel: String = "Pagination",
    inputAriaLabel: String = "Page number",
    previousAriaLabel: String = "Previous page",
    nextAriaLabel: String = "Next page",
    previousDisabled: Bool? = nil,
    nextDisabled: Bool? = nil,
    previousData: [(String, String)] = [],
    nextData: [(String, String)] = [],
    class: String = "",
    @HTMLBuilder indicator: () -> [DOM.Node] = { [] }
  ) {
    self.indicator = indicator()
    self.totalPages = max(0, totalPages)
    self.currentPage = max(1, currentPage ?? 1)
    self.previousUrl = previousUrl
    self.nextUrl = nextUrl
    self.baseURL = baseURL
    self.canonicalPage = canonicalPage
    self.size = size
    self.showControls = showControls
    self.kind = kind
    self.queryParam = queryParam
    self.stripParams = stripParams
    self.fragment = fragment
    self.inputID = inputID
    self.totalID = totalID
    self.totalDisplay = totalDisplay
    self.ariaLabel = ariaLabel
    self.inputAriaLabel = inputAriaLabel
    self.previousAriaLabel = previousAriaLabel
    self.nextAriaLabel = nextAriaLabel
    self.previousDisabled = previousDisabled ?? stringEquals(previousUrl, nil)
    self.nextDisabled = nextDisabled ?? stringEquals(nextUrl, nil)
    self.previousData = previousData
    self.nextData = nextData
    self.`class` = `class`
  }

  /// Number of base-10 digits needed to display a positive page number (at least 1).
  public static func decimalDigits(of value: Int) -> Int {
    var digits = 1
    var n = value
    while n >= 10 {
      n /= 10
      digits += 1
    }
    return digits
  }

  /// CSS length expression for `--page-box-width`, shared between server
  /// rendering and client hydration (`ArtifactView.updateUI`).
  public static func boxWidthCSS(digitCount: Int, size: Size) -> String {
    let digits = max(1, digitCount)
    let chrome: Bool
    switch size {
    case .normal: chrome = false
    case .medium, .large: chrome = true
    }
    // The number box's inset: its control size's.
    let inset: CSS.Length
    switch size {
    case .large: inset = ButtonView.ButtonSize.large.padding
    default: inset = spacing8
    }
    // The number, the box's inset at both sides (a medium control's 8)
    // and its border; a sans number's figures run a little wider than a
    // mono `ch`.
    let width = chrome
      ? calc("\(ch(digits).value) + \(inset.value) * 2 + \(borderWidthBase.value) * 2")
      : calc("\(ch(digits).value) + \(spacing8.value) * 2 + \(borderWidthBase.value) * 2 + \(spacing4.value)")
    return width.value
  }

  /// Resolves a raw pager input string into a committed page number in
  /// `1...max(1, totalPages)`. Strict integers (parsed as `Int64` to avoid
  /// wasm32 `Int32` overflow) clamp to bounds; empty, fractional, or malformed
  /// values restore `currentPage` clamped to bounds.
  public static func resolvePageInput(_ raw: String, currentPage: Int, totalPages: Int) -> Int {
    let safeTotal = max(1, totalPages)
    let fallback = max(1, min(safeTotal, currentPage))
    let trimmed = stringTrim(raw)
    guard !stringIsEmpty(trimmed), let parsed = parseInt64(trimmed) else {
      return fallback
    }
    if parsed < 1 { return 1 }
    if parsed > Int64(safeTotal) { return safeTotal }
    return Int(parsed)
  }

  /// Whether submitting `page` in a URL-backed pager should trigger navigation.
  /// Skips redundant reloads when there is only a single page (`data-count="1"`)
  /// and the submitted page already equals the active page (`data-index`).
  public static func shouldNavigate(
    toPage page: String,
    currentIndex: String,
    totalCount: String
  ) -> Bool {
    if stringIsEmpty(page) { return false }
    if stringEquals(totalCount, "1") && stringEquals(page, currentIndex) {
      return false
    }
    return true
  }

  public func build() -> DOM.Node {
    let safeTotal = max(1, totalPages)
    let safePage = max(1, min(currentPage, safeTotal))
    let totalPagesStr = totalDisplay ?? (totalPages > 0 ? formatNumberWithCommas(totalPages) : "—")
    let digitCount: Int
    if let display = totalDisplay {
      if stringEquals(display, "—") || stringIsEmpty(display) {
        digitCount = max(1, Self.decimalDigits(of: safePage))
      } else {
        digitCount = max(1, max(display.unicodeScalars.count, Self.decimalDigits(of: safePage)))
      }
    } else {
      let digitSource = "\(safeTotal)"
      digitCount = max(1, digitSource.unicodeScalars.count)
    }
    // The chrome size (medium) sets "of" and the total apart and keeps its
    // chevrons beside the number.
    let chrome: Bool
    switch size {
    case .normal: chrome = false
    case .medium, .large: chrome = true
    }
    let inputWidth = Self.boxWidthCSS(digitCount: digitCount, size: size)
    let useButtons = stringEquals(previousUrl, nil) && stringEquals(nextUrl, nil) && showControls
    // Its chevrons (user, 2026-11-03): subtle icon-only circles one size
    // smaller than the control between them—a large one's medium, a
    // medium one's small—stepping down with it on a phone
    // (`ButtonView.phoneStep`): a link where it pages by URL, a button
    // where its page binds it, disabled where there is no page that way.
    // `pagination-prev` / `pagination-next` name them for the pages that
    // bind them, `pagination-disabled` marks one disabled.
    let chevronSize: ButtonView.ButtonSize
    switch size {
    case .large: chevronSize = .medium
    case .medium, .normal: chevronSize = .small
    }
    func chevron(next: Bool) -> DOM.Node {
      let url = next ? nextUrl : previousUrl
      let disabled = stringEquals(url, nil) && (!useButtons || (next ? nextDisabled : previousDisabled))
      let base = next ? "pagination-next" : "pagination-prev"
      let classes = disabled ? stringJoin([base, "pagination-disabled"], separator: " ") : base
      if next {
        return ButtonView(
          icon: ChevronRightIconView(size: chevronSize.iconSize), weight: .subtle, size: chevronSize,
          disabled: disabled, url: url, ariaLabel: nextAriaLabel, class: classes, borderRadius: .circle,
          data: nextData
        ).build()
      }
      return ButtonView(
        icon: ChevronLeftIconView(size: chevronSize.iconSize), weight: .subtle, size: chevronSize,
        disabled: disabled, url: url, ariaLabel: previousAriaLabel, class: classes, borderRadius: .circle,
        data: previousData
      ).build()
    }

    let sizeClass = "pagination-size-\(size.rawValue)"
    let rootClass = stringIsEmpty(`class`)
      ? stringJoin(["pagination-view", sizeClass], separator: " ")
      : stringJoin(["pagination-view", sizeClass, `class`], separator: " ")

    let root = section {
      if showControls {
        div {
          chevron(next: false)
        }
        .class("pagination-previous-container")
      }

      if !indicator.isEmpty {
        // A stepper's own control, itself between the chevrons.
        indicator
      } else {
        div {
          if let inputID {
            let field = input()
              .type(.number)
              .id(inputID)
              .value("\(safePage)")
              .class("page-box")
              .min(1)
              .max(safeTotal)
              .ariaLabel(inputAriaLabel)
              .addingAttribute("style", "--page-box-width: \(inputWidth)")
              .addingAttribute("size", "\(digitCount)")
            if stringIsEmpty(kind) {
              field.name("page")
            } else {
              field
            }
          } else {
            let field = input()
              .type(.number)
              .value("\(safePage)")
              .class("page-box")
              .min(1)
              .max(safeTotal)
              .ariaLabel(inputAriaLabel)
              .addingAttribute("style", "--page-box-width: \(inputWidth)")
              .addingAttribute("size", "\(digitCount)")
            if stringIsEmpty(kind) {
              field.name("page")
            } else {
              field
            }
          }

          if chrome {
            span { "of" }
              .class("pagination-term")
            if let totalID {
              span { totalPagesStr }
                .id(totalID)
                .class("pagination-total")
            } else {
              span { totalPagesStr }
                .class("pagination-total")
            }
          } else {
            span { "of \(totalPagesStr)" }
              .class("pagination-total")
          }
        }
        .class("pagination-indicator")
      }

      if showControls {
        div {
          chevron(next: true)
        }
        .class("pagination-next-container")
      }
    }
    .class(rootClass)
    .data("size", size.rawValue)
    .data("index", "\(safePage)")
    .data("count", "\(safeTotal)")
    .data("pager-kind", kind)
    .data("page-param", queryParam)
    .ariaLabel(ariaLabel)

    var cleanStripParams: [String] = []
    for param in stripParams where !stringIsEmpty(param) {
      cleanStripParams.append(param)
    }
    let withStrip = cleanStripParams.isEmpty
      ? root
      : root.data("page-strip", stringJoin(cleanStripParams, separator: ","))
    let normalizedFragment = fragment.map { stringRemovePrefix($0, "#") } ?? ""
    let withFragment = stringIsEmpty(normalizedFragment)
      ? withStrip
      : withStrip.data("page-fragment", normalizedFragment)
    let normalizedBaseURL = baseURL ?? ""
    let withBaseURL = stringIsEmpty(normalizedBaseURL)
      ? withFragment
      : withFragment.data("page-base-url", normalizedBaseURL)
    let canonicalText = canonicalPage.map { $0 >= 1 ? intToString($0) : "" } ?? ""
    let withCanonical = stringIsEmpty(canonicalText)
      ? withBaseURL
      : withBaseURL.data("page-canonical", canonicalText)

    return withCanonical
      .style {
      selector("&") {
        display(.flex)
        flexDirection(.row)
        justifyContent(.spaceBetween)
        alignItems(.center)
        maxWidth(px(600))
        margin(0, .auto)
        // Its parts (chevron, indicator, chevron) apart: 4 across sizes,
        // including on a phone (4px grid).
        gap(spacing4)
      }
      // Every pager medium (user, 2026-10-10): its text a medium
      // control's 16px, its targets and number box 40.
      selector("&.pagination-size-medium") {
        justifyContent(.flexStart)
        maxWidth(.none)
        margin(0)
        gap(spacing4)
        flexShrink(0)
        color(colorBase)
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightSmall22)
      }
      selector(".pagination-previous-container", ".pagination-next-container") {
        flex(1)
        display(.flex)
      }
      descendant(".pagination-previous-container") { justifyContent(.flexStart) }
      descendant(".pagination-next-container") { justifyContent(.flexEnd) }
      selector(
        "&.pagination-size-medium .pagination-previous-container", "&.pagination-size-medium .pagination-next-container",
        "&.pagination-size-large .pagination-previous-container", "&.pagination-size-large .pagination-next-container"
      ) {
        flex(0)
      }
      descendant(".pagination-indicator") {
        display(.flex)
        flexDirection(.row)
        alignItems(.center)
        justifyContent(.center)
        gap(spacing8)
      }
      descendant(".page-box") {
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        color(colorBase)
        fontWeight(fontWeightNormal)
        // A medium control: 8 on every side of the 22px line, 40.
        padding(ButtonView.ButtonSize.medium.padding)
        lineHeight(lineHeightSmall22)
        border(borderWidthBase, .solid, borderColorBase)
        borderRadius(borderRadiusBase)
        backgroundColor(backgroundColorBase)
        textAlign(.center)
        display(.inlineBlock)
        transition(.borderColor, s(0.2), .ease)
        outline(.none)
        boxSizing(.borderBox)
        mozAppearance(.textfield)
        webkitAppearance(.none)
        margin(0)
      }
      // 16, as the pager's text (and iOS Safari zooms the page into an
      // input under 16 as it takes focus): 8 + 22 + 8 + the border, 40.
      selector("&.pagination-size-medium .page-box") {
        fontFamily(typographyFontMono)
        fontSize(fontSizeMedium16)
        // A medium control: 8 on every side, 40.
        padding(ButtonView.ButtonSize.medium.padding)
        borderColor(borderColorBase)
        transition(.none)
      }
      descendant(".page-box") { CSS.Property("width", "var(--page-box-width)") }
      // In a part drawn disabled (`DisabledRegion`), its page box a
      // disabled field: the disabled ground and border, its number in the
      // base color; its chevrons disabled buttons (`ButtonView`).
      selector(":where([data-disabled-region='true']) & .page-box") {
        backgroundColor(backgroundColorDisabled).important()
        borderColor(borderColorDisabled).important()
        cursor(cursorNotAllowed)
      }
      selector(
        "input.page-box[type=number]::-webkit-outer-spin-button",
        "input.page-box[type=number]::-webkit-inner-spin-button"
      ) {
        webkitAppearance(.none).important()
        margin(0).important()
        display(.none).important()
      }
      descendant(".page-box:focus") {
        borderColor(colorBlue).important()
        outline(borderWidthBase, .solid, borderColorBlueFocus)
        outlineOffset(px(0))
      }
      descendant(".page-box:hover") { borderColor(borderColorBase) }
      descendant(".pagination-term") {
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        color(colorBase)
        fontWeight(fontWeightNormal)
        whiteSpace(.nowrap)
      }
      descendant(".pagination-total") {
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        color(colorSubtle)
        fontWeight(fontWeightNormal)
        whiteSpace(.nowrap)
      }
      selector("&.pagination-size-medium .pagination-term") { fontSize(fontSizeMedium16) }
      selector("&.pagination-size-medium .pagination-total") {
        fontFamily(typographyFontMono)
        fontSize(fontSizeMedium16)
        color(colorBase)
      }
      // Large: 18px text, 48 targets and number box, 12 inside it.
      selector("&.pagination-size-large") {
        justifyContent(.flexStart)
        maxWidth(.none)
        margin(0)
        gap(spacing4)
        flexShrink(0)
        color(colorBase)
        fontFamily(typographyFontSans)
        fontSize(fontSizeLarge18)
        lineHeight(lineHeightSmall22)
      }
      selector("&.pagination-size-large .page-box") {
        fontFamily(typographyFontMono)
        fontSize(fontSizeLarge18)
        padding(ButtonView.ButtonSize.large.padding)
        borderColor(borderColorBase)
        transition(.none)
      }
      selector("&.pagination-size-large .pagination-term") { fontSize(fontSizeLarge18) }
      selector("&.pagination-size-large .pagination-total") {
        fontFamily(typographyFontMono)
        fontSize(fontSizeLarge18)
        color(colorBase)
      }
      // Option B (`ButtonView.phoneStep`): on a phone every pager steps
      // one size down, as every control does—large to medium, medium to
      // small (32, its text 14px)—its buttons, its number box and its gap
      // together.
      media(maxWidth(maxWidthBreakpointPhoneNarrow)) {
        selector("\(ButtonView.phoneStep) &.pagination-size-large") {
          gap(spacing4).important()
        }
        selector("\(ButtonView.phoneStep) &.pagination-size-medium", "\(ButtonView.phoneStep) &.pagination-size-normal") {
          gap(spacing4).important()
        }
        selector("\(ButtonView.phoneStep) &.pagination-size-normal .page-box") {
          padding(ButtonView.ButtonSize.small.padding).important()
          fontSize(fontSizeSmall14).important()
        }
        selector("\(ButtonView.phoneStep) &.pagination-size-normal .pagination-total") {
          fontSize(fontSizeSmall14).important()
        }
        selector("\(ButtonView.phoneStep) &.pagination-size-large .page-box") {
          padding(ButtonView.ButtonSize.medium.padding).important()
          fontSize(fontSizeMedium16).important()
        }
        selector(
          "\(ButtonView.phoneStep) &.pagination-size-large .pagination-term",
          "\(ButtonView.phoneStep) &.pagination-size-large .pagination-total"
        ) {
          fontSize(fontSizeMedium16).important()
        }
        selector("\(ButtonView.phoneStep) &.pagination-size-medium .page-box") {
          padding(ButtonView.ButtonSize.small.padding).important()
          fontSize(fontSizeSmall14).important()
        }
        selector(
          "\(ButtonView.phoneStep) &.pagination-size-medium .pagination-term",
          "\(ButtonView.phoneStep) &.pagination-size-medium .pagination-total"
        ) {
          fontSize(fontSizeSmall14).important()
        }
      }
    }
  }
}

#if CLIENT
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  extension PaginationView {
    /// Updates both `--page-box-width` and `size` on a host-owned pager's number
    /// input whenever the known digit count changes, sharing the server sizing
    /// calculation.
    public static func updateBoxWidth(of input: DOM.Element, digitCount: Int, size: Size = .medium) {
      let digits = max(1, digitCount)
      input.style.setProperty("--page-box-width", boxWidthCSS(digitCount: digits, size: size))
      input.setAttribute("size", intToString(digits))
    }
  }

  public class PaginationHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: PaginationHydration?

    public init() {
      hydrate(in: document.body)
    }

    public static func hydrateIfPresent() {
      guard document.querySelector(".pagination-view") != nil else { return }
      instance = PaginationHydration()
    }

    /// The pagers a fragment brought in after the page was hydrated
    /// (`FragmentHostView`), each bound once.
    public static func hydrate(in root: DOM.Element) {
      if let instance { instance.hydrate(in: root) } else { instance = PaginationHydration() }
    }

    private func hydrate(in root: DOM.Element) {
      let paginationViews = root.querySelectorAll(".pagination-view")
      for view in paginationViews {
        if stringEquals(view.dataset["paginationHydrated"] ?? "", "true") { continue }
        view.dataset["paginationHydrated"] = "true"
        // Host-owned pagers (session / instance)—skip URL navigation.
        let kind = view.getAttribute("data-pager-kind") ?? ""
        if !stringIsEmpty(kind) { continue }

        let inputEl = view.querySelector(".page-box")
        _ = inputEl?.addEventListener(.input) { _ in
          view.removeAttribute(data("last-submitted-page"))
        }
        _ = inputEl?.addEventListener(.keydown) { [self] (event: Event) in
          let key = event.key
          if stringEquals(key, "ArrowUp") {
            event.preventDefault()
            guard let input = inputEl as? HTML.HTMLInputElement else { return }
            let maxAttr = input.getAttribute("max") ?? ""
            let maxVal = max(1, stringIsEmpty(maxAttr) ? 999999 : (parseInt(maxAttr) ?? 999999))
            let cur = PaginationView.resolvePageInput(input.value, currentPage: 1, totalPages: maxVal)
            let next = cur < maxVal ? cur + 1 : maxVal
            input.value = intToString(next)
            view.removeAttribute(data("last-submitted-page"))
            return
          }
          if stringEquals(key, "ArrowDown") {
            event.preventDefault()
            guard let input = inputEl as? HTML.HTMLInputElement else { return }
            let minAttr = input.getAttribute("min") ?? ""
            let minVal = max(1, stringIsEmpty(minAttr) ? 1 : (parseInt(minAttr) ?? 1))
            let maxAttr = input.getAttribute("max") ?? ""
            let maxVal = max(minVal, stringIsEmpty(maxAttr) ? 999999 : (parseInt(maxAttr) ?? 999999))
            let cur = PaginationView.resolvePageInput(input.value, currentPage: minVal, totalPages: maxVal)
            let next = cur > minVal ? cur - 1 : minVal
            input.value = intToString(next)
            view.removeAttribute(data("last-submitted-page"))
            return
          }
          if event.metaKey || event.ctrlKey { return }
          let allowed =
            stringEquals(key, "Enter") || stringEquals(key, "Backspace")
            || stringEquals(key, "Delete") || stringEquals(key, "Tab")
            || stringEquals(key, "ArrowLeft") || stringEquals(key, "ArrowRight")
            || (key.utf8.count == 1 && key.utf8.first.map { $0 >= 48 && $0 <= 57 } ?? false)
          if !allowed {
            event.preventDefault()
            return
          }
          if stringEquals(key, "Enter") {
            event.preventDefault()
            guard let input = (inputEl as? HTML.HTMLInputElement) else { return }
            self.commitPageInput(from: input, in: view, navigate: true)
          }
        }

        _ = inputEl?.addEventListener(.change) { [self] _ in
          guard let input = (inputEl as? HTML.HTMLInputElement) else { return }
          self.commitPageInput(from: input, in: view, navigate: true)
        }

        _ = inputEl?.addEventListener(.blur) { [self] _ in
          guard let input = (inputEl as? HTML.HTMLInputElement) else { return }
          self.commitPageInput(from: input, in: view, navigate: false)
        }
      }
    }

    /// Unified page-input commit routine: clamps strict integers to
    /// `1...totalPages` (via `PaginationView.resolvePageInput`), restores the
    /// committed page on malformed/fractional/empty text, and skips redundant
    /// navigation for an already-committed page.
    private func commitPageInput(from input: HTML.HTMLInputElement, in view: DOM.Element, navigate: Bool) {
      let currentIndex = view.getAttribute("data-index") ?? input.getAttribute("value") ?? "1"
      let totalCount = view.getAttribute("data-count") ?? input.getAttribute("max") ?? "1"
      let maxVal = max(1, parseInt(totalCount) ?? 1)
      let currentVal = max(1, min(maxVal, parseInt(currentIndex) ?? 1))
      let resolved = PaginationView.resolvePageInput(
        input.value, currentPage: currentVal, totalPages: maxVal)
      let page = intToString(resolved)
      input.value = page
      guard navigate else { return }
      guard PaginationView.shouldNavigate(
        toPage: page, currentIndex: currentIndex, totalCount: totalCount)
      else { return }
      if resolved == currentVal { return }
      if stringEquals(page, view.getAttribute(data("last-submitted-page")) ?? "") { return }
      view.setAttribute(data("last-submitted-page"), page)
      self.navigateToPage(page, in: view)
    }

    private func navigateToPage(_ page: String, in view: DOM.Element) {
      let currentIndex = view.getAttribute("data-index") ?? ""
      let totalCount = view.getAttribute("data-count") ?? ""
      guard PaginationView.shouldNavigate(
        toPage: page, currentIndex: currentIndex, totalCount: totalCount)
      else { return }
      let param = view.getAttribute("data-page-param") ?? "page"
      let rawStrip = view.getAttribute("data-page-strip") ?? ""
      var stripParams: [String] = []
      if !stringIsEmpty(rawStrip) {
        for part in stringSplit(rawStrip, separator: ",") {
          let trimmed = stringTrim(part)
          if !stringIsEmpty(trimmed) { stripParams.append(trimmed) }
        }
      }
      let rawFragment = view.getAttribute("data-page-fragment") ?? ""
      let fragment: String? = stringIsEmpty(rawFragment) ? nil : rawFragment
      let rawBaseURL = view.getAttribute("data-page-base-url") ?? ""
      let baseURL: String? = stringIsEmpty(rawBaseURL) ? nil : rawBaseURL
      let rawCanonical = view.getAttribute("data-page-canonical") ?? ""
      let canonicalPage: String? = stringIsEmpty(rawCanonical) ? nil : rawCanonical

      // A list held in a fragment host (a dialog's table) asks the page
      // into the host, from the list it holds; any other, the page.
      if let host = view.closest("[data-fragment-host-view]") {
        FragmentHostView.load(
          host,
          url: ViewerZone.zonedIfCounting(
            PaginationURL.resolvingPage(
              page, baseURL: baseURL, currentURL: FragmentHostView.url(of: host), param: param,
              stripParams: stripParams, fragment: fragment, canonicalPage: canonicalPage)))
        return
      }
      // A list counting the reader's days asks again with their zone.
      window.location.href = ViewerZone.zonedIfCounting(
        PaginationURL.resolvingPage(
          page, baseURL: baseURL, currentURL: window.location.href, param: param,
          stripParams: stripParams, fragment: fragment, canonicalPage: canonicalPage))
    }
  }
#endif
