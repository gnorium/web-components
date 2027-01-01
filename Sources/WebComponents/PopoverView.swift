import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

// PopoverView builds on both sides, so a component the client draws (the date
// picker) can carry one: build() stays embedded-safe, and every style that
// varies by instance keys off a data attribute, since all instances share one
// stylesheet.

/// A non-disruptive container that is overlaid on a web page or app, positioned near its trigger.
public struct PopoverView: HTMLContent {
  let id: String
  let open: Bool
  let title: String
  let icon: String?
  let useCloseButton: Bool
  let closeButtonLabel: String
  let primaryAction: PrimaryAction?
  let defaultAction: DefaultAction?
  let stackedActions: Bool
  let renderInPlace: Bool
  let placement: Placement
  let showsArrow: Bool
  let ariaLabel: String
  let managed: Bool
  let headerContent: [DOM.Node]
  let bodyContent: [DOM.Node]
  let footerContent: [DOM.Node]
  let `class`: String

  public enum Placement: String, CaseIterable, Sendable {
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

    public static func parse(_ raw: String) -> Placement? {
      for candidate in allCases where stringEquals(candidate.rawValue, raw) {
        return candidate
      }
      return nil
    }

    public var opposite: Placement {
      switch self {
      case .top: return .bottom
      case .topStart: return .bottomStart
      case .topEnd: return .bottomEnd
      case .bottom: return .top
      case .bottomStart: return .topStart
      case .bottomEnd: return .topEnd
      case .left: return .right
      case .leftStart: return .rightStart
      case .leftEnd: return .rightEnd
      case .right: return .left
      case .rightStart: return .leftStart
      case .rightEnd: return .leftEnd
      }
    }
  }

  /// Pure anchored placement geometry shared by standalone popovers and
  /// managed pickers (`DatePickerView`, `TimeInputView`, `NumberRangeInputView`).
  public enum Geometry {
    public struct Rect: Sendable {
      public let left: Double
      public let top: Double
      public let right: Double
      public let bottom: Double
      public var width: Double { max(0.0, right - left) }
      public var height: Double { max(0.0, bottom - top) }

      public init(left: Double, top: Double, right: Double, bottom: Double) {
        self.left = left
        self.top = top
        self.right = right
        self.bottom = bottom
      }
    }

    public struct Layout: Sendable {
      public let placement: Placement
      public let left: Double
      public let top: Double
      public let width: Double?
      public let availableHeight: Double

      public init(
        placement: Placement,
        left: Double,
        top: Double,
        width: Double?,
        availableHeight: Double
      ) {
        self.placement = placement
        self.left = left
        self.top = top
        self.width = width
        self.availableHeight = availableHeight
      }
    }

