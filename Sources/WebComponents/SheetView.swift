#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import WebTypes

  /// One thing over what it covers, alone: a blurred, dimmed backdrop and,
  /// on it, a panel that slides down from the top. The ellipsis menu is one
  /// below the navbar, over the page; a gloss is one over the reader's pane
  /// it was opened in (user, 2026-10-08), whatever the pane's size, and
  /// fullscreen with it.
  ///
  /// It opens and closes by its `data-state` (`SheetMotion` on the client):
  /// closed, opening, open, closing.
  public struct SheetView: HTMLContent {
    public enum Placement: Sendable, Equatable {
      /// Fixed under the navbar, as tall as the rest of the screen; the
      /// panel as tall as what it holds, the backdrop under it.
      case belowNavbar(height: Int)
      /// Over the box it is put in (positioned, never fixed to the
      /// screen): the panel fills it. The box sets where its top is when it
      /// scrolls.
      case pane
      /// Fixed over the whole screen: the panel as tall as what it holds,
      /// the backdrop under it. Where a sheet that would cover a pane has
      /// none to cover (`DialogSheet`).
      case viewport
      /// A popover on a wide screen (user, 2026-11-01): no backdrop, the
      /// panel anchored beside what opened it (`DialogSheet.pop`, which
      /// sets where), at least 320 wide, as wide and tall as what it holds
      /// up to 320 tall, its body scrolling past that.
      case popover
    }

    let id: String
    let `class`: String
    let placement: Placement
    let content: [DOM.Node]

    public init(
      id: String = "", class: String = "", placement: Placement = .belowNavbar(height: 96),
      @HTMLBuilder content: () -> [DOM.Node]
    ) {
      self.id = id
      self.class = `class`
      self.placement = placement
      self.content = content()
    }

    public func build() -> DOM.Node {
      let navbarHeight: Int
      let placementName: String
      switch placement {
      case .belowNavbar(let height):
        navbarHeight = height
        placementName = "navbar"
      case .pane:
        navbarHeight = 0
        placementName = "pane"
      case .viewport:
        navbarHeight = 0
        placementName = "viewport"
      case .popover:
        navbarHeight = 0
        placementName = "popover"
      }
      var sheet = div {
        div {}
          .class("sheet-backdrop")
        div {
          content
        }
        .class("sheet-panel")
      }
      .class(`class`.isEmpty ? "sheet-view" : "sheet-view \(`class`)")
      .data("state", "closed")
      .data("placement", placementName)
      .ariaHidden(true)
      .setAttribute("inert", "")
      .style {
        selector("&") {
          display(.none)
          insetInlineStart(0)
          width(perc(100))
          zIndex(zIndexOverlay)
          pointerEvents(.none)
          // It clips its panel's slide and never scrolls (`ScrollPort`): its
          // panel is the scroller.
          overflow(.clip)
        }
        selector("&[popover]") {
          margin(0)
          padding(0)
          border(.none)
          background(.transparent)
          color(.inherit)
          CSS.Property("inset", "auto")
          maxWidth(.none)
          maxHeight(.none)
        }
        // Only a sheet below the navbar sets this rule: a pane or viewport
        // sheet's zero height would otherwise override it in the shared
        // style sheet and put the ellipsis menu flush with the screen's top.
        if case .belowNavbar = placement {
          selector("&[data-placement='navbar']") {
            position(.fixed)
            top(px(navbarHeight))
            height(calc(dvh(100) - px(navbarHeight)))
          }
        }
        selector("&[data-placement='pane']") {
          position(.absolute)
          top(0)
          height(perc(100))
        }
        selector("&[data-placement='viewport']") {
          position(.fixed)
          insetInlineStart(0)
          top(0)
          width(perc(100))
          height(dvh(100))
        }
        // A popover: where it stands is set on it (`DialogSheet.pop`); it
        // sizes to its panel while staying inside the scrollbar-free viewport.
        selector("&[data-placement='popover']") {
          position(.fixed)
          width(.maxContent)
          CSS.Property("min-width", "min(\(px(320).value), calc(min(100dvw, 100%) - \(spacing32.value)))")
          CSS.Property("max-width", "min(\(size512.value), calc(min(100dvw, 100%) - \(spacing32.value)))")
          height(.auto)
        }
        // Native CSS Anchor Positioning for opener-tethered popovers
        // (gated client-side on `data-anchored='true'` only when the browser
        // supports `position-area` and `anchor-name`): compositor-locked
        // scrolling with zero WASM scroll-listener jiggle, automatic edge flips,
        // and centered fallbacks when neither inline-aligned side fits.
        selector("&[data-placement='popover'][data-anchored='true']") {
          CSS.Property("position-area", "block-end span-inline-end")
          CSS.Property(
            "position-try-fallbacks",
            "flip-block, flip-inline, flip-block flip-inline, block-end center, block-start center, center")
          CSS.Property("position-visibility", "anchors-visible")
          CSS.Property("inset", "auto")
          margin(0)
          marginBlock(spacing8)
        }
        descendant(".sheet-backdrop") {
          position(.absolute)
          inset(0)
          backgroundColor(backgroundColorBackdropDark)
          backdropFilter(blur(rem(1)))
          webkitBackdropFilter(blur(rem(1)))
          opacity(0)
          pointerEvents(.none)
          transition(.opacity, transitionDurationMedium, transitionTimingFunctionSystem)
          zIndex(-1)
        }
        descendant(".sheet-panel") {
          position(.relative)
          width(perc(100))
          maxHeight(perc(100))
          backgroundColor(backgroundColorBase)
          paddingBlockStart(spacing16)
          paddingBlockEnd(spacing16)
          borderBlockEnd(borderWidthBase, .solid, borderColorSubtle)
          boxSizing(.borderBox)
          overflowY(.auto)
          opacity(0)
          transform(translateY(perc(-100)))
          transition(
            (.opacity, transitionDurationMedium, transitionTimingFunctionSystem),
            (.transform, transitionDurationMedium, transitionTimingFunctionSystem)
          )
          media(minWidth(minWidthBreakpointTablet)) {
            paddingBlockStart(spacing20)
            paddingBlockEnd(spacing20)
          }
        }
        // Over a pane, the panel is the pane: it fills it and what it holds
        // lays itself out in it.
        // Its inset 16 at every width, as the content's at its sides.
        selector("&[data-placement='pane'] .sheet-panel") {
          paddingBlock(spacing16)
          height(perc(100))
          display(.flex)
          flexDirection(.column)
          borderBlockEnd(.none)
        }
        // A popover's panel: no backdrop, framed by a subtle border and
        // rounded, never shadowed; it fades in where it stands rather than
        // sliding from above. At least 320 wide, it grows to fit what it
        // holds, up to 320 tall (user, 2026-11-01): past that its body
        // scrolls under the header (`DialogSheet`), with no edge fade.
        selector("&[data-placement='popover'] .sheet-backdrop") { display(.none) }
        selector("&[data-placement='popover'] .sheet-panel") {
          display(.flex)
          flexDirection(.column)
          width(perc(100))
          minWidth(0)
          maxWidth(perc(100))
          maxHeight(min(calc(px(320)), calc(dvh(100) - spacing32)))
          overflow(.hidden)
          paddingBlock(spacing16)
          border(borderWidthBase, .solid, borderColorSubtle)
          borderRadius(borderRadiusBase)
          transform(translateY(px(0)))
        }
        selector("&[data-state='opening']", "&[data-state='open']", "&[data-state='closing']") { display(.block) }
        selector("&[data-state='opening']", "&[data-state='open']") { pointerEvents(.auto) }
        selector("&[data-state='opening'] .sheet-backdrop") { pointerEvents(.auto) }
        selector("&[data-state='open'] .sheet-backdrop") {
          opacity(1)
          pointerEvents(.auto)
        }
        selector("&[data-state='open'] .sheet-panel") {
          opacity(1)
          transform(translateY(px(0)))
        }
        media(prefersReducedMotion(.reduce)) {
          selector("& .sheet-backdrop", "& .sheet-panel") {
            transition(.none).important()
            CSS.Property("transition-duration", "0.01ms").important()
            CSS.Property("transition-delay", "0s").important()
          }
          selector("&[data-state='open'] .sheet-backdrop", "&[data-state='open'] .sheet-panel") {
            transition(.none).important()
            CSS.Property("transition-duration", "0.01ms").important()
            CSS.Property("transition-delay", "0s").important()
          }
        }
      }
      if !id.isEmpty { sheet = sheet.id(id) }
      return sheet.build()
    }
  }
