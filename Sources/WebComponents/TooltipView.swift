import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

/// A brief message that shows up when a user hovers over a specific part of the UI.
///
/// Hover or focus shows it; a plain click or tap on the trigger opens it
/// and keeps it open until the next click or tap, anywhere, or Escape
/// (user, 2026-10-10). Tooltips sit on icons, never on buttons: an action
/// that cannot be taken now says why when pressed (gnorium-web
/// `ActionGateView`).
///
/// The bubble is a line of text, `tooltip`, or `bubble` markup: several
/// lines, a `LocalTimeView` the client puts in the reader's clock.
///
/// A trigger that holds controls of its own (a reaction pill's buttons)
/// passes `pins: false`: its clicks and taps are its controls', and the
/// tooltip shows on hover and focus alone.
///
/// A bubble of structured content (a session's context bar: its rows and
/// totals) takes the `.popover` appearance: the page's surface, a subtle
/// border and no arrow, opened and placed exactly as a tooltip is.
public struct TooltipView: HTMLContent {
  let bubble: [DOM.Node]
  let placement: Placement
  let font: Font
  let bubbleWidth: Width
  let appearance: Appearance
  let children: [DOM.Node]
  let pins: Bool
  let off: Bool
  let anchorTopPercent: Double?
  let `class`: String

  /// Typeface of the bubble's text: sans for prose, mono for identifiers,
  /// stamps and other machine-shaped values.
  public enum Font: String, Sendable {
    case sans
    case mono
  }

  public enum Placement: String, Sendable, CaseIterable {
    case top
    case topStart = "top-start"
    case topEnd = "top-end"
    case bottom
    case bottomStart = "bottom-start"
    case bottomEnd = "bottom-end"
    case left
    case leftStart = "left-start"
    case leftEnd = "left-end"
    case right
    case rightStart = "right-start"
    case rightEnd = "right-end"

    public enum Side: Sendable {
      case top, bottom, left, right
    }

    public enum Alignment: Sendable {
      case center, start, end
    }

    public var side: Side {
      switch self {
      case .top, .topStart, .topEnd: .top
      case .bottom, .bottomStart, .bottomEnd: .bottom
      case .left, .leftStart, .leftEnd: .left
      case .right, .rightStart, .rightEnd: .right
      }
    }

    public var alignment: Alignment {
      switch self {
      case .top, .bottom, .left, .right: .center
      case .topStart, .bottomStart, .leftStart, .rightStart: .start
      case .topEnd, .bottomEnd, .leftEnd, .rightEnd: .end
      }
    }

    /// The same alignment on the opposite side—where the bubble goes when
    /// its own side has no room.
    public var opposite: Placement {
      switch self {
      case .top: .bottom
      case .topStart: .bottomStart
      case .topEnd: .bottomEnd
      case .bottom: .top
      case .bottomStart: .topStart
      case .bottomEnd: .topEnd
      case .left: .right
      case .leftStart: .rightStart
      case .leftEnd: .rightEnd
      case .right: .left
      case .rightStart: .leftStart
      case .rightEnd: .leftEnd
      }
    }

    /// The other alignment on the same side—start for end, end for start—
    /// where the bubble goes when shifting it along its edge is not enough,
    /// and what a start or end means once the line runs right to left.
    public var mirrored: Placement {
      switch self {
      case .top, .bottom, .left, .right: self
      case .topStart: .topEnd
      case .topEnd: .topStart
      case .bottomStart: .bottomEnd
      case .bottomEnd: .bottomStart
      case .leftStart: .leftEnd
      case .leftEnd: .leftStart
      case .rightStart: .rightEnd
      case .rightEnd: .rightStart
      }
    }
  }

  /// How wide the bubble may grow. A sentence reads best at the standard
  /// 256px; a list of lines ("By … on … at …") reads best a line each, as
  /// wide as the screen allows. A UUID wraps at the standard width like any
  /// other text (user, 2026-10-16).
  public enum Width: String, Sendable {
    case standard
    case wide
  }

  /// How the bubble looks: the inverted tooltip, or a popover's surface
  /// for rows and columns to read (no arrow, the trigger's cursor a
  /// pointer).
  public enum Appearance: String, Sendable {
    case tooltip
    case popover
  }

  public init(
    tooltip: String,
    placement: Placement = .bottom,
    font: Font = .sans,
    width: Width = .standard,
    appearance: Appearance = .tooltip,
    pins: Bool = true,
    off: Bool = false,
    anchorTopPercent: Double? = nil,
    class: String = "",
    @HTMLBuilder content: () -> [DOM.Node]
  ) {
    self.off = off
    self.anchorTopPercent = anchorTopPercent
    self.bubble = [DOM.Text(tooltip)]
    self.bubbleWidth = width
    self.appearance = appearance
    self.placement = placement
    self.font = font
    self.children = content()
    self.pins = pins
    self.`class` = `class`
  }

  public init(
    placement: Placement = .bottom,
    font: Font = .sans,
    width: Width = .standard,
    appearance: Appearance = .tooltip,
    pins: Bool = true,
    off: Bool = false,
    anchorTopPercent: Double? = nil,
    class: String = "",
    @HTMLBuilder bubble: () -> [DOM.Node],
    @HTMLBuilder content: () -> [DOM.Node]
  ) {
    self.off = off
    self.anchorTopPercent = anchorTopPercent
    self.bubble = bubble()
    self.bubbleWidth = width
    self.appearance = appearance
    self.placement = placement
    self.font = font
    self.children = content()
    self.pins = pins
    self.`class` = `class`
  }

  private static func isElementDisabled(_ el: DOM.Element) -> Bool {
    el.attributes.contains(where: { stringEquals($0.0, "disabled") })
  }

  private static func hasNegativeTabIndex(_ el: DOM.Element) -> Bool {
    el.attributes.contains(where: { stringEquals($0.0, "tabindex") && stringEquals($0.1, "-1") })
  }

  private static func hasEnabledInteractiveDescendant(_ nodes: [DOM.Node]) -> Bool {
    for node in nodes {
      if let el = node as? DOM.Element {
        if el.attributes.contains(where: { stringEquals($0.0, "inert") || stringEquals($0.0, "hidden") }) {
          continue
        }
        if !isElementDisabled(el) && !hasNegativeTabIndex(el) {
          if stringEquals(el.tag, "button")
            || stringEquals(el.tag, "select") || stringEquals(el.tag, "textarea")
            || stringEquals(el.tag, "summary")
          {
            return true
          }
          if stringEquals(el.tag, "input")
            && !el.attributes.contains(where: { stringEquals($0.0, "type") && stringEquals($0.1, "hidden") })
          {
            return true
          }
          if stringEquals(el.tag, "a") && el.attributes.contains(where: { stringEquals($0.0, "href") }) {
            return true
          }
          if el.attributes.contains(where: { stringEquals($0.0, "tabindex") }) {
            return true
          }
        }
        if hasEnabledInteractiveDescendant(el.children) { return true }
      } else if let frag = node as? DOM.DocumentFragment {
        if hasEnabledInteractiveDescendant(frag.children) { return true }
      }
    }
    return false
  }

  private static func hasDisabledInteractiveDescendant(_ nodes: [DOM.Node]) -> Bool {
    for node in nodes {
      if let el = node as? DOM.Element {
        if isElementDisabled(el)
          && (stringEquals(el.tag, "button") || stringEquals(el.tag, "input")
            || stringEquals(el.tag, "select") || stringEquals(el.tag, "textarea"))
        {
          return true
        }
        if hasDisabledInteractiveDescendant(el.children) { return true }
      } else if let frag = node as? DOM.DocumentFragment {
        if hasDisabledInteractiveDescendant(frag.children) { return true }
      }
    }
    return false
  }

  private static func hasVisibleTextOrLabel(_ nodes: [DOM.Node]) -> Bool {
    for node in nodes {
      if let text = node as? DOM.Text {
        if !stringIsEmpty(stringTrim(text.content)) { return true }
      } else if let el = node as? DOM.Element {
        if el.attributes.contains(where: { stringEquals($0.0, "aria-label") && !stringIsEmpty($0.1) }) {
          return true
        }
        if hasVisibleTextOrLabel(el.children) { return true }
      } else if let frag = node as? DOM.DocumentFragment {
        if hasVisibleTextOrLabel(frag.children) { return true }
      }
    }
    return false
  }