    public static func compute(
      preferred: Placement,
      anchor: Rect,
      popoverWidth: Double,
      popoverHeight: Double,
      viewportWidth: Double,
      viewportHeight: Double,
      gap: Double = 4.0,
      margin: Double = 8.0,
      isRTL: Bool = false,
      matchAnchorWidth: Bool = false
    ) -> Layout {
      let maxBoxWidth = max(0.0, viewportWidth - 2.0 * margin)
      let resolvedWidth: Double?
      let effectiveWidth: Double
      if matchAnchorWidth && anchor.width > 0 {
        let matched = min(anchor.width, maxBoxWidth)
        resolvedWidth = matched
        effectiveWidth = matched
      } else {
        resolvedWidth = nil
        effectiveWidth = min(max(0.0, popoverWidth), maxBoxWidth)
      }

      let spaceBelow = viewportHeight - margin - (anchor.bottom + gap)
      let spaceAbove = (anchor.top - gap) - margin
      let spaceRight = viewportWidth - margin - (anchor.right + gap)
      let spaceLeft = (anchor.left - gap) - margin

      let chosen: Placement
      switch preferred {
      case .bottom, .bottomStart, .bottomEnd:
        if popoverHeight <= spaceBelow {
          chosen = preferred
        } else if popoverHeight <= spaceAbove || spaceAbove > spaceBelow {
          chosen = preferred.opposite
        } else {
          chosen = preferred
        }
      case .top, .topStart, .topEnd:
        if popoverHeight <= spaceAbove {
          chosen = preferred
        } else if popoverHeight <= spaceBelow || spaceBelow > spaceAbove {
          chosen = preferred.opposite
        } else {
          chosen = preferred
        }
      case .right, .rightStart, .rightEnd:
        if popoverWidth <= spaceRight {
          chosen = preferred
        } else if popoverWidth <= spaceLeft || spaceLeft > spaceRight {
          chosen = preferred.opposite
        } else {
          chosen = preferred
        }
      case .left, .leftStart, .leftEnd:
        if popoverWidth <= spaceLeft {
          chosen = preferred
        } else if popoverWidth <= spaceRight || spaceRight > spaceLeft {
          chosen = preferred.opposite
        } else {
          chosen = preferred
        }
      }

      let rawLeft: Double
      let rawTop: Double
      let sideHeight: Double

      switch chosen {
      case .bottom, .bottomStart, .bottomEnd:
        rawTop = anchor.bottom + gap
        sideHeight = max(80.0, spaceBelow)
        switch chosen {
        case .bottom:
          rawLeft = (anchor.left + anchor.right - effectiveWidth) / 2.0
        case .bottomStart:
          rawLeft = isRTL ? (anchor.right - effectiveWidth) : anchor.left
        case .bottomEnd:
          rawLeft = isRTL ? anchor.left : (anchor.right - effectiveWidth)
        default:
          rawLeft = anchor.left
        }
      case .top, .topStart, .topEnd:
        rawTop = anchor.top - gap - popoverHeight
        sideHeight = max(80.0, spaceAbove)
        switch chosen {
        case .top:
          rawLeft = (anchor.left + anchor.right - effectiveWidth) / 2.0
        case .topStart:
          rawLeft = isRTL ? (anchor.right - effectiveWidth) : anchor.left
        case .topEnd:
          rawLeft = isRTL ? anchor.left : (anchor.right - effectiveWidth)
        default:
          rawLeft = anchor.left
        }
      case .right, .rightStart, .rightEnd:
        rawLeft = anchor.right + gap
        sideHeight = max(80.0, viewportHeight - 2.0 * margin)
        switch chosen {
        case .right:
          rawTop = (anchor.top + anchor.bottom - popoverHeight) / 2.0
        case .rightStart:
          rawTop = anchor.top
        case .rightEnd:
          rawTop = anchor.bottom - popoverHeight
        default:
          rawTop = anchor.top
        }
      case .left, .leftStart, .leftEnd:
        rawLeft = anchor.left - gap - effectiveWidth
        sideHeight = max(80.0, viewportHeight - 2.0 * margin)
        switch chosen {
        case .left:
          rawTop = (anchor.top + anchor.bottom - popoverHeight) / 2.0
        case .leftStart:
          rawTop = anchor.top
        case .leftEnd:
          rawTop = anchor.bottom - popoverHeight
        default:
          rawTop = anchor.top
        }
      }

      let maxLeft = max(margin, viewportWidth - margin - effectiveWidth)
      let clampedLeft = min(max(rawLeft, margin), maxLeft)
      let maxTop = max(margin, viewportHeight - margin - popoverHeight)
      let clampedTop = min(max(rawTop, margin), maxTop)
      let viewportLimit = max(80.0, viewportHeight - 2.0 * margin)

      return Layout(
        placement: chosen,
        left: clampedLeft,
        top: clampedTop,
        width: resolvedWidth,
        availableHeight: min(viewportLimit, sideHeight)
      )
    }
  }

  public struct PrimaryAction: Sendable {
    let label: String
    let actionColor: ActionColor

    /// Apple HIG color for the popover action
    public enum ActionColor: String, Sendable {
      case blue
      case red

      // Legacy aliases
      public static let progressive = ActionColor.blue
      public static let destructive = ActionColor.red
    }

    public init(label: String, actionColor: ActionColor = .blue) {
      self.label = label
      self.actionColor = actionColor
    }

    /// Legacy init
    public init(label: String, type: ActionColor) {
      self.label = label
      self.actionColor = type
    }
  }

  public struct DefaultAction: Sendable {
    let label: String

    public init(label: String) {
      self.label = label
    }
  }