#endif

#if CLIENT
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import WebAPIs
  import WebTypes

  /// A `SheetView`'s motion: in on the next frame after it is shown, out
  /// before it is hidden, as the ellipsis menu has always moved.
  public enum SheetMotion {
    /// How long the panel takes to slide (`transitionDurationMedium`).
    public static let duration: Double = 250
    private static nonisolated(unsafe) var motionToken = 0

    public static func open(_ sheet: DOM.Element) {
      motionToken += 1
      let token = intToString(motionToken)
      sheet.setAttribute(data("sheet-motion"), token)
      sheet.removeAttribute("inert")
      sheet.setAttribute(.ariaHidden, false)
      if window.matchMedia("(prefers-reduced-motion: reduce)") {
        sheet.setAttribute(data("state"), "open")
        return
      }
      sheet.setAttribute(data("state"), "opening")
      window.requestAnimationFrame {
        if sheet.isConnected,
          stringEquals(sheet.getAttribute(data("sheet-motion")) ?? "", token),
          stringEquals(sheet.getAttribute(data("state")) ?? "", "opening")
        {
          sheet.setAttribute(data("state"), "open")
        }
      }
    }

    public static func close(_ sheet: DOM.Element, onComplete: (@Sendable () -> Void)? = nil) {
      motionToken += 1
      let token = intToString(motionToken)
      sheet.setAttribute(data("sheet-motion"), token)
      sheet.setAttribute("inert", "")
      sheet.setAttribute(.ariaHidden, true)
      if window.matchMedia("(prefers-reduced-motion: reduce)") {
        sheet.setAttribute(data("state"), "closed")
        if sheet.hasAttribute("popover") {
          sheet.hidePopover()
          sheet.removeAttribute("popover")
        }
        onComplete?()
        return
      }
      sheet.setAttribute(data("state"), "closing")
      window.setTimeout(duration) {
        if sheet.isConnected,
          stringEquals(sheet.getAttribute(data("sheet-motion")) ?? "", token),
          stringEquals(sheet.getAttribute(data("state")) ?? "", "closing")
        {
          sheet.setAttribute(data("state"), "closed")
          if sheet.hasAttribute("popover") {
            sheet.hidePopover()
            sheet.removeAttribute("popover")
          }
          onComplete?()
        }
      }
    }

    /// Closes `sheet` synchronously without scheduling a transition timer
    /// (used for unexpected host detachment or non-animated teardown).
    public static func closeImmediately(_ sheet: DOM.Element) {
      motionToken += 1
      let token = intToString(motionToken)
      sheet.setAttribute(data("sheet-motion"), token)
      sheet.setAttribute("inert", "")
      sheet.setAttribute(.ariaHidden, true)
      sheet.setAttribute(data("state"), "closed")
      if sheet.hasAttribute("popover") {
        sheet.hidePopover()
        sheet.removeAttribute("popover")
      }
    }

    public static func isOpen(_ sheet: DOM.Element) -> Bool {
      let state = sheet.getAttribute(data("state")) ?? ""
      return stringEquals(state, "open") || stringEquals(state, "opening")
    }

    /// Every `.dialog-sheet` currently open or opening (`data-state="open"` or `"opening"`).
    public static func openDialogSheets() -> [DOM.Element] {
      var open: [DOM.Element] = []
      for sheet in document.querySelectorAll(".dialog-sheet") where isOpen(sheet) {
        open.append(sheet)
      }
      return open
    }

    /// Whether a modal or blocking manual top-layer overlay currently covers the
    /// page: native `<dialog open>`, fullscreen element, fill-window artifact
    /// viewer, open blocking top-layer popover (excluding non-blocking tooltips
    /// and floating selection bars), or open `DialogSheetView`.
    /// A control in the foreground overlay keeps its own keyboard navigation.
    public static func hasBlockingTopLayerOverlay(above element: DOM.Element? = nil) -> Bool {
      func blocks(_ overlay: DOM.Element) -> Bool {
        guard let element else { return true }
        return !overlay.contains(element)
      }
      for dialog in document.querySelectorAll("dialog:modal") where blocks(dialog) { return true }
      for popover in document.querySelectorAll(
        "[popover]:popover-open:not(.dialog-sheet):not(.tooltip-view[data-portal='true']):not(.reactions-when-popover):not(.quote-passage-bar)"
      ) where blocks(popover) { return true }
      let frontSheet = DialogSheet.topmostOpenSheet
      if let frontSheet {
        if blocks(frontSheet) { return true }
      } else {
        for sheet in openDialogSheets() where blocks(sheet) { return true }
      }
      // A promoted sheet can cover a fullscreen viewer. A viewer opened
      // inside that sheet can in turn cover the sheet's other controls.
      let scope = frontSheet ?? document.documentElement
      if let fullscreen = document.fullscreenElement, scope.contains(fullscreen), blocks(fullscreen) { return true }
      for viewer in scope.querySelectorAll(".artifact-view[data-fills-window='true']") where blocks(viewer) {
        return true
      }
      return false
    }
  }
#endif