  public func build() -> DOM.Node {
    let isPopover: Bool
    switch appearance {
    case .popover: isPopover = true
    case .tooltip: isPopover = false
    }
    let isInteractiveBubble = isPopover || Self.hasEnabledInteractiveDescendant(bubble)
    let wrapsDisabledControl = Self.hasDisabledInteractiveDescendant(children)
    let needsKeyboardTrigger = !off && !Self.hasEnabledInteractiveDescendant(children)
    var root = span {
      span {
        children
      }
      .class("tooltip-trigger-content")

      // The font rides on the bubble itself: once portaled to <body> it is no
      // longer inside the trigger, so a page rule scoped to the trigger's
      // ancestors could not reach it. Interactive bubbles wrap their content
      // in `.tooltip-body` so vertical scrolling never clips the `::after`
      // arrow or inflates `scrollHeight` on `.tooltip-content`.
      span {
        if isInteractiveBubble {
          span { bubble }
            .class("tooltip-body")
        } else {
          bubble
        }
      }
      .class("tooltip-content")
      .role(isInteractiveBubble ? .group : .tooltip)
      .data("font", font.rawValue)
      .data("width", bubbleWidth.rawValue)
      .data("appearance", appearance.rawValue)
      .data("interactive", isInteractiveBubble)
    }
    .class(stringIsEmpty(`class`) ? "tooltip-view tooltip-trigger" : "tooltip-view tooltip-trigger \(`class`)")
    .data("tooltip", "true")
    .data("appearance", appearance.rawValue)
    .data("interactive", isInteractiveBubble)
    .data("placement", placement.rawValue)
    .data("pins", pins)
    .data("tooltip-off", off)
    .data("visible", false)
    if let anchorTopPercent {
      root = root.data("anchor-top-pct", doubleToString(min(max(anchorTopPercent, 0), 100)))
    }
    if needsKeyboardTrigger {
      root = root.tabindex(0)
      if pins && !wrapsDisabledControl { root = root.role(.button) }
      if !Self.hasVisibleTextOrLabel(children) {
        root = root.ariaLabel("More information")
      }
    }
    return root.styleSheet {
      selector("&") {
        position(.relative)
        display(.inlineFlex)
        alignItems(.center)
        verticalAlign(.middle)
        cursor(.help)
        // The room a bubble has: the viewport (less its scrollbar, which the
        // hydration measures; `100vw` counts it) less the page's gutter on
        // both sides.
        CSS.Property("--tooltip-room", "calc(var(--tooltip-viewport-width, 100vw) - 2 * \(pageGutter.value))")
      }
      selector("& > .tooltip-trigger-content") {
        display(.inlineFlex)
        alignItems(.center)
        justifyContent(.center)
      }
      // Around a button: keep the button's natural width unless its parent
      // stretches it (e.g. a stacked ButtonGroupView or OutlinerStepperView);
      // a disabled button lets the pointer through to the trigger, which opens
      // the tooltip on it.
      selector("&.button-tooltip") {
        display(.inlineFlex)
      }
      selector("&.button-tooltip .button-view:disabled") {
        pointerEvents(.none)
      }
      // Round a disabled control, never the help cursor (user, 2026-11-03):
      // the pointer says the control is disabled, as over every disabled
      // control, the trigger it may pass through to too; only the bubble's
      // link points.
      selector(
        "&:has(> .tooltip-trigger-content :disabled)",
        "&:has(> .tooltip-trigger-content :disabled) > .tooltip-trigger-content"
      ) {
        cursor(cursorNotAllowed)
      }
      // Until the hydration moves it to <body>, the bubble sits in its
      // trigger, where even a hidden box widens the page it runs past: it
      // takes no box there until it shows.
      selector("&.tooltip-trigger > .tooltip-content") {
        display(.none)
      }
      selector(
        "&.tooltip-trigger:hover > .tooltip-content", "&.tooltip-trigger:focus-within > .tooltip-content",
        "&.tooltip-trigger[data-visible='true'] > .tooltip-content"
      ) {
        display(.block)
      }
      selector("&.tooltip-trigger[tabindex='0']:focus-visible") {
        outline(borderWidthThick, .solid, borderColorBlueFocus)
        outlineOffset(px(2))
        borderRadius(borderRadiusBase)
      }
      // Portal host: on hydration the bubble moves into one of these at the
      // end of <body>, a fixed point set from the trigger's rect. Inside the
      // trigger it inherited every ancestor's stacking context and
      // transform—a legend on a fieldset border painted it under the cards
      // below—and could not be pulled back inside the viewport at a screen edge.
      selector("&[data-portal='true']") {
        position(.fixed)
        display(.block)
        width(0)
        height(0)
        margin(0)
        zIndex(zIndexTooltip)
        pointerEvents(.none)
        // Inert on a box no wider than a point; the hydration reads the room
        // back from here, resolved to pixels.
        CSS.Property("max-width", "var(--tooltip-room)")
      }
      selector("&[data-portal='true'][popover]") {
        position(.fixed)
        CSS.Property("inset", "auto")
        width(0)
        height(0)
        margin(0)
        padding(0)
        border(.none)
        background(.transparent)
        color(.inherit)
        overflow(.visible)
      }
      selector("& .tooltip-content") {
        position(.absolute)
        padding(spacing8)
        // Sized to its text, not to its containing block: an absolutely
        // positioned box otherwise shrinks to the 20px trigger (or the 0px
        // portal host) and a one-sentence byline wrapped to five lines.
        // No floor: the bubble hugs its content plus its padding, a short
        // one as narrow as its words (user, 2026-10-16), and wraps only at
        // its cap.
        width(.maxContent)
        CSS.Property("max-width", "min(\(px(256).value), var(--tooltip-room))")
        // A word longer than the room (a UUID on a phone) breaks rather
        // than run past the bubble.
        overflowWrap(.anywhere)
        backgroundColor(backgroundColorInverted)
        color(colorInverted)
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        fontWeight(fontWeightNormal)
        lineHeight(lineHeightSmall22)
        borderRadius(borderRadiusBase)
        whiteSpace(.normal)
        // The help cursor is the trigger's alone. The bubble is text to read
        // and select, so it takes the browser's own cursor: the text beam
        // over its words, the arrow around them, the hand on a link.
        cursor(.auto)
        opacity(0)
        pointerEvents(.none)
        visibility(.hidden)
        transition(transitionPropertyFade, transitionDurationBase, transitionTimingFunctionSystem)
        zIndex(zIndexTooltip)
        textAlign(.start)
        backfaceVisibility(.hidden)
      }
      // A stamp in the bubble (`LocalTimeView`) reads as the bubble's text.
      selector("& .tooltip-content time") {
        color(colorInverted).important()
        fontSize(fontSizeMedium16).important()
      }
      selector("& .tooltip-content[data-width='wide']") {
        CSS.Property("max-width", "var(--tooltip-room)")
      }
      selector("& .tooltip-content[data-font='mono']") {
        fontFamily(typographyFontMono)
      }
      // Interactive tooltips and popovers keep `.tooltip-content` unclipped
      // (`overflow: visible`) so its `::after` arrow never clips or triggers
      // phantom scrollbars; padding and scrolling live on `> .tooltip-body`.
      selector(
        "& .tooltip-content[data-interactive='true']",
        "& .tooltip-content[data-appearance='popover']"
      ) {
        boxSizing(.borderBox)
        padding(0)
      }
      selector(
        "& .tooltip-content[data-interactive='true'] > .tooltip-body",
        "& .tooltip-content[data-appearance='popover'] > .tooltip-body"
      ) {
        display(.block)
        boxSizing(.borderBox)
        padding(spacing8)
        CSS.Property("max-height", "var(--tooltip-max-height, calc(100dvh - 16px))")
        overflowY(.auto)
        CSS.Property("overscroll-behavior", "contain")
        CSS.Property("border-radius", "inherit")
      }
      // Inverted surface semantic link, tone, and focus tokens (opposite
      // polarity at the same contrast level, `NamedColors.Scheme.inverted`):
      // keeps default blue, visited, green, red, gray links and focus rings
      // high-contrast on inverted bubbles across all schemes without changing
      // ordinary-surface `.popover` appearances.
      selector("& .tooltip-content:not([data-appearance='popover'])") {
        #if SERVER
          InvertedSurfaceColorOverridesCSS()
        #endif
      }
      // Only an unhydrated trigger shows on :hover/:focus-within; once portaled
      // to <body> (`[data-portal='true']`), visibility is owned by `data-visible`
      // alone so scroll or Escape hides a bubble even while the pointer rests on it.
      selector(
        "&.tooltip-trigger:hover > .tooltip-content", "&.tooltip-trigger:focus-within > .tooltip-content",
        "&[data-visible='true'] .tooltip-content"
      ) {
        opacity(1)
        visibility(.visible)
        pointerEvents(.auto)
        willChange(.opacity)
      }
      selector("&[data-placement='bottom'] .tooltip-content", "&[data-placement='bottom-start'] .tooltip-content", "&[data-placement='bottom-end'] .tooltip-content") {
        top(perc(100))
        marginTop(spacing8)
      }
      selector("&[data-placement='top'] .tooltip-content", "&[data-placement='top-start'] .tooltip-content", "&[data-placement='top-end'] .tooltip-content") {
        bottom(perc(100))
        marginBottom(spacing8)
      }
      selector("&[data-placement='left'] .tooltip-content", "&[data-placement='left-start'] .tooltip-content", "&[data-placement='left-end'] .tooltip-content") {
        right(perc(100))
        marginRight(spacing8)
      }
      selector("&[data-placement='right'] .tooltip-content", "&[data-placement='right-start'] .tooltip-content", "&[data-placement='right-end'] .tooltip-content") {
        left(perc(100))
        marginLeft(spacing8)
      }
      selector("&[data-placement='bottom'] .tooltip-content", "&[data-placement='top'] .tooltip-content") {
        left(perc(50))
        transform(translate(perc(-50), perc(0)))
      }
      selector("&[data-placement='bottom-start'] .tooltip-content", "&[data-placement='top-start'] .tooltip-content") {
        insetInlineStart(0)
      }
      selector("&[data-placement='bottom-end'] .tooltip-content", "&[data-placement='top-end'] .tooltip-content") {
        insetInlineEnd(0)
      }
      selector("&[data-placement='left'] .tooltip-content", "&[data-placement='right'] .tooltip-content") {
        top(perc(50))
        transform(translate(perc(0), perc(-50)))
      }
      selector("&[data-placement='left-start'] .tooltip-content", "&[data-placement='right-start'] .tooltip-content") {
        top(0)
      }
      selector("&[data-placement='left-end'] .tooltip-content", "&[data-placement='right-end'] .tooltip-content") {
        bottom(0)
      }
      // Until the hydration places it (and wherever it never runs: a page
      // left in a background tab), the bubble shows in its trigger. A start
      // or end bubble begins the arrow's inset before the trigger's center,
      // so its arrow, that far in, points at the trigger as the hydration's
      // would; flush with the trigger's edge, the arrow sat at the bubble's
      // middle, a wrapped UUID's 128px past the trigger. The portal host,
      // a point, keeps the plain edges the hydration measures from.
      selector("&.tooltip-trigger:not([data-appearance='popover'])[data-placement='bottom-start'] > .tooltip-content", "&.tooltip-trigger:not([data-appearance='popover'])[data-placement='top-start'] > .tooltip-content") {
        CSS.Property("inset-inline-start", Self.inTrigger)
      }
      selector("&.tooltip-trigger:not([data-appearance='popover'])[data-placement='bottom-end'] > .tooltip-content", "&.tooltip-trigger:not([data-appearance='popover'])[data-placement='top-end'] > .tooltip-content") {
        CSS.Property("inset-inline-end", Self.inTrigger)
      }
      selector("&.tooltip-trigger:not([data-appearance='popover'])[data-placement='left-start'] > .tooltip-content", "&.tooltip-trigger:not([data-appearance='popover'])[data-placement='right-start'] > .tooltip-content") {
        CSS.Property("top", Self.inTrigger)
      }
      selector("&.tooltip-trigger:not([data-appearance='popover'])[data-placement='left-end'] > .tooltip-content", "&.tooltip-trigger:not([data-appearance='popover'])[data-placement='right-end'] > .tooltip-content") {
        CSS.Property("bottom", Self.inTrigger)
      }
      // Unhydrated CSS-only triggers keep a thin gap bridge so :hover can
      // reach the bubble before WASM hydrates. Hydrated portaled tooltips
      // (`[data-portal='true']`) use safe-triangle pointer aim instead—never
      // an invisible full-width strip underneath that would block hovering
      // neighboring bars or controls.
      selector("&.tooltip-trigger:not([data-portal='true']) > .tooltip-content::before") {
        content("\"\"")
        position(.absolute)
      }
      selector("&.tooltip-trigger:not([data-portal='true'])[data-placement^='bottom'] > .tooltip-content::before") {
        bottom(perc(100))
        left(0)
        right(0)
        height(spacing8)
      }
      selector("&.tooltip-trigger:not([data-portal='true'])[data-placement^='top'] > .tooltip-content::before") {
        top(perc(100))
        left(0)
        right(0)
        height(spacing8)
      }
      selector("&.tooltip-trigger:not([data-portal='true'])[data-placement^='left'] > .tooltip-content::before") {
        left(perc(100))
        top(0)
        bottom(0)
        width(spacing8)
      }
      selector("&.tooltip-trigger:not([data-portal='true'])[data-placement^='right'] > .tooltip-content::before") {
        right(perc(100))
        top(0)
        bottom(0)
        width(spacing8)
      }
      selector("& .tooltip-content::after") {
        content("\"\"")
        position(.absolute)
        width(0)
        height(0)
      }
      selector("&[data-placement='bottom'] .tooltip-content::after", "&[data-placement='bottom-start'] .tooltip-content::after", "&[data-placement='bottom-end'] .tooltip-content::after") {
        bottom(perc(100))
        borderLeft(px(6), .solid, backgroundColorTransparent)
        borderRight(px(6), .solid, backgroundColorTransparent)
        borderBottom(px(6), .solid, backgroundColorInverted)
        CSS.Property("clip-path", "polygon(50% 0, 100% 100%, 0 100%)")
      }
      selector("&[data-placement='top'] .tooltip-content::after", "&[data-placement='top-start'] .tooltip-content::after", "&[data-placement='top-end'] .tooltip-content::after") {
        top(perc(100))
        borderLeft(px(6), .solid, backgroundColorTransparent)
        borderRight(px(6), .solid, backgroundColorTransparent)
        borderTop(px(6), .solid, backgroundColorInverted)
        CSS.Property("clip-path", "polygon(0 0, 100% 0, 50% 100%)")
      }
      selector("&[data-placement='left'] .tooltip-content::after", "&[data-placement='left-start'] .tooltip-content::after", "&[data-placement='left-end'] .tooltip-content::after") {
        left(perc(100))
        borderTop(px(6), .solid, backgroundColorTransparent)
        borderBottom(px(6), .solid, backgroundColorTransparent)
        borderLeft(px(6), .solid, backgroundColorInverted)
        CSS.Property("clip-path", "polygon(0 0, 100% 50%, 0 100%)")
      }
      selector("&[data-placement='right'] .tooltip-content::after", "&[data-placement='right-start'] .tooltip-content::after", "&[data-placement='right-end'] .tooltip-content::after") {
        right(perc(100))
        borderTop(px(6), .solid, backgroundColorTransparent)
        borderBottom(px(6), .solid, backgroundColorTransparent)
        borderRight(px(6), .solid, backgroundColorInverted)
        CSS.Property("clip-path", "polygon(0 50%, 100% 0, 100% 100%)")
      }
      // The arrow sits where the hydration puts it—over the trigger's
      // center, clear of the corner radius—and until then where the bubble
      // in its trigger has that center: the middle of a centered bubble,
      // the arrow's inset from a start or end one's edge.
      selector("&[data-placement='bottom'] .tooltip-content::after", "&[data-placement='top'] .tooltip-content::after") {
        CSS.Property("left", "var(--tooltip-arrow-x, 50%)")
      }
      selector("&[data-placement='bottom-start'] .tooltip-content::after", "&[data-placement='top-start'] .tooltip-content::after") {
        CSS.Property("left", "var(--tooltip-arrow-x, \(Self.arrowInset))")
      }
      selector("&[data-placement='bottom-end'] .tooltip-content::after", "&[data-placement='top-end'] .tooltip-content::after") {
        CSS.Property("left", "var(--tooltip-arrow-x, calc(100% - \(Self.arrowInset)))")
      }
      selector("&[data-placement='bottom-start']:dir(rtl) .tooltip-content::after", "&[data-placement='top-start']:dir(rtl) .tooltip-content::after") {
        CSS.Property("left", "var(--tooltip-arrow-x, calc(100% - \(Self.arrowInset)))")
      }
      selector("&[data-placement='bottom-end']:dir(rtl) .tooltip-content::after", "&[data-placement='top-end']:dir(rtl) .tooltip-content::after") {
        CSS.Property("left", "var(--tooltip-arrow-x, \(Self.arrowInset))")
      }
      selector("&[data-placement^='bottom'] .tooltip-content::after", "&[data-placement^='top'] .tooltip-content::after") {
        transform(translateX(perc(-50)))
      }
      selector("&[data-placement='left'] .tooltip-content::after", "&[data-placement='right'] .tooltip-content::after") {
        CSS.Property("top", "var(--tooltip-arrow-y, 50%)")
      }
      selector("&[data-placement='left-start'] .tooltip-content::after", "&[data-placement='right-start'] .tooltip-content::after") {
        CSS.Property("top", "var(--tooltip-arrow-y, \(Self.arrowInset))")
      }
      selector("&[data-placement='left-end'] .tooltip-content::after", "&[data-placement='right-end'] .tooltip-content::after") {
        CSS.Property("top", "var(--tooltip-arrow-y, calc(100% - \(Self.arrowInset)))")
      }
      selector("&[data-placement^='left'] .tooltip-content::after", "&[data-placement^='right'] .tooltip-content::after") {
        transform(translateY(perc(-50)))
      }
      // The popover appearance: the page's surface and text, a subtle
      // border, padding equal on every side, no arrow; its trigger opens
      // it, so it takes the pointer.
      selector("&[data-appearance='popover']") {
        cursor(.pointer)
      }
      selector("& .tooltip-content[data-appearance='popover']") {
        backgroundColor(backgroundColorBase)
        color(colorBase)
        border(borderWidthBase, .solid, borderColorSubtle)
      }
      selector("& .tooltip-content[data-appearance='popover'] > .tooltip-body") {
        padding(spacing12)
        CSS.Property("max-height", "calc(var(--tooltip-max-height, calc(100dvh - 16px)) - 2 * \(borderWidthBase.value))")
      }
      selector("& .tooltip-content[data-appearance='popover']::after") {
        display(.none)
      }
      selector("& .tooltip-content[data-appearance='popover'] time") {
        color(colorBase).important()
      }
    }
  }