  public init(
    id: String = "",
    open: Bool = false,
    title: String = "",
    icon: String? = nil,
    useCloseButton: Bool = false,
    closeButtonLabel: String = "Close",
    primaryAction: PrimaryAction? = nil,
    defaultAction: DefaultAction? = nil,
    stackedActions: Bool = false,
    renderInPlace: Bool = false,
    placement: Placement = .bottom,
    showsArrow: Bool = true,
    ariaLabel: String = "",
    managed: Bool = false,
    class: String = "",
    @HTMLBuilder header: () -> [DOM.Node] = { [] },
    @HTMLBuilder body: () -> [DOM.Node] = { [] },
    @HTMLBuilder footer: () -> [DOM.Node] = { [] }
  ) {
    self.id = id
    self.open = open
    self.title = title
    self.icon = icon
    self.useCloseButton = useCloseButton
    self.closeButtonLabel = closeButtonLabel
    self.primaryAction = primaryAction
    self.defaultAction = defaultAction
    self.stackedActions = stackedActions
    self.renderInPlace = renderInPlace
    self.placement = placement
    self.showsArrow = showsArrow
    self.ariaLabel = ariaLabel
    self.managed = managed
    self.`class` = `class`
    self.headerContent = header()
    self.bodyContent = body()
    self.footerContent = footer()
  }

  public func build() -> DOM.Node {
    let hasCustomHeader = !headerContent.isEmpty
    let hasIcon = if let _ = icon { true } else { false }
    let hasTitle = !stringIsEmpty(title)
    let hasPrimaryAction = if let _ = primaryAction { true } else { false }
    let hasDefaultAction = if let _ = defaultAction { true } else { false }
    let hasActions = hasPrimaryAction || hasDefaultAction
    let hasFooterContent = !footerContent.isEmpty

    var popover = div {
      if showsArrow {
        div {}
          .class("popover-arrow")
      }

      // Header
      if hasCustomHeader || hasIcon || hasTitle || useCloseButton {
        div {
          if hasCustomHeader {
            headerContent
          } else {
            div {
              if let iconValue = icon {
                span { iconValue }
                  .class("popover-icon")
                  .ariaHidden(true)
              }

              if hasTitle {
                h2 { title }
                  .class("popover-title")
              }
            }
            .class("popover-header-content")
          }

          if useCloseButton {
            CloseButtonView(ariaLabel: closeButtonLabel, class: "popover-close-button")
          }
        }
        .class("popover-header")
      }

      // Body
      div {
        bodyContent
      }
      .class("popover-body")

      // Footer
      if hasActions || hasFooterContent {
        div {
          if hasFooterContent {
            footerContent
          } else {
            if let defAction = defaultAction {
              div {
                ButtonView(
                  label: defAction.label,
                  buttonColor: .gray,
                  weight: .subtle,
                  size: .large
                )
              }
              .class("popover-default-button")
            }

            if let primAction = primaryAction {
              div {
                ButtonView(
                  label: primAction.label,
                  buttonColor: {
                    switch primAction.actionColor {
                    case .blue: return ButtonView.ButtonColor.blue
                    case .red: return ButtonView.ButtonColor.red
                    }
                  }(),
                  weight: .solid,
                  size: .large
                )
              }
              .class("popover-primary-button")
            }
          }
        }
        .class("popover-footer")
      }
    }
    .class(stringIsEmpty(`class`) ? "popover-view" : "popover-view \(`class`)")
    .data("open", open)
    .data("placement", placement.rawValue)
    .data("render-in-place", renderInPlace)
    .data("stacked-actions", stackedActions)
    .data("popover-managed", managed)
    .role(.dialog)
    .ariaModal(false)

    if !stringIsEmpty(id) {
      popover = popover.id(id)
    }
    if !stringIsEmpty(ariaLabel) {
      popover = popover.ariaLabel(ariaLabel)
    }

    return popover.style {
      selector("&") {
        position(.absolute)
        backgroundColor(backgroundColorBase)
        border(borderWidthBase, .solid, borderColorSubtle)
        borderRadius(borderRadiusBase)
        zIndex(zIndexPopover)
        minWidth(px(256))
        maxWidth(px(320))
        padding(0)
      }
      selector("&[popover]") {
        margin(0)
        color(colorBase)
        overflow(.visible)
        CSS.Property("inset", "auto")
      }
      selector("&[data-popover-anchored='true']") {
        position(.fixed)
        CSS.Property("inset", "auto")
        margin(0)
        zIndex(zIndexPopover)
      }
      selector("&[data-open='false']") { display(.none) }

      descendant(".popover-arrow") {
        position(.absolute)
        width(px(12))
        height(px(12))
        backgroundColor(backgroundColorBase)
        border(borderWidthBase, .solid, borderColorSubtle)
        transform(rotate(deg(45)))
      }
      // The arrow sits on the side facing the trigger. The square is turned
      // 45deg, so which two of its borders to drop is a physical matter.
      selector("&[data-placement^='top'] .popover-arrow") {
        bottom(px(-7))
        borderTop(.none)
        borderLeft(.none)
      }
      selector("&[data-placement^='bottom'] .popover-arrow") {
        top(px(-7))
        borderBottom(.none)
        borderRight(.none)
      }
      selector("&[data-placement^='left'] .popover-arrow") {
        right(px(-7))
        borderLeft(.none)
        borderBottom(.none)
      }
      selector("&[data-placement^='right'] .popover-arrow") {
        left(px(-7))
        borderTop(.none)
        borderRight(.none)
      }
      selector("&[data-placement='top'] .popover-arrow", "&[data-placement='bottom'] .popover-arrow") {
        left(perc(50))
        marginLeft(px(-6))
      }
      selector("&[data-placement='top-start'] .popover-arrow", "&[data-placement='bottom-start'] .popover-arrow") {
        insetInlineStart(spacing16)
      }
      selector("&[data-placement='top-end'] .popover-arrow", "&[data-placement='bottom-end'] .popover-arrow") {
        insetInlineEnd(spacing16)
      }
      selector("&[data-placement='left'] .popover-arrow", "&[data-placement='right'] .popover-arrow") {
        top(perc(50))
        marginTop(px(-6))
      }
      selector("&[data-placement='left-start'] .popover-arrow", "&[data-placement='right-start'] .popover-arrow") {
        top(spacing16)
      }
      selector("&[data-placement='left-end'] .popover-arrow", "&[data-placement='right-end'] .popover-arrow") {
        bottom(spacing16)
      }

      descendant(".popover-header") {
        display(.flex)
        alignItems(.center)
        justifyContent(.spaceBetween)
        gap(spacing8)
        padding(spacing12)
        borderBottom(borderWidthBase, .solid, borderColorSubtle)
      }

      descendant(".popover-header-content") {
        display(.flex)
        alignItems(.center)
        gap(spacing8)
        flex(1)
        minWidth(0)
      }

      descendant(".popover-icon") {
        display(.inlineFlex)
        alignItems(.center)
        justifyContent(.center)
        // As tall as the title's line beside it.
        width(lineHeightSmall22)
        height(lineHeightSmall22)
        flexShrink(0)
        color(colorSubtle)
        fontSize(fontSizeLarge18)
      }

      descendant(".popover-title") {
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        fontWeight(fontWeightSemiBold)
        lineHeight(lineHeightSmall22)
        color(colorBase)
        margin(0)
        flex(1)
        minWidth(0)
      }

      descendant(".popover-body") {
        padding(spacing12)
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightMedium26)
        color(colorBase)
      }

      descendant(".popover-footer") {
        display(.flex)
        flexDirection(.row)
        justifyContent(.flexStart)
        gap(spacing8)
        padding(spacing12)
        borderTop(borderWidthBase, .solid, borderColorSubtle)
      }
      selector("&[data-stacked-actions='true'] .popover-footer") { flexDirection(.column) }
      selector("&[data-stacked-actions='true'] .popover-primary-button") { order(-1) }
    }
  }
}