  /// Nearest the arrow may sit to the bubble's edge: the corner radius plus
  /// half the arrow, so the corner never cuts into it (`Geometry.arrowInset`).
  private static let arrowInset = "calc(\(borderRadiusBase.value) + \(px(6).value))"

  /// A start or end bubble's edge in its trigger: the arrow's inset before
  /// the trigger's center.
  private static let inTrigger = "calc(50% - \(arrowInset))"

  /// Where a bubble goes along the edge of the trigger it grows from: the
  /// horizontal axis above or below it, the vertical one beside it. Pure
  /// arithmetic, shared by the hydration and its tests.
  public enum Geometry {
    /// Nearest the arrow may sit to the bubble's edge: the corner radius
    /// (16px) plus half the arrow (6px).
    public static let arrowInset = 22.0

    /// A box in viewport pixels: a trigger's or a bubble's.
    public struct Box: Sendable {
      public let left: Double
      public let top: Double
      public let right: Double
      public let bottom: Double

      public init(left: Double, top: Double, right: Double, bottom: Double) {
        self.left = left
        self.top = top
        self.right = right
        self.bottom = bottom
      }

      func contains(_ x: Double, _ y: Double) -> Bool { x >= left && x <= right && y >= top && y <= bottom }
    }

    /// Whether the pointer at (`x`, `y`), having left `trigger` at `from`,
    /// is still on its way to `bubble` (the safe triangle, or menu aim):
    /// over the trigger, over the bubble or the strip that bridges their
    /// `gap`, or inside the triangle from where it left to the bubble's two
    /// corners facing the trigger.
    public static func aims(
      x: Double, y: Double, from: (x: Double, y: Double), trigger: Box, bubble: Box, gap: Double
    ) -> Bool {
      if trigger.contains(x, y) { return true }
      let reach: Box
      let corners: ((Double, Double), (Double, Double))
      if bubble.bottom <= trigger.top {
        reach = Box(left: bubble.left, top: bubble.top, right: bubble.right, bottom: bubble.bottom + gap)
        corners = ((bubble.left, bubble.bottom), (bubble.right, bubble.bottom))
      } else if bubble.top >= trigger.bottom {
        reach = Box(left: bubble.left, top: bubble.top - gap, right: bubble.right, bottom: bubble.bottom)
        corners = ((bubble.left, bubble.top), (bubble.right, bubble.top))
      } else if bubble.right <= trigger.left {
        reach = Box(left: bubble.left, top: bubble.top, right: bubble.right + gap, bottom: bubble.bottom)
        corners = ((bubble.right, bubble.top), (bubble.right, bubble.bottom))
      } else {
        reach = Box(left: bubble.left - gap, top: bubble.top, right: bubble.right, bottom: bubble.bottom)
        corners = ((bubble.left, bubble.top), (bubble.left, bubble.bottom))
      }
      if reach.contains(x, y) { return true }
      // Inside (or on an edge of) the triangle: on no side of one of its
      // edges than of another.
      func side(_ p: (Double, Double), _ q: (Double, Double)) -> Double {
        (q.0 - p.0) * (y - p.1) - (q.1 - p.1) * (x - p.0)
      }
      let apex = (from.x, from.y)
      let sides = [side(apex, corners.0), side(corners.0, corners.1), side(corners.1, apex)]
      return !(sides.contains { $0 < 0 } && sides.contains { $0 > 0 })
    }

    /// Slack for the arrow test: the start is computed from the trigger's
    /// center and the arrow back from the start, and the round trip may
    /// miss the inset by a rounding error.
    static let tolerance = 0.01

    /// Where a bubble `size` long starts along the axis: its alignment's
    /// edge (a start bubble at the trigger's start), moved as little as
    /// keeps the arrow over the trigger's center clear of the corner
    /// radius, then shifted inside `lower`…`upper`.
    public static func start(
      _ alignment: Placement.Alignment, size: Double, triggerStart: Double, triggerEnd: Double, inset: Double,
      lower: Double, upper: Double
    ) -> Double {
      let center = (triggerStart + triggerEnd) / 2
      var start: Double
      switch alignment {
      case .start: start = triggerStart
      case .end: start = triggerEnd - size
      case .center: start = center - size / 2
      }
      start = min(max(start, center - size + inset), center - inset)
      if start + size > upper { start = upper - size }
      if start < lower { start = lower }
      return start
    }

    /// Whether a bubble `size` long from `start` can point its arrow at the
    /// trigger's center, clear of its corners.
    public static func reaches(
      start: Double, size: Double, triggerStart: Double, triggerEnd: Double, inset: Double
    ) -> Bool {
      let arrow = (triggerStart + triggerEnd) / 2 - start
      return arrow >= inset - tolerance && arrow <= size - inset + tolerance
    }

    /// The arrow's offset from the bubble's start: over the trigger's
    /// center, or as near it as the corners allow.
    public static func arrow(
      start: Double, size: Double, triggerStart: Double, triggerEnd: Double, inset: Double
    ) -> Double {
      min(max((triggerStart + triggerEnd) / 2 - start, inset), size - inset)
    }

    /// The point on the axis the placement CSS grows a bubble from, given
    /// where it starts: its start edge, its end edge, or its middle.
    public static func anchor(_ alignment: Placement.Alignment, start: Double, size: Double) -> Double {
      switch alignment {
      case .start: start
      case .end: start + size
      case .center: start + size / 2
      }
    }