#if CLIENT
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  /// Shared top-layer and portal-fallback placement controller for standalone
  /// `PopoverView` surfaces and managed pickers (`DatePickerView`,
  /// `TimeInputView`, `NumberRangeInputView`).
  final class AnchoredPopover: @unchecked Sendable {
    private let popover: DOM.Element
    private let preferredPlacement: PopoverView.Placement
    private let renderInPlace: Bool
    private let matchAnchorWidth: Bool
    private let gap: Double
    private let margin: Double
    private let portalScopeClasses: [String]
    private let portalScopeData: [(String, String)]

    private var anchor: DOM.Element?
    private var active = false
    private var inTopLayer = false
    private var portalHost: DOM.Element?
    private var originalParent: DOM.Element?
    private var placeholder: DOM.Element?
    private var anchorResizeHandle: Int32 = -1
    private var popoverResizeHandle: Int32 = -1
    private var repositionQueued = false

    private nonisolated(unsafe) static var opened: [AnchoredPopover] = []
    private nonisolated(unsafe) static var listening = false

    init(
      popover: DOM.Element,
      preferredPlacement: PopoverView.Placement = .bottomStart,
      renderInPlace: Bool = false,
      matchAnchorWidth: Bool = false,
      gap: Double = 4.0,
      margin: Double = 8.0,
      portalScopeClasses: [String] = [],
      portalScopeData: [(String, String)] = []
    ) {
      self.popover = popover
      self.preferredPlacement = preferredPlacement
      self.renderInPlace = renderInPlace
      self.matchAnchorWidth = matchAnchorWidth
      self.gap = gap
      self.margin = margin
      self.portalScopeClasses = portalScopeClasses
      self.portalScopeData = portalScopeData
    }

    private static func listen() {
      guard !listening else { return }
      listening = true
      _ = document.addEventListener("scroll", { event in
        guard !opened.isEmpty else { return }
        let target = event.target
        for item in opened where item.active {
          if let target, item.popover.contains(target) { continue }
          item.scheduleReposition()
        }
      }, capture: true, passive: true)
      _ = window.addEventListener("resize", { _ in
        for item in opened where item.active {
          item.scheduleReposition()
        }
      }, capture: false, passive: true)
    }

    func mount(anchoredTo anchor: DOM.Element) {
      if active {
        if self.anchor?.id != anchor.id {
          stopObservers()
          self.anchor = anchor
          startObservers()
        }
        reposition()
        return
      }
      self.anchor = anchor
      active = true
      Self.listen()
      if !Self.opened.contains(where: { $0.popover.id == popover.id }) {
        Self.opened.append(self)
      }

      if !renderInPlace {
        popover.setAttribute("popover", "manual")
        popover.hidePopover()
        if popover.showPopover() {
          inTopLayer = true
        } else {
          popover.removeAttribute("popover")
          mountPortalFallback(for: anchor)
        }
        popover.setAttribute(data("popover-anchored"), "true")
      }

      startObservers()
      reposition()
    }

    func unmount() {
      guard active else { return }
      active = false
      repositionQueued = false
      Self.opened.removeAll { $0.popover.id == popover.id }
      stopObservers()

      if inTopLayer {
        if popover.hasAttribute("popover") {
          popover.hidePopover()
          popover.removeAttribute("popover")
        }
        inTopLayer = false
      }

      restorePortalIfNeeded()
      popover.removeAttribute(data("popover-anchored"))
      _ = popover.style.removeProperty("left")
      _ = popover.style.removeProperty("top")
      _ = popover.style.removeProperty("right")
      _ = popover.style.removeProperty("bottom")
      _ = popover.style.removeProperty("width")
      _ = popover.style.removeProperty("translate")
      ScrollPort.resetManagedSurface(scrollable: popover.querySelector(".popover-body"))
      anchor = nil
    }

    func scheduleReposition() {
      guard active, !repositionQueued else { return }
      repositionQueued = true
      _ = window.requestAnimationFrame { [self] in
        self.repositionQueued = false
        self.reposition()
      }
    }

    func reposition() {
      guard active, popover.isConnected, let anchor, anchor.isConnected else { return }
      guard let anchorRect = anchor.getBoundingClientRect() else { return }
      let docEl = document.documentElement
      let viewportWidth = docEl.clientWidth > 0 ? docEl.clientWidth : window.innerWidth
      let viewportHeight = docEl.clientHeight > 0 ? docEl.clientHeight : window.innerHeight
      guard viewportWidth > 0, viewportHeight > 0 else { return }

      let isRTL = stringEquals(window.getComputedStyle(anchor).getPropertyValue("direction"), "rtl")
      if let host = portalHost {
        if isRTL { host.setAttribute("dir", "rtl") } else { host.removeAttribute("dir") }
      }

      let anchorGeometry = PopoverView.Geometry.Rect(
        left: anchorRect.left,
        top: anchorRect.top,
        right: anchorRect.right,
        bottom: anchorRect.bottom
      )

      if renderInPlace {
        _ = popover.style.removeProperty("translate")
        let box = popover.getBoundingClientRect()
        let width = box?.width ?? 0.0
        let height = box?.height ?? 0.0
        let layout = PopoverView.Geometry.compute(
          preferred: preferredPlacement,
          anchor: anchorGeometry,
          popoverWidth: width,
          popoverHeight: height,
          viewportWidth: viewportWidth,
          viewportHeight: viewportHeight,
          gap: gap,
          margin: margin,
          isRTL: isRTL,
          matchAnchorWidth: false
        )
        popover.setAttribute(data("placement"), layout.placement.rawValue)
        if let placed = popover.getBoundingClientRect() {
          var dx = 0.0
          if placed.right > viewportWidth - margin {
            dx -= placed.right - (viewportWidth - margin)
          }
          if placed.left + dx < margin {
            dx += margin - (placed.left + dx)
          }
          if dx > 0.5 || dx < -0.5 {
            popover.style.setProperty("translate", stringJoin([doubleToString(dx), "px 0px"], separator: ""))
          } else {
            _ = popover.style.removeProperty("translate")
          }
        }
        return
      }

      // Reset body max-height before measuring natural dimensions so expansion
      // after a viewport growth or pane change recovers cleanly.
      let body = popover.querySelector(".popover-body")
      ScrollPort.resetManagedSurface(scrollable: body)

      if matchAnchorWidth && anchorGeometry.width > 0 {
        let maxBoxWidth = max(0.0, viewportWidth - 2.0 * margin)
        let targetWidth = min(anchorGeometry.width, maxBoxWidth)
        popover.style.setProperty("width", Self.px(targetWidth))
      }

      // Calibrate fixed/top-layer origin at (0, 0) so pinch-zoom or fallback
      // transformed containers cancel out identically.
      popover.style.setProperty("left", "0px")
      popover.style.setProperty("top", "0px")
      popover.style.setProperty("right", "auto")
      popover.style.setProperty("bottom", "auto")
      guard let origin = popover.getBoundingClientRect() else { return }
      let ox = origin.left
      let oy = origin.top
      var measuredWidth = origin.width
      var measuredHeight = origin.height

      var layout = PopoverView.Geometry.compute(
        preferred: preferredPlacement,
        anchor: anchorGeometry,
        popoverWidth: measuredWidth,
        popoverHeight: measuredHeight,
        viewportWidth: viewportWidth,
        viewportHeight: viewportHeight,
        gap: gap,
        margin: margin,
        isRTL: isRTL,
        matchAnchorWidth: matchAnchorWidth
      )

      // Constrain scrollable body height when the popover exceeds viewport
      // height (or available height on its chosen side when at least 160px).
      let targetLimit = layout.availableHeight >= 160.0
        ? layout.availableHeight
        : max(80.0, viewportHeight - 2.0 * margin)
      if let body, measuredHeight > targetLimit + 1.0,
        let bodyBox = body.getBoundingClientRect(),
        let constrained = ScrollPort.constrainedScrollableMaxHeight(
          surfaceHeight: measuredHeight,
          scrollableHeight: bodyBox.height,
          viewportHeight: targetLimit + 2.0 * margin,
          margin: margin
        )
      {
        body.style.setProperty("max-height", stringJoin([intToString(Int(constrained)), "px"], separator: ""))
        body.setAttribute("data-scrollport-max-height", "true")
        if let updated = popover.getBoundingClientRect() {
          measuredWidth = updated.width
          measuredHeight = updated.height
          layout = PopoverView.Geometry.compute(
            preferred: preferredPlacement,
            anchor: anchorGeometry,
            popoverWidth: measuredWidth,
            popoverHeight: measuredHeight,
            viewportWidth: viewportWidth,
            viewportHeight: viewportHeight,
            gap: gap,
            margin: margin,
            isRTL: isRTL,
            matchAnchorWidth: matchAnchorWidth
          )
        }
      }

      popover.setAttribute(data("placement"), layout.placement.rawValue)
      popover.style.setProperty("left", Self.px(layout.left - ox))
      popover.style.setProperty("top", Self.px(layout.top - oy))
      popover.style.setProperty("right", "auto")
      popover.style.setProperty("bottom", "auto")
    }

    private func startObservers() {
      stopObservers()
      if let anchor {
        anchorResizeHandle = anchor.observeResize { [self] _, _ in
          self.scheduleReposition()
        }
      }
      popoverResizeHandle = popover.observeResize { [self] _, _ in
        self.scheduleReposition()
      }
    }

    private func stopObservers() {
      if anchorResizeHandle >= 0, let anchor {
        anchor.unobserveResize(anchorResizeHandle)
      }
      anchorResizeHandle = -1
      if popoverResizeHandle >= 0 {
        popover.unobserveResize(popoverResizeHandle)
      }
      popoverResizeHandle = -1
    }

    private func mountPortalFallback(for anchor: DOM.Element) {
      let container = DialogSheet.activeModalContainer(for: anchor)
      let marker = document.createElement(.span)
      marker.setAttribute("hidden", "hidden")
      marker.setAttribute(data("popover-placeholder"), "true")
      if let parent = popover.parentElement {
        originalParent = parent
        parent.insertBefore(marker, popover)
        placeholder = marker
      } else {
        marker.forgetIfDetached()
      }

      if !portalScopeClasses.isEmpty {
        let host = document.createElement(.div)
        host.className = stringJoin(portalScopeClasses, separator: " ")
        host.setAttribute(data("popover-portal-host"), "true")
        for (key, value) in portalScopeData {
          host.setAttribute(key, value)
        }
        host.style.setProperty("position", "fixed")
        host.style.setProperty("inset", "0")
        host.style.setProperty("width", "0")
        host.style.setProperty("height", "0")
        host.style.setProperty("pointer-events", "none")
        host.style.setProperty("overflow", "visible")
        host.style.setProperty("z-index", "var(--z-index-popover)")
        popover.style.setProperty("pointer-events", "auto")
        host.appendChild(popover)
        container.appendChild(host)
        portalHost = host
      } else {
        container.appendChild(popover)
      }
    }

    private func restorePortalIfNeeded() {
      if let parent = originalParent, parent.isConnected {
        if let marker = placeholder, marker.isConnected, marker.parentElement?.id == parent.id {
          parent.insertBefore(popover, marker)
        } else {
          parent.appendChild(popover)
        }
      }
      if let marker = placeholder {
        marker.remove()
        marker.forgetIfDetached()
        placeholder = nil
      }
      if let host = portalHost {
        host.remove()
        host.forgetIfDetached()
        portalHost = nil
        _ = popover.style.removeProperty("pointer-events")
      }
      originalParent = nil
    }

    private static func px(_ value: Double) -> String {
      stringJoin([doubleToString(value), "px"], separator: "")
    }
  }

  private class PopoverInstance: @unchecked Sendable {
    let popover: DOM.Element
    private var closeButton: DOM.Element?
    private var primaryButton: DOM.Element?
    private var defaultButton: DOM.Element?
    private let anchored: AnchoredPopover
    private let initialParent: DOM.Element?
    private var openObserver: Int32 = -1

    var isOpen: Bool {
      stringEquals(popover.getAttribute("data-open") ?? "", "true")
    }

    init(popover: DOM.Element) {
      self.popover = popover
      self.initialParent = popover.parentElement
      let preferred = PopoverView.Placement.parse(popover.getAttribute(data("placement")) ?? "") ?? .bottom
      let renderInPlace = stringEquals(popover.getAttribute(data("render-in-place")) ?? "", "true")
      self.anchored = AnchoredPopover(
        popover: popover,
        preferredPlacement: preferred,
        renderInPlace: renderInPlace,
        matchAnchorWidth: false,
        gap: 8.0,
        margin: 8.0
      )

      closeButton = popover.querySelector(".popover-close-button")
      primaryButton = popover.querySelector(".popover-primary-button")
      defaultButton = popover.querySelector(".popover-default-button")

      bindEvents()
      openObserver = popover.observeMutations(attributes: true, attributeFilter: ["data-open"]) { [self] in
        self.syncOpenState()
      }
      syncOpenState()
    }

    func dispose() {
      if openObserver >= 0 {
        popover.unobserveMutations(openObserver)
        openObserver = -1
      }
      anchored.unmount()
    }

    private func syncOpenState() {
      if isOpen {
        positionPopover()
      } else {
        anchored.unmount()
      }
    }

    private func bindEvents() {
      // Close button
      if let closeBtn = closeButton {
        _ = closeBtn.addEventListener(.click) { [self] _ in
          self.closePopover(restoreFocus: true)
        }
      }

      // Primary action button
      if let primBtn = primaryButton {
        _ = primBtn.addEventListener(.click) { [self] _ in
          let event = CustomEvent(type: "popover-primary", detail: "")
          self.popover.dispatchEvent(event)
        }
      }

      // Default action button
      if let defBtn = defaultButton {
        _ = defBtn.addEventListener(.click) { [self] _ in
          let event = CustomEvent(type: "popover-default", detail: "")
          self.popover.dispatchEvent(event)
        }
      }

      // Keyboard dismissal (non-modal popovers do not trap Tab)
      _ = popover.addEventListener(.keydown) { [self] (event: Event) in
        self.handleEscape(event)
      }
    }

    // Tab can leave through the opener after Shift-Tab returns there.
    func handleFocusOut(from previous: DOM.Element, to next: DOM.Node) {
      guard isOpen, !popover.contains(next) else { return }
      let opener = openerElement()
      guard popover.contains(previous) || opener?.contains(previous) == true,
        opener?.contains(next) != true
      else { return }
      closePopover(restoreFocus: false)
    }

    func handleOutsideClick(_ target: DOM.Element) {
      guard isOpen, !popover.contains(target) else { return }
      if let opener = openerElement(), opener.contains(target) { return }
      closePopover(restoreFocus: false)
    }

    /// Whether this popover is the active Escape target: yields to any open
    /// native `<dialog>` or `DialogSheet` that does NOT enclose this popover,
    /// while handling Escape before an enclosing parent dialog so the popover
    /// closes first.
    private func ownsEscape() -> Bool {
      guard isOpen, popover.isConnected else { return false }
      for dialog in document.querySelectorAll("dialog[open]") {
        if !dialog.contains(popover) { return false }
      }
      for sheet in SheetMotion.openDialogSheets() {
        if !sheet.contains(popover) { return false }
      }
      return true
    }

    func handleDocumentEscape(_ event: Event) {
      handleEscape(event)
    }

    private func handleEscape(_ event: Event) {
      guard stringEquals(event.key, "Escape"), !event.defaultPrevented, ownsEscape() else { return }
      event.preventDefault()
      event.stopPropagation()
      closePopover(restoreFocus: true)
    }

    private func openerElement() -> DOM.Element? {
      let id = popover.getAttribute("id") ?? ""
      guard !stringIsEmpty(id) else { return nil }
      for candidate in document.querySelectorAll("[aria-controls]") {
        if let controls = candidate.getAttribute("aria-controls"), stringEquals(controls, id) {
          return candidate
        }
      }
      return nil
    }

    private func positionPopover() {
      guard isOpen else { return }
      guard let anchor = openerElement() ?? initialParent ?? popover.parentElement else { return }
      anchored.mount(anchoredTo: anchor)
    }

    private func closePopover(restoreFocus: Bool = false) {
      guard isOpen else { return }
      let hadFocusInside = document.activeElement.map { popover.contains($0) } ?? false
      let opener = openerElement()
      anchored.unmount()
      popover.dataset["open"] = "false"
      opener?.setAttribute("aria-expanded", "false")

      // Dispatch close event
      let event = CustomEvent(type: "popover-close", detail: "")
      popover.dispatchEvent(event)

      if restoreFocus, let opener, opener.isConnected {
        if hadFocusInside || (document.activeElement.map { $0.id != opener.id } ?? true) {
          opener.focus()
        }
      }
    }
  }

  public class PopoverHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: PopoverHydration?
    private static nonisolated(unsafe) var listening = false
    private var instances: [PopoverInstance] = []

    public init() {
      installSharedDocumentListener()
      hydrateAllPopovers()
    }

    public static func hydrateIfPresent() {
      if let instance {
        instance.hydrateAllPopovers()
      } else if document.querySelector(".popover-view:not([data-popover-managed='true'])") != nil {
        instance = PopoverHydration()
      }
    }

    private func pruneDisconnected() {
      var live: [PopoverInstance] = []
      for item in instances {
        if item.popover.isConnected {
          live.append(item)
        } else {
          item.dispose()
          item.popover.forgetIfDetached()
        }
      }
      instances = live
    }

    private func installSharedDocumentListener() {
      guard !Self.listening else { return }
      Self.listening = true
      _ = document.addEventListener(.focusout) { (event: Event) in
        guard let hydration = PopoverHydration.instance, let previous = event.target,
          let next = event.payload.relatedTarget else { return }
        for item in hydration.instances where item.popover.isConnected {
          item.handleFocusOut(from: previous, to: next)
        }
      }
      _ = document.addEventListener(.click) { (event: Event) in
        guard let hydration = PopoverHydration.instance, let target = event.target else { return }
        hydration.pruneDisconnected()
        for popoverInstance in hydration.instances {
          popoverInstance.handleOutsideClick(target)
        }
      }
      _ = document.addEventListener(.keydown) { (event: Event) in
        guard stringEquals(event.key, "Escape"), let hydration = PopoverHydration.instance else { return }
        hydration.pruneDisconnected()
        for popoverInstance in hydration.instances {
          popoverInstance.handleDocumentEscape(event)
        }
      }
    }

    private func hydrateAllPopovers() {
      pruneDisconnected()
      let allPopovers = document.querySelectorAll(".popover-view:not([data-popover-managed='true'])")

      for popover in allPopovers {
        if stringEquals(popover.getAttribute(data("popover-hydrated")) ?? "", "true") { continue }
        popover.setAttribute(data("popover-hydrated"), "true")
        let instance = PopoverInstance(popover: popover)
        instances.append(instance)
      }
    }
  }
#endif