    /// The first of `placement` and its mirror, inside the first bound that
    /// lets its arrow reach the trigger (`bounds`: the gutter, then the
    /// viewport's edge), with its start; failing all, `placement` inside
    /// the first bound.
    public static func choose(
      _ placement: Placement, size: Double, triggerStart: Double, triggerEnd: Double, extent: Double,
      bounds: [Double], arrowInset: Double = Self.arrowInset
    ) -> (placement: Placement, start: Double) {
      let inset = min(arrowInset, size / 2)
      let first = bounds.first ?? 0
      for bound in bounds {
        for candidate in [placement, placement.mirrored] {
          let start = Self.start(
            candidate.alignment, size: size, triggerStart: triggerStart, triggerEnd: triggerEnd, inset: inset,
            lower: bound, upper: extent - bound)
          if reaches(start: start, size: size, triggerStart: triggerStart, triggerEnd: triggerEnd, inset: inset) {
            return (candidate, start)
          }
        }
      }
      return (
        placement,
        start(
          placement.alignment, size: size, triggerStart: triggerStart, triggerEnd: triggerEnd, inset: inset,
          lower: first, upper: extent - first)
      )
    }
  }
}

#if CLIENT
  import WebAPIs

  private class TooltipInstance: @unchecked Sendable {
    private var trigger: DOM.Element
    private var content: DOM.Element?
    private var host: DOM.Element?
    private let placement: TooltipView.Placement
    private let interactiveBubble: Bool
    private var isVisible: Bool = false
    /// Suppresses one synchronous `focusin` re-open when closing the bubble
    /// returns focus back to its trigger (Escape or forward Tab out).
    private var suppressNextFocusOpen: Bool = false
    /// Trigger viewport origin captured right after `place()`, so unrelated
    /// inner scroll containers (e.g. a streaming thinking block) never dismiss
    /// a tooltip whose trigger has not moved.
    private var shownAnchor: (left: Double, top: Double)?
    /// Where the pointer left the trigger, while it is on its way to the
    /// bubble (`Geometry.aims`), and the pointermove listener that follows
    /// it there.
    private var aimFrom: (x: Double, y: Double)?
    private var aimListener: Int32?
    /// Opened by a click or tap: leaving the trigger or its focus doesn't
    /// close it; the next click or tap does.
    private var pinned: Bool = false
    /// Opened by keyboard focus (`focusin`), so a stationary pointer
    /// sitting elsewhere on the page never hides it (`watchTrigger`).
    private var openedByFocus: Bool = false
    /// Whether an animation-frame check of `watchTrigger` is already queued.
    private var watchingTrigger: Bool = false
    /// Whether this tooltip's trigger has ever been connected to the document
    /// (prevents pruning freshly created `TooltipFactory` elements before insertion).
    private var everConnected: Bool = false
    /// The element that currently owns this tooltip's `aria-controls`/
    /// `aria-expanded` or `aria-describedby` attributes (recomputed whenever
    /// inner controls change disabled state).
    private var ariaOwner: DOM.Element?
    /// Last `touchstart` pointer position so touch scrolls aren't hijacked as taps.
    private var touchStart: (x: Double, y: Double)?

    /// Distance the bubble keeps from the viewport's top and bottom; at the
    /// sides it keeps the page's gutter (`pageGutter`).
    private static let edgeMargin = 8.0
    /// The bubble's distance from the trigger (`spacing8` in the placement
    /// CSS).
    private static let gap = 8.0

    fileprivate static let enabledTriggerControlSelector =
      ".tooltip-trigger-content button:not([disabled]):not([tabindex='-1']), .tooltip-trigger-content a[href]:not([tabindex='-1']), .tooltip-trigger-content input:not([disabled]):not([type='hidden']):not([tabindex='-1']), .tooltip-trigger-content select:not([disabled]):not([tabindex='-1']), .tooltip-trigger-content textarea:not([disabled]):not([tabindex='-1']), .tooltip-trigger-content [tabindex]:not([tabindex='-1']):not([disabled])"
    fileprivate static let anyTriggerControlSelector =
      ".tooltip-trigger-content button, .tooltip-trigger-content a[href], .tooltip-trigger-content input:not([type='hidden']), .tooltip-trigger-content select, .tooltip-trigger-content textarea, .tooltip-trigger-content [tabindex]"
    private static let interactiveContentSelector =
      "a[href], button, input, select, textarea, [tabindex]:not([tabindex='-1'])"

    fileprivate static func enabledDescendantControl(in trigger: DOM.Element) -> DOM.Element? {
      for candidate in trigger.querySelectorAll(enabledTriggerControlSelector) {
        if candidate.hasAttribute("disabled") { continue }
        if let ti = candidate.getAttribute("tabindex"), stringEquals(ti, "-1") { continue }
        if candidate.closest("[hidden], [inert]") != nil { continue }
        return candidate
      }
      return nil
    }

    fileprivate static func hasDescendantControl(in trigger: DOM.Element) -> Bool {
      trigger.querySelector(anyTriggerControlSelector) != nil
    }

    fileprivate static func nextBubbleID() -> String {
      Self.made += 1
      return stringJoin(["tooltip-", intToString(Self.made)], separator: "")
    }

    fileprivate static func ensureBubbleID(on content: DOM.Element) -> String {
      let existing = content.getAttribute("id") ?? ""
      if !stringIsEmpty(existing) { return existing }
      let fresh = nextBubbleID()
      content.setAttribute("id", fresh)
      return fresh
    }

    fileprivate static func isInteractiveBubbleElement(
      trigger: DOM.Element, content: DOM.Element?
    ) -> Bool {
      stringEquals(trigger.dataset["interactive"] ?? "", "true")
        || stringEquals(trigger.dataset["appearance"] ?? "", "popover")
        || content?.querySelector(interactiveContentSelector) != nil
    }

    init(tooltip: DOM.Element) {
      self.trigger = tooltip
      self.everConnected = tooltip.isConnected
      self.content = tooltip.querySelector(".tooltip-content")
      // `TooltipView` always stamps the attribute; the fallback is its own
      // default, so a hand-built trigger without one behaves like the view.
      // Matched with `stringEquals`, not `init(rawValue:)`: the synthesized
      // initializer compares with `==`, which is Unicode normalization the
      // embedded client cannot link.
      let raw = tooltip.dataset["placement"] ?? ""
      self.placement =
        TooltipView.Placement.allCases.first { stringEquals($0.rawValue, raw) } ?? .bottom
      let isInteractive = Self.isInteractiveBubbleElement(trigger: tooltip, content: self.content)
      self.interactiveBubble = isInteractive
      if let content = self.content {
        _ = Self.ensureBubbleID(on: content)
        if isInteractive {
          content.setAttribute(data("interactive"), "true")
          let existingRole = content.getAttribute("role") ?? ""
          if stringIsEmpty(existingRole) || stringEquals(existingRole, "tooltip") {
            content.setAttribute("role", "group")
          }
        } else if stringIsEmpty(content.getAttribute("role") ?? "") {
          content.setAttribute("role", "tooltip")
        }
      }
      syncTriggerState()
      portal()
      bindEvents()
    }

    private func triggerControl() -> DOM.Element {
      Self.enabledDescendantControl(in: trigger) ?? trigger
    }

    private func isOff() -> Bool {
      stringEquals(trigger.getAttribute("data-tooltip-off") ?? "false", "true")
    }

    /// Keeps `aria-describedby` linked on a disabled-control wrapper even while
    /// visually closed so assistive technology discovers the blocking reason on
    /// focus or browse-mode inspection, while keeping ordinary icon tooltips
    /// clean when hidden.
    private func persistsDescribedByWhileClosed() -> Bool {
      !interactiveBubble
        && !isOff()
        && Self.enabledDescendantControl(in: trigger) == nil
        && Self.hasDescendantControl(in: trigger)
    }

    func syncTriggerState() {
      let off = isOff()
      let enabledInner = Self.enabledDescendantControl(in: trigger)
      let owner: DOM.Element? = off ? nil : (enabledInner ?? trigger)

      if !off && enabledInner == nil {
        trigger.setAttribute("tabindex", "0")
      } else {
        trigger.removeAttribute("tabindex")
      }

      if off && isVisible {
        dismiss()
      }

      let bubbleID = content.map { Self.ensureBubbleID(on: $0) } ?? ""
      if let prev = ariaOwner, owner == nil || prev.id != owner!.id {
        Self.clearAria(bubbleID: bubbleID, interactive: interactiveBubble, from: prev)
      }
      for candidate in trigger.querySelectorAll(Self.anyTriggerControlSelector) {
        if let owner, candidate.id == owner.id { continue }
        Self.clearAria(bubbleID: bubbleID, interactive: interactiveBubble, from: candidate)
      }
      if owner == nil || owner!.id != trigger.id {
        Self.clearAria(bubbleID: bubbleID, interactive: interactiveBubble, from: trigger)
      }

      ariaOwner = owner
      guard let owner, let content else { return }
      if !interactiveBubble, let text = trigger.getAttribute("data-tooltip-text") {
        content.textContent = text
      }
      if interactiveBubble {
        owner.setAttribute("aria-controls", bubbleID)
        owner.setAttribute("aria-expanded", isVisible ? "true" : "false")
      } else if isVisible || persistsDescribedByWhileClosed() {
        Self.addDescribedBy(bubbleID, to: owner)
      } else {
        Self.removeDescribedBy(bubbleID, from: owner)
      }
    }

    private func focusableInContent() -> [DOM.Element] {
      guard let content else { return [] }
      return TabFocus.stops(in: content)
    }

    private func hasFocusInside() -> Bool {
      guard let active = document.activeElement else { return false }
      return trigger.contains(active) || (content?.contains(active) ?? false)
    }

    private func focusTriggerWithoutReopen() {
      suppressNextFocusOpen = true
      triggerControl().focus()
      suppressNextFocusOpen = false
    }

    /// Move the bubble into a fixed host in the nearest open modal `<dialog>`
    /// or active `.dialog-sheet-content` (so modal inertness and focus traps
    /// never disable interactive links inside it), else at the end of `<body>`.
    private func portal() {
      guard let content else { return }
      let host = document.createElement(.span)
      host.classList.add("tooltip-view")
      _ = host.dataset["portal"] = "true"
      _ = host.dataset["placement"] = placement.rawValue
      _ = host.dataset["visible"] = "false"
      host.setAttribute("inert", "")
      host.appendChild(content)
      let container = DialogSheet.activeModalContainer(for: trigger)
      container.appendChild(host)
      self.host = host
    }

    /// Ensures the portal host lives inside the trigger's active modal `<dialog>`
    /// or `.dialog-sheet-content` (if any), re-parenting when a trigger's modal
    /// opened after hydration and releasing any background `inert` state.
    fileprivate func ensurePortalContainer() {
      guard let host else { return }
      let target = DialogSheet.activeModalContainer(for: trigger)
      if host.parentElement?.id != target.id {
        DialogSheet.releaseInert(on: host)
        target.appendChild(host)
      } else if host.hasAttribute(data("dialog-sheet-inert")) {
        DialogSheet.releaseInert(on: host)
      }
      if !isVisible {
        host.setAttribute("inert", "")
      }
    }

    /// Anchor the host at the trigger, then keep the bubble inside the
    /// viewport as floating-UI libraries do. Flipped to the other side when
    /// its own has no room; shifted along the trigger's edge, inside the
    /// page's gutter (above or below) or the edge margin (beside), as far as
    /// its arrow can still point at the trigger's center; failing that,
    /// flipped to the other alignment (end for start); failing both, let
    /// into the gutter or margin. Beside the trigger with no room on either
    /// side, shifted back inside across it. Start and end are the trigger's
    /// line's: right to left, a start-aligned bubble above or below grows
    /// leftward from the trigger's right edge.
    /// Trigger bounding rect adjusted by optional `data-anchor-top-pct` so a
    /// full-column chart target can anchor its bubble directly atop the bar's
    /// actual top edge (including 0-height bars at the baseline).
    private func anchorRect() -> DOM.Rect? {
      guard let rect = trigger.getBoundingClientRect() else { return nil }
      let raw = trigger.dataset["anchor-top-pct"] ?? ""
      guard !stringIsEmpty(raw), let pct = parseDouble(raw), pct > 0 else { return rect }
      let clamped = min(max(pct, 0), 100)
      let inset = rect.height * clamped / 100.0
      return DOM.Rect(
        x: rect.x,
        y: rect.y + inset,
        width: rect.width,
        height: max(0, rect.height - inset),
        top: rect.top + inset,
        right: rect.right,
        bottom: rect.bottom,
        left: rect.left
      )
    }

    private func place() {
      guard let host, let content, let rect = anchorRect() else { return }
      // The box the bubble is placed from: the trigger's, wider on both
      // sides by its `--tooltip-anchor-inset` where it sets one (a trigger
      // whose text runs to its edges, the bubble's own text then in line
      // with it: the session context bar).
      let widen = Self.pixels(window.getComputedStyle(trigger).getPropertyValue("--tooltip-anchor-inset"))
      let t = Anchor(left: rect.left - widen, right: rect.right + widen, top: rect.top, bottom: rect.bottom)
      // The viewport less its scrollbar: `innerWidth` counts the bar, and a
      // bubble run under it was cut off.
      let root = document.documentElement
      let viewportWidth = root.clientWidth
      let viewportHeight = root.clientHeight
      host.setStyleProperty("--tooltip-viewport-width", Self.px(viewportWidth))
      let room = Self.pixels(window.getComputedStyle(host).getPropertyValue("max-width"))
      let gutter = max(0, (viewportWidth - room) / 2)
      let margin = Self.edgeMargin
      host.setStyleProperty("--tooltip-max-height", Self.px(max(80.0, viewportHeight - 2 * margin)))
      let rightToLeft = stringEquals(window.getComputedStyle(trigger).getPropertyValue("direction"), "rtl")
      if rightToLeft { host.setAttribute("dir", "rtl") } else { host.removeAttribute("dir") }
      var placement = self.placement
      if rightToLeft && (placement.side == .top || placement.side == .bottom) { placement = placement.mirrored }

      // Measured where the placement CSS first grows it: its size is the
      // same wherever the host goes (it is capped by the viewport, not by
      // the room left beside the trigger). Calibrate the fixed/top-layer
      // origin first so Safari pinch-zoom offsets cancel out identically.
      Self.position(host, x: 0, y: 0)
      let origin = host.getBoundingClientRect()
      let ox = origin?.left ?? 0
      let oy = origin?.top ?? 0
      func placeHost(x: Double, y: Double) {
        Self.position(host, x: x - ox, y: y - oy)
      }
      let (x, y) = Self.anchor(for: placement, trigger: t)
      let initialHorizontal = placement.side == .top || placement.side == .bottom
      _ = host.dataset["placement"] = (rightToLeft && initialHorizontal ? placement.mirrored : placement).rawValue
      placeHost(x: x, y: y)
      guard let c = content.getBoundingClientRect() else { return }

      // The side: the other one when its own has no room and the other has
      // (the bubble stands its 8px gap off the trigger).
      let gap = Self.gap
      let flips: Bool
      switch placement.side {
      case .bottom: flips = t.bottom + gap + c.height > viewportHeight - margin && t.top - gap - c.height >= margin
      case .top: flips = t.top - gap - c.height < margin && t.bottom + gap + c.height <= viewportHeight - margin
      case .right: flips = t.right + gap + c.width > viewportWidth - gutter && t.left - gap - c.width >= gutter
      case .left: flips = t.left - gap - c.width < gutter && t.right + gap + c.width <= viewportWidth - gutter
      }
      if flips { placement = placement.opposite }

      // Along the trigger's edge: the start whose arrow reaches the
      // trigger's center.
      let horizontal = placement.side == .top || placement.side == .bottom
      let size = horizontal ? c.width : c.height
      let triggerStart = horizontal ? t.left : t.top
      let triggerEnd = horizontal ? t.right : t.bottom
      let isPopover = stringEquals(trigger.dataset["appearance"] ?? "", "popover")
      let activeArrowInset = isPopover ? 0.0 : TooltipView.Geometry.arrowInset
      let (chosen, start) = TooltipView.Geometry.choose(
        placement, size: size, triggerStart: triggerStart, triggerEnd: triggerEnd,
        extent: horizontal ? viewportWidth : viewportHeight, bounds: horizontal ? [gutter, 0.0] : [margin, 0.0],
        arrowInset: activeArrowInset)
      let inset = min(activeArrowInset, size / 2)
      let arrow = TooltipView.Geometry.arrow(
        start: start, size: size, triggerStart: triggerStart, triggerEnd: triggerEnd, inset: inset)
      let along = TooltipView.Geometry.anchor(chosen.alignment, start: start, size: size)
      _ = host.dataset["placement"] = (rightToLeft && horizontal ? chosen.mirrored : chosen).rawValue

      if horizontal {
        var y = chosen.side == .top ? t.top : t.bottom
        placeHost(x: along, y: y)
        host.setStyleProperty("--tooltip-arrow-x", Self.px(arrow))
        // No room above or below: back inside the viewport, the edge
        // margin kept at both ends (never flush with its edge).
        guard let placed = content.getBoundingClientRect() else { return }
        if placed.bottom > viewportHeight - margin {
          y -= placed.bottom - (viewportHeight - margin)
        }
        if placed.top + (y - (chosen.side == .top ? t.top : t.bottom)) < margin {
          y += margin - (placed.top + (y - (chosen.side == .top ? t.top : t.bottom)))
        }
        placeHost(x: along, y: y)
        return
      }
      var across = chosen.side == .left ? t.left : t.right
      placeHost(x: across, y: along)
      host.setStyleProperty("--tooltip-arrow-y", Self.px(arrow))
      // No room on either side: back inside, over the trigger.
      guard let placed = content.getBoundingClientRect() else { return }
      if placed.left < gutter {
        across += gutter - placed.left
      } else if placed.right > viewportWidth - gutter {
        across += viewportWidth - gutter - placed.right
      }
      placeHost(x: across, y: along)
    }

    private static func pixels(_ value: String) -> Double { parseDouble(stringRemoveSuffix(value, "px")) ?? 0 }

    /// Fractional, not rounded: the bubble's edge and its arrow are each
    /// placed from it, and two roundings put the arrow a pixel off.
    private static func px(_ value: Double) -> String {
      stringJoin([doubleToString(value), "px"], separator: "")
    }

    /// The point on the trigger's box that the placement CSS grows the
    /// bubble away from.
    /// The box a bubble is placed from (`place`).
    private struct Anchor {
      let left: Double
      let right: Double
      let top: Double
      let bottom: Double
      var width: Double { right - left }
      var height: Double { bottom - top }
    }

    private static func anchor(
      for placement: TooltipView.Placement, trigger t: Anchor
    ) -> (Double, Double) {
      switch placement.side {
      case .left, .right:
        let x = placement.side == .left ? t.left : t.right
        let y: Double
        switch placement.alignment {
        case .start: y = t.top
        case .end: y = t.bottom
        case .center: y = t.top + t.height / 2
        }
        return (x, y)
      case .top, .bottom:
        let y = placement.side == .top ? t.top : t.bottom
        let x: Double
        switch placement.alignment {
        case .start: x = t.left
        case .end: x = t.right
        case .center: x = t.left + t.width / 2
        }
        return (x, y)
      }
    }

    private static func position(_ host: DOM.Element, x: Double, y: Double) {
      host.setStyleProperty("left", px(x))
      host.setStyleProperty("top", px(y))
    }

    private var triggerListeners: [(StaticString, Int32)] = []
    private var contentListeners: [(StaticString, Int32)] = []

    private func bindEvents() {
      guard let content else { return }

      // Hover for a mouse or a pen, never a touch (user, 2026-11-02): a
      // tap's emulated mouse events are hit-tested where the finger lifted,
      // so a tap on an option that closes its menu "hovered" the info icon
      // under it and left its bubble over the next field. A tap on the
      // trigger itself shows it pinned (`togglePinned`).
      triggerListeners.append(("pointerenter", trigger.addEventListener("pointerenter") { [self] (event: Event) in
        guard !stringEquals(event.pointerType, "touch") else { return }
        Self.pointer = (event.clientX, event.clientY)
        self.openedByFocus = false
        self.stopAiming()
        self.showTooltip()
      }))

      // Portaled to <body>, the bubble is no longer inside its trigger.
      // Leaving the trigger, the bubble stays while the pointer heads for
      // it—inside the triangle from where it left to the bubble's near
      // corners, or across the strip that bridges their gap—and hides as
      // soon as it strays; over the bubble it stays, and leaving the
      // bubble hides it (WCAG 2.1 SC 1.4.13, hoverable).
      triggerListeners.append(("pointerleave", trigger.addEventListener("pointerleave") { [self] (event: Event) in
        guard !stringEquals(event.pointerType, "touch") else { return }
        if !self.pinned { self.aim(from: (event.clientX, event.clientY)) }
      }))
      // Pointer events, as the trigger's: a move's mouse events follow all
      // its pointer events, so a bubble dismissed under the pointer
      // (Escape) sent its mouse leave after the trigger's pointer enter,
      // and hid the tooltip that enter had just shown again.
      contentListeners.append(("pointerenter", content.addEventListener("pointerenter") { [self] (event: Event) in
        guard !stringEquals(event.pointerType, "touch") else { return }
        Self.pointer = (event.clientX, event.clientY)
        self.stopAiming()
      }))
      contentListeners.append(("pointerleave", content.addEventListener("pointerleave") { [self] (event: Event) in
        guard !stringEquals(event.pointerType, "touch") else { return }
        if !self.pinned && !(self.interactiveBubble && self.hasFocusInside()) { self.hideTooltip() }
      }))
      contentListeners.append(("focusin", content.addEventListener(.focusin) { [self] (event: Event) in
        guard self.interactiveBubble else { return }
        self.openedByFocus = true
        if let focused = event.target ?? document.activeElement, let content = self.content {
          ScrollPort.reveal(focused, in: content)
        }
      }))
      contentListeners.append(("focusout", content.addEventListener(.focusout) { [self] (event: Event) in
        guard self.interactiveBubble, self.isVisible else { return }
        if let next = event.payload.relatedTarget {
          if self.content?.contains(next) == true || self.trigger.contains(next) { return }
          self.openedByFocus = false
          self.dismiss()
        } else if !self.pinned {
          self.openedByFocus = false
          self.hideTooltip()
        }
      }))
      contentListeners.append(("keydown", content.addEventListener(.keydown) { [self] (event: Event) in
        guard self.interactiveBubble, self.isVisible, !event.defaultPrevented else { return }
        guard stringEquals(event.key, "Tab"), !event.altKey, !event.ctrlKey, !event.metaKey else { return }
        let focusable = self.focusableInContent()
        guard let first = focusable.first, let last = focusable.last, let active = document.activeElement else { return }
        if event.shiftKey {
          if active.id == first.id {
            event.preventDefault()
            self.triggerControl().focus()
          }
        } else if active.id == last.id {
          event.preventDefault()
          self.openedByFocus = false
          self.dismiss()
          self.focusTriggerWithoutReopen()
        }
      }))

      // Focus for keyboard navigation: focusin and focusout bubble up from
      // the control inside the trigger, which is what takes the focus.
      triggerListeners.append(("focusin", trigger.addEventListener(.focusin) { [self] _ in
        if self.suppressNextFocusOpen {
          self.suppressNextFocusOpen = false
          return
        }
        self.openedByFocus = true
        self.showTooltip()
      }))

      triggerListeners.append(("focusout", trigger.addEventListener(.focusout) { [self] (event: Event) in
        if let next = event.payload.relatedTarget {
          if self.trigger.contains(next) { return }
          if self.interactiveBubble, self.content?.contains(next) == true { return }
        }
        self.openedByFocus = false
        if !self.pinned { self.hideTooltip() }
      }))

      // A click or tap opens it and pins it; the next one closes it (a
      // tap's focus may have shown it already: the click then only pins).
      // iOS sends no click
      // for a tap on something that isn't clickable, hence touchend too,
      // which then takes the tap whole. A trigger whose clicks are its own
      // controls' (`pins: false`) leaves them be. Read at each tap: a page
      // may change it while the tooltip stands (a stepper's button, its
      // own control until a hold disables it, `OutlinerStepper`).
      triggerListeners.append(("touchstart", trigger.addEventListener(.touchstart) { [self] (event: Event) in
        self.touchStart = (event.clientX, event.clientY)
      }))
      triggerListeners.append(("touchend", trigger.addEventListener(.touchend) { [self] (event: Event) in
        let start = self.touchStart
        self.touchStart = nil
        guard self.pins, !self.isOff() else { return }
        if let start {
          let dx = event.clientX - start.x
          let dy = event.clientY - start.y
          if dx * dx + dy * dy > 100 { return }
        }
        // Let enabled descendant controls receive native click activation on tap
        // instead of canceling touchend (which suppresses synthetic clicks).
        if Self.enabledDescendantControl(in: self.trigger) != nil {
          return
        }
        event.preventDefault()
        self.togglePinned()
      }))
      triggerListeners.append(("click", trigger.addEventListener(.click) { [self] (event: Event) in
        guard self.pins, !self.isOff() else { return }
        if Self.enabledDescendantControl(in: self.trigger) == nil {
          event.preventDefault()
          event.stopPropagation()
        }
        self.togglePinned()
      }))
      triggerListeners.append(("keydown", trigger.addEventListener(.keydown) { [self] (event: Event) in
        guard !event.defaultPrevented else { return }
        if self.interactiveBubble, self.isVisible, !event.altKey, !event.ctrlKey, !event.metaKey {
          let enterBubble =
            stringEquals(event.key, "ArrowDown")
            || (stringEquals(event.key, "Tab") && !event.shiftKey)
          if enterBubble, let first = self.focusableInContent().first {
            event.preventDefault()
            first.focus()
            return
          }
        }
        guard self.pins, !self.isOff(), stringEquals(event.key, "Enter") || stringEquals(event.key, " ") else { return }
        guard let target = event.target, target.id == self.trigger.id else { return }
        event.preventDefault()
        event.stopPropagation()
        self.togglePinned()
      }))

      // A pinned one closes on a click or tap anywhere else (iOS sends no
      // click to the document for a tap on something that isn't clickable,
      // hence the touchstart too); Escape dismisses it; a scroll or resize
      // too (its host is fixed to the viewport). Heard by one listener each
      // for every tooltip, reaching the shown ones alone (user, 2026-11-17:
      // a page's hundreds of tooltips each heard every key and click).
      Self.listen()
    }

    /// Tooltips shown now, each known by its own number.
    nonisolated(unsafe) private static var shown: [TooltipInstance] = []
    nonisolated(unsafe) private static var made = 0
    private lazy var number: Int = {
      Self.made += 1
      return Self.made
    }()
    nonisolated(unsafe) private static var listening = false

    private static func listen() {
      guard !listening else { return }
      listening = true
      _ = document.addEventListener(.click) { event in
        for tooltip in shown { tooltip.dismissUnlessInside(event) }
      }
      _ = document.addEventListener(.touchstart) { event in
        for tooltip in shown { tooltip.dismissUnlessInside(event) }
      }
      // Intercept Escape in capture phase so the innermost visible tooltip
      // consumes it before an enclosing `<dialog>` or overlay cancels.
      _ = document.addEventListener(
        .keydown,
        { (event: Event) in
          guard stringEquals(event.key, "Escape") else { return }
          guard Self.dismissInnermost(in: nil) else { return }
          event.preventDefault()
          event.stopPropagation()
        },
        capture: true,
        passive: false
      )
      // Capturing on `document` catches both window scroll and inner scroll
      // containers (`scroll` does not bubble). Only dismiss when the trigger
      // itself moved on screen (leaving bubbles open while unrelated inner
      // panes scroll or stream).
      _ = document.addEventListener(
        Event.scroll,
        { event in
          let target = event.target
          for tooltip in shown where tooltip.isVisible {
            if let target, let content = tooltip.content, target.id == content.id || content.contains(target) {
              continue
            }
            if let anchor = tooltip.shownAnchor, let rect = tooltip.trigger.getBoundingClientRect() {
              let dx = rect.left - anchor.left
              let dy = rect.top - anchor.top
              if dx <= 1.0 && dx >= -1.0 && dy <= 1.0 && dy >= -1.0 { continue }
            }
            tooltip.dismiss()
          }
        },
        capture: true,
        passive: true
      )
      _ = window.addEventListener(.resize) { _ in
        for tooltip in shown where tooltip.isVisible { tooltip.dismiss() }
      }
    }

    /// Whether a click or tap on its trigger pins it open (`data-pins`).
    private var pins: Bool { !stringEquals(trigger.dataset["pins"] ?? "true", "false") }

    /// Whether its trigger is `root` or inside it.
    func isInside(_ root: DOM.Element) -> Bool {
      root.contains(trigger)
    }

    func enterFromPointer(clientX: Double, clientY: Double) {
      Self.pointer = (clientX, clientY)
      openedByFocus = false
      stopAiming()
      showTooltip()
    }

    func recordTouchStart(clientX: Double, clientY: Double) {
      touchStart = (clientX, clientY)
    }

    /// Closes this instance if `element` is its trigger.
    func dismissIfTrigger(_ element: DOM.Element) {
      if element.id == trigger.id { dismiss() }
    }

    /// Re-syncs trigger focusability and ARIA ownership if `element` is its trigger.
    @discardableResult
    func syncIfTrigger(_ element: DOM.Element) -> Bool {
      guard element.id == trigger.id else { return false }
      syncTriggerState()
      return true
    }
    /// Its bubble, where `element` is its trigger: the same node by the
    /// bridge's id (two queries of a node are never `===`).
    func bubble(of element: DOM.Element) -> DOM.Element? {
      element.id == trigger.id ? content : nil
    }

    /// Whether its trigger is still attached to the document (tracks `everConnected`
    /// so freshly constructed `TooltipFactory` nodes aren't pruned before insertion).
    var isConnected: Bool {
      if trigger.isConnected {
        everConnected = true
        return true
      }
      return !everConnected
    }

    fileprivate static func addDescribedBy(_ bubbleID: String, to control: DOM.Element) {
      guard !stringIsEmpty(bubbleID) else { return }
      let existing = control.getAttribute("aria-describedby") ?? ""
      var tokens: [String] = []
      var present = false
      for token in stringSplit(existing, separator: " ") where !stringIsEmpty(token) {
        tokens.append(token)
        if stringEquals(token, bubbleID) { present = true }
      }
      if !present {
        tokens.append(bubbleID)
        control.setAttribute("aria-describedby", stringJoin(tokens, separator: " "))
      }
    }

    fileprivate static func removeDescribedBy(_ bubbleID: String, from control: DOM.Element) {
      guard !stringIsEmpty(bubbleID), let existing = control.getAttribute("aria-describedby") else { return }
      var kept: [String] = []
      for token in stringSplit(existing, separator: " ") where !stringIsEmpty(token) && !stringEquals(token, bubbleID) {
        kept.append(token)
      }
      if kept.isEmpty {
        control.removeAttribute("aria-describedby")
      } else {
        control.setAttribute("aria-describedby", stringJoin(kept, separator: " "))
      }
    }

    fileprivate static func clearAria(bubbleID: String, interactive: Bool, from control: DOM.Element) {
      guard !stringIsEmpty(bubbleID) else { return }
      if interactive {
        if let controls = control.getAttribute("aria-controls"), stringEquals(controls, bubbleID) {
          control.removeAttribute("aria-controls")
          control.removeAttribute("aria-expanded")
        }
      } else {
        removeDescribedBy(bubbleID, from: control)
      }
    }

    /// Its bubble out of the page, for a trigger about to leave it.
    func release() {
      stopAiming()
      pinned = false
      isVisible = false
      for (event, id) in triggerListeners {
        trigger.removeEventListener(event, id)
      }
      triggerListeners = []
      if let content {
        for (event, id) in contentListeners {
          content.removeEventListener(event, id)
        }
      }
      contentListeners = []
      let bubbleID = content?.getAttribute("id") ?? ""
      if let owner = ariaOwner {
        Self.clearAria(bubbleID: bubbleID, interactive: interactiveBubble, from: owner)
      }
      Self.clearAria(bubbleID: bubbleID, interactive: interactiveBubble, from: triggerControl())
      ariaOwner = nil
      Self.shown.removeAll { $0.number == number }
      if let host, host.hasAttribute("popover") {
        host.hidePopover()
        host.removeAttribute("popover")
      }
      if let host {
        host.remove()
        host.forgetIfDetached()
      }
      content?.forgetIfDetached()
      host = nil
    }

    private func togglePinned() {
      if isOff() {
        dismiss()
        return
      }
      if pinned {
        dismiss()
      } else {
        pinned = true
        showTooltip()
      }
    }

    /// Closes it, pinned or not.
    private func dismiss() {
      pinned = false
      hideTooltip()
    }

    /// While shown, its bubble goes with its trigger (user, 2026-11-02): a
    /// trigger hidden or taken out of the page (a field a choice put away)
    /// leaves no bubble standing over the page, where it would catch the
    /// next tap.
    private func scheduleWatchTrigger() {
      guard isVisible, !watchingTrigger else { return }
      watchingTrigger = true
      Self.followPointer()
      _ = window.requestAnimationFrame { [self] in
        self.watchingTrigger = false
        self.watchTrigger()
      }
    }

    private func watchTrigger() {
      guard isVisible else { return }
      let box = trigger.getBoundingClientRect()
      if !trigger.isConnected {
        release()
        TooltipHydration.releaseDisconnected()
        return
      }
      if box.map({ $0.width == 0 && $0.height == 0 }) ?? true {
        dismiss()
        return
      }
      if stringEquals(trigger.getAttribute("data-tooltip-off") ?? "", "true") {
        dismiss()
        return
      }
      // Its trigger moved out from under a still pointer (user, 2026-11-17:
      // a stream pushed it down, and no leave is heard till the pointer
      // moves): hidden, unless pinned, focused by keyboard, headed for, or
      // the pointer is directly over the bubble's own rendered box.
      if !pinned, !openedByFocus, aimFrom == nil, let box, let pointer = Self.pointer,
        !Self.holds(box, pointer),
        !(content?.getBoundingClientRect().map { Self.holds($0, pointer) } ?? false)
      {
        hideTooltip()
        return
      }
      scheduleWatchTrigger()
    }

    /// Where the pointer last was on the page, kept by one listener for
    /// every tooltip.
    nonisolated(unsafe) private static var pointer: (x: Double, y: Double)?
    nonisolated(unsafe) private static var followingPointer = false

    private static func followPointer() {
      guard !followingPointer else { return }
      followingPointer = true
      _ = document.addEventListener(.pointermove) { (event: Event) in
        pointer = (event.clientX, event.clientY)
      }
    }

    private static func holds(_ box: DOM.Rect, _ point: (x: Double, y: Double)) -> Bool {
      point.x >= box.left - 1 && point.x <= box.left + box.width + 1
        && point.y >= box.top - 1 && point.y <= box.top + box.height + 1
    }

    /// Follows the pointer from where it left the trigger, keeping the
    /// bubble while it heads there (`Geometry.aims`). The leave itself
    /// must head there from the trigger's center: a pointer that left
    /// away from the bubble, and moves no further, hides it at once.
    private func aim(from point: (x: Double, y: Double)) {
      stopAiming()
      guard isVisible, let t = anchorRect() ?? trigger.getBoundingClientRect() else { return }
      guard heads(x: point.x, y: point.y, from: (t.left + t.width / 2, t.top + t.height / 2)) else {
        hideTooltip()
        return
      }
      aimFrom = point
      aimListener = document.addEventListener(.pointermove) { [self] (event: Event) in
        guard let from = self.aimFrom, let t = self.anchorRect() ?? self.trigger.getBoundingClientRect() else { return }
        // From the leave point, or from the trigger's center: a leave
        // reports whole pixels and the next move fractional ones, so the
        // first move can sit a fraction off the leave point's apex.
        let center = (t.left + t.width / 2, t.top + t.height / 2)
        if !self.heads(x: event.clientX, y: event.clientY, from: from)
          && !self.heads(x: event.clientX, y: event.clientY, from: center)
        {
          self.hideTooltip()
        }
      }
    }

    /// Whether the pointer at (`x`, `y`) heads for the bubble from `from`.
    private func heads(x: Double, y: Double, from: (x: Double, y: Double)) -> Bool {
      guard let t = anchorRect(), let b = content?.getBoundingClientRect() else { return false }
      return TooltipView.Geometry.aims(
        x: x, y: y, from: from,
        trigger: .init(left: t.left, top: t.top, right: t.right, bottom: t.bottom),
        bubble: .init(left: b.left, top: b.top, right: b.right, bottom: b.bottom), gap: Self.gap)
    }

    private func stopAiming() {
      if let listener = aimListener { document.removeEventListener(.pointermove, listener) }
      aimListener = nil
      aimFrom = nil
    }

    /// Dismisses every currently visible tooltip (e.g. when a separate
    /// popover such as `.reactions-when-popover` or actions menu opens).
    fileprivate static func dismissAll() {
      let open = shown
      for tooltip in open {
        tooltip.dismiss()
      }
    }

    /// Dismisses every currently visible tooltip whose trigger resides inside
    /// `root` without moving focus.
    fileprivate static func dismissAll(in root: DOM.Element) {
      let open = shown
      for tooltip in open where tooltip.isInside(root) {
        tooltip.dismiss()
      }
    }

    fileprivate static func hasVisibleTooltip(in container: DOM.Element) -> Bool {
      for tooltip in shown.reversed() where tooltip.isVisible && tooltip.trigger.isConnected {
        if container.contains(tooltip.trigger) {
          return true
        }
      }
      return false
    }

    @discardableResult
    fileprivate static func dismissInnermost(in container: DOM.Element?) -> Bool {
      for tooltip in shown.reversed() where tooltip.isVisible && tooltip.trigger.isConnected {
        if let container, !container.contains(tooltip.trigger) { continue }
        let hadFocusInBubble: Bool
        if let content = tooltip.content, let active = document.activeElement {
          hadFocusInBubble = content.contains(active)
        } else {
          hadFocusInBubble = false
        }
        tooltip.dismiss()
        if hadFocusInBubble {
          tooltip.focusTriggerWithoutReopen()
        }
        return true
      }
      return false
    }

    /// Closes a pinned one when `event` happened outside its trigger.
    private func dismissUnlessInside(_ event: Event) {
      guard pinned, let target = event.target else { return }
      if !trigger.contains(target) && !(content?.contains(target) ?? false) { dismiss() }
    }

    private func showTooltip() {
      guard let content else { return }
      // A page turns a tooltip off while it has nothing to say.
      if stringEquals(trigger.getAttribute("data-tooltip-off") ?? "", "true") { return }
      // Dismiss any other open tooltip before showing this one so fast pointer
      // sweeps across adjacent triggers (e.g. bar charts) never stack bubbles
      // via overlapping safe triangles. Keep an ancestor popover whose bubble
      // contains this trigger.
      let others = Self.shown
      for other in others where other.number != number {
        if let otherContent = other.content, otherContent.contains(trigger) { continue }
        other.dismiss()
      }
      // A page that changes what a tooltip says after hydration (the bubble
      // is portaled to <body>, out of its reach) sets the trigger's
      // `data-tooltip-text`; the bubble says it as it shows.
      if let text = trigger.getAttribute("data-tooltip-text") { content.textContent = text }

      // Before it is placed: what sizes its trigger to its bubble (the
      // context bar's meter) does it now, so it is placed from the trigger
      // as it will stand (user, 2026-11-15: resized after, the bubble stood
      // off its trigger).
      trigger.dispatchEvent(CustomEvent(type: "tooltip-will-show", detail: "", bubbles: true))
      ensurePortalContainer()
      host?.removeAttribute("inert")
      if let host, !isVisible || !host.hasAttribute("popover") {
        host.setAttribute("popover", "manual")
        host.hidePopover()
        if !host.showPopover() {
          host.removeAttribute("popover")
        }
      }
      place()
      if let rect = trigger.getBoundingClientRect() {
        shownAnchor = (rect.left, rect.top)
      }
      host?.setAttribute(data("visible"), true)
      trigger.setAttribute(data("visible"), true)
      isVisible = true
      syncTriggerState()
      if !Self.shown.contains(where: { $0.number == number }) { Self.shown.append(self) }
      scheduleWatchTrigger()

      // Dispatch show event
      let event = CustomEvent(type: "tooltip-show", detail: "")
      trigger.dispatchEvent(event)
    }

    private func hideTooltip() {
      guard content != nil else { return }
      stopAiming()
      host?.setAttribute(data("visible"), false)
      trigger.setAttribute(data("visible"), false)
      isVisible = false
      syncTriggerState()
      if let host, host.hasAttribute("popover") {
        host.hidePopover()
        host.removeAttribute("popover")
      }
      host?.setAttribute("inert", "")
      shownAnchor = nil
      Self.shown.removeAll { $0.number == number }

      // Dispatch hide event
      let event = CustomEvent(type: "tooltip-hide", detail: "")
      trigger.dispatchEvent(event)
    }
  }

  public class TooltipHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: TooltipHydration?
    private var instances: [TooltipInstance] = []

    public init() {
      bind(in: document.body)
    }

    /// The page's tooltips, bound once. A hydration that ran before this
    /// one and bound a fragment's (`hydrate(in:)`) has already made the
    /// page's instance, which holds every tooltip bound so far: it is kept,
    /// never replaced by an empty one, or `bubble(of:)` and `release(in:)`
    /// would find none of them.
    public static func hydrateIfPresent() {
      if let instance {
        instance.bind(in: document.body)
      } else if document.querySelector(".tooltip-view") != nil {
        instance = TooltipHydration()
      }
    }

    /// The tooltips under `root`—a fragment fetched into the page after its
    /// own pass. One already bound is left alone.
    public static func hydrate(in root: DOM.Element) {
      guard let instance else {
        let created = TooltipHydration()
        instance = created
        if root.id != document.body.id {
          created.bind(in: root)
        }
        return
      }
      instance.bind(in: root)
    }

    /// The tooltips of `clone`, a deep copy of `source` made in the page (a
    /// list's row from its template, a row from the one before it). A
    /// trigger bound in `source` comes across marked bound with nothing
    /// bound to it, its bubble left at the end of <body> with the
    /// source's: each takes a copy of that bubble and is bound as its own.
    public static func hydrate(clone: DOM.Element, of source: DOM.Element) {
      let from = source.querySelectorAll("[data-tooltip=\"true\"]")
      for (index, trigger) in clone.querySelectorAll("[data-tooltip=\"true\"]").enumerated() {
        guard trigger.hasAttribute("data-tooltip-hydrated") else { continue }
        trigger.removeAttribute("data-tooltip-hydrated")
        trigger.setAttribute(data("visible"), "false")
        guard index < from.count, trigger.querySelector(":scope > .tooltip-content") == nil,
          let content = Self.bubble(of: from[index])
        else { continue }
        let clonedContent = content.cloneNode(deep: true)
        if let oldID = content.getAttribute("id"), !stringIsEmpty(oldID) {
          let isInteractive = TooltipInstance.isInteractiveBubbleElement(trigger: trigger, content: content)
          TooltipInstance.clearAria(bubbleID: oldID, interactive: isInteractive, from: trigger)
          for candidate in trigger.querySelectorAll(TooltipInstance.anyTriggerControlSelector) {
            TooltipInstance.clearAria(bubbleID: oldID, interactive: isInteractive, from: candidate)
          }
        }
        clonedContent.removeAttribute("id")
        trigger.appendChild(clonedContent)
      }
      hydrate(in: clone)
    }

    private static nonisolated(unsafe) var delegated = false

    private func ensureDelegatedListeners() {
      guard !Self.delegated else { return }
      Self.delegated = true
      // Lazily portal and bind ordinary tooltips on first hover, focus, or tap
      // so pages with 800+ citation tooltips do zero upfront DOM portaling or
      // per-tooltip FFI listener allocation.
      _ = document.addEventListener(
        "pointerover",
        { (event: Event) in
          guard !stringEquals(event.pointerType, "touch"),
            let trigger = event.target?.closest("[data-tooltip=\"true\"]"),
            !trigger.hasAttribute("data-tooltip-hydrated")
          else { return }
          if let inst = TooltipHydration.instance?.bindOne(trigger) {
            inst.enterFromPointer(clientX: event.clientX, clientY: event.clientY)
          }
        },
        capture: true,
        passive: true
      )
      let activateOnCapture: @Sendable (Event) -> Void = { event in
        guard let trigger = event.target?.closest("[data-tooltip=\"true\"]"),
          !trigger.hasAttribute("data-tooltip-hydrated")
        else { return }
        _ = TooltipHydration.instance?.bindOne(trigger)
      }
      _ = document.addEventListener(.focusin, activateOnCapture, capture: true, passive: true)
      _ = document.addEventListener(
        .touchstart,
        { (event: Event) in
          guard let trigger = event.target?.closest("[data-tooltip=\"true\"]"),
            !trigger.hasAttribute("data-tooltip-hydrated")
          else { return }
          if let inst = TooltipHydration.instance?.bindOne(trigger) {
            inst.recordTouchStart(clientX: event.clientX, clientY: event.clientY)
          }
        },
        capture: true,
        passive: true
      )
      _ = document.addEventListener(.touchend, activateOnCapture, capture: true, passive: nil)
      _ = document.addEventListener(.click, activateOnCapture, capture: true, passive: nil)
    }

    @discardableResult
    fileprivate func bindOne(_ tooltip: DOM.Element) -> TooltipInstance? {
      if tooltip.hasAttribute("data-tooltip-hydrated") { return nil }
      tooltip.setAttribute(data("tooltip-hydrated"), "true")
      let inst = TooltipInstance(tooltip: tooltip)
      instances.append(inst)
      return inst
    }

    private func bind(in root: DOM.Element) {
      Self.releaseDisconnected()
      ensureDelegatedListeners()
      // Popovers (e.g. `SessionContextBarView`) are measured while hidden in
      // `<body>` to size their triggers at startup, so portal only popovers up
      // front; all other tooltips portal lazily on first pointer/focus/tap.
      for tooltip in root.querySelectorAll("[data-tooltip=\"true\"][data-appearance=\"popover\"]") {
        _ = bindOne(tooltip)
      }
    }

    /// Dismisses the open tooltip for `trigger`, if hydrated and currently visible
    /// (e.g. when a control dynamically sets `data-tooltip-off="true"`).
    public static func dismiss(_ trigger: DOM.Element) {
      guard let instance else { return }
      for tooltip in instance.instances {
        tooltip.dismissIfTrigger(trigger)
      }
    }

    /// Recomputes the resolved enabled focusable control inside `trigger`:
    /// if the inner button/control is disabled and `data-tooltip-off != "true"`,
    /// assigns `tabindex="0"` to `trigger`, transfers `aria-controls`/
    /// `aria-expanded` (for interactive bubbles) or `aria-describedby` (for
    /// non-interactive bubbles) to `trigger`, and ensures `Shift+Tab`/`Escape`
    /// focus return lands on `trigger`. When the inner button becomes enabled
    /// or `data-tooltip-off == "true"`, removes `tabindex` from `trigger` and
    /// restores ARIA ownership cleanly.
    public static func syncTrigger(_ trigger: DOM.Element) {
      if let instance {
        for tooltip in instance.instances {
          if tooltip.syncIfTrigger(trigger) { return }
        }
      }
      // Unhydrated (lazy) trigger: synchronize `tabindex` and ARIA directly on
      // the in-place `.tooltip-content` so keyboard Tab and AT read the live
      // state even before first hover/focus hydration.
      let off = stringEquals(trigger.getAttribute("data-tooltip-off") ?? "false", "true")
      let enabledInner = TooltipInstance.enabledDescendantControl(in: trigger)
      let owner: DOM.Element? = off ? nil : (enabledInner ?? trigger)

      if !off && enabledInner == nil {
        trigger.setAttribute("tabindex", "0")
      } else {
        trigger.removeAttribute("tabindex")
      }

      guard let content = trigger.querySelector(":scope > .tooltip-content") else { return }
      let isInteractive = TooltipInstance.isInteractiveBubbleElement(trigger: trigger, content: content)
      let existingID = content.getAttribute("id") ?? ""
      if off {
        if !stringIsEmpty(existingID) {
          TooltipInstance.clearAria(bubbleID: existingID, interactive: isInteractive, from: trigger)
          for candidate in trigger.querySelectorAll(TooltipInstance.anyTriggerControlSelector) {
            TooltipInstance.clearAria(bubbleID: existingID, interactive: isInteractive, from: candidate)
          }
        }
        return
      }

      guard let owner else { return }
      if !isInteractive, let text = trigger.getAttribute("data-tooltip-text") {
        content.textContent = text
      }
      let bubbleID = TooltipInstance.ensureBubbleID(on: content)
      if owner.id != trigger.id {
        TooltipInstance.clearAria(bubbleID: bubbleID, interactive: isInteractive, from: trigger)
      }
      for candidate in trigger.querySelectorAll(TooltipInstance.anyTriggerControlSelector) {
        if candidate.id == owner.id { continue }
        TooltipInstance.clearAria(bubbleID: bubbleID, interactive: isInteractive, from: candidate)
      }
      if isInteractive {
        content.setAttribute(data("interactive"), "true")
        let existingRole = content.getAttribute("role") ?? ""
        if stringIsEmpty(existingRole) || stringEquals(existingRole, "tooltip") {
          content.setAttribute("role", "group")
        }
        owner.setAttribute("aria-controls", bubbleID)
        owner.setAttribute("aria-expanded", "false")
      } else if enabledInner == nil && TooltipInstance.hasDescendantControl(in: trigger) {
        TooltipInstance.addDescribedBy(bubbleID, to: owner)
      }
    }

    /// A trigger's bubble, wherever it is: inside its trigger until the
    /// tooltip is bound, portaled to <body> after. For words that change
    /// while it stands (a session's context line, live).
    public static func bubble(of trigger: DOM.Element) -> DOM.Element? {
      if let inside = trigger.querySelector(".tooltip-content") { return inside }
      guard let instance else { return nil }
      for tooltip in instance.instances {
        if let content = tooltip.bubble(of: trigger) { return content }
      }
      return nil
    }

    /// The tooltips under `root`, about to be taken out of the page (a
    /// fragment replaced in place): their bubbles, portaled to <body>, go
    /// with them, so none is left showing for a trigger that is gone.
    public static func release(in root: DOM.Element) {
      guard let instance else { return }
      var kept: [TooltipInstance] = []
      for tooltip in instance.instances {
        if tooltip.isInside(root) {
          tooltip.release()
        } else {
          kept.append(tooltip)
        }
      }
      instance.instances = kept
    }

    /// Dismisses every currently visible tooltip (used by sibling floating
    /// popovers so two tooltips never overlap on fast pointer glides).
    public static func dismissAll() {
      TooltipInstance.dismissAll()
    }

    /// Reparents hydrated tooltip portals whose triggers live inside `root`
    /// into their active modal container before modal inertness locks siblings.
    static func syncPortals(in root: DOM.Element) {
      guard let instance else { return }
      for tooltip in instance.instances where tooltip.isInside(root) {
        tooltip.ensurePortalContainer()
      }
    }

    /// Dismisses visible tooltips anchored inside `root` without moving focus.
    static func dismissAll(in root: DOM.Element) {
      TooltipInstance.dismissAll(in: root)
    }

    /// Whether a visible tooltip is currently anchored inside `container`.
    public static func hasVisibleTooltip(in container: DOM.Element) -> Bool {
      TooltipInstance.hasVisibleTooltip(in: container)
    }

    /// Dismisses the innermost visible tooltip (optionally scoped to
    /// `container`), restoring focus to its trigger without reopening when
    /// focus resided inside the bubble. Returns `true` if a tooltip closed.
    @discardableResult
    public static func dismissInnermost(in container: DOM.Element? = nil) -> Bool {
      TooltipInstance.dismissInnermost(in: container)
    }

    /// Drops portaled bubbles whose triggers have been removed from the
    /// document (e.g. after a fragment swap).
    public static func releaseDisconnected() {
      guard let instance else { return }
      var kept: [TooltipInstance] = []
      for tooltip in instance.instances {
        if !tooltip.isConnected {
          tooltip.release()
        } else {
          kept.append(tooltip)
        }
      }
      instance.instances = kept
    }

    /// Binds one dynamically built tooltip (`TooltipFactory`) inside the
    /// shared `TooltipHydration` instance so its bubble is tracked by
    /// `bubble(of:)` and `release(in:)` and never double-bound on hover.
    fileprivate static func bindElement(_ tooltip: DOM.Element) {
      let hydration: TooltipHydration
      if let existing = instance {
        hydration = existing
      } else {
        hydration = TooltipHydration()
        instance = hydration
      }
      _ = hydration.bindOne(tooltip)
    }
  }

  public enum TooltipFactory {
    /// Creates a tooltip trigger element wrapping an info icon, matching TooltipView output.
    public static func createElement(
      text: String,
      placement: TooltipView.Placement = .top,
      font: TooltipView.Font = .sans
    ) -> DOM.Element {
      // Beside 16px text (a session card's title): an info icon is the
      // tooltip's control, as tall as its text's line (22px), as the
      // server's card draws it (`IconView` at `lineHeightSmall22`).
      let view = TooltipView(tooltip: text, placement: placement, font: font) {
        IconView(icon: { size in InfoIconView(size: size) }, size: lineHeightSmall22)
      }
      let element = renderDetachedElement(view.render(), in: .span)
      TooltipHydration.bindElement(element)
      return element
    }
  }
#endif
