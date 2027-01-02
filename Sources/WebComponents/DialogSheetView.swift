import EmbeddedSwiftUtilities

enum DialogSheetAnchor {
  static func name(for sheetID: Int32) -> String {
    stringJoin(["--dialog-sheet-anchor-", intToString(Int(sheetID))], separator: "")
  }

  /// An opener can anchor more than one sheet. Closing one releases only its name.
  static func updating(_ names: String, name: String, active: Bool) -> String {
    var kept: [String] = []
    for part in stringSplit(names, separator: ",") {
      let existing = stringTrim(part)
      if !stringIsEmpty(existing), !stringEquals(existing, "none"), !stringEquals(existing, name) {
        kept.append(existing)
      }
    }
    if active { kept.append(name) }
    return stringJoin(kept, separator: ", ")
  }
}

#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import WebTypes

  /// A dialog in a sheet (`SheetView`): its title and a close button in a
  /// header that stays, what it holds under them, scrolling (user,
  /// 2026-10-08). A gloss is one (`GlossSheetView`), over the reader's pane
  /// it was opened in; a faded value shown whole is one (`EdgeFadeSheetView`),
  /// over the pane that holds it, or the screen.
  ///
  /// What it covers is the nearest box marked `data-sheet-host` around what
  /// opened it (a positioned box), or, with none, the screen: `DialogSheet` on the client moves
  /// it there, opens and closes it, takes Esc, the close button and the
  /// backdrop, keeps Tab inside it while it is open, and gives the focus back
  /// to what opened it. On a wide screen it may open as a popover instead
  /// (user, 2026-11-01: `DialogSheet.pop`), anchored beside what opened it,
  /// with no backdrop: Esc, its close button or a click outside closes it.
  public struct DialogSheetView: HTMLContent {
    let `class`: String
    let ariaLabel: String
    let title: [DOM.Node]
    let content: [DOM.Node]

    /// `class` goes on the sheet (`.sheet-view`), so a page's rules and its
    /// client find this one dialog among others.
    public init(
      class: String, ariaLabel: String,
      @HTMLBuilder title: () -> [DOM.Node] = { [] },
      @HTMLBuilder content: () -> [DOM.Node] = { [] }
    ) {
      self.class = `class`
      self.ariaLabel = ariaLabel
      self.title = title()
      self.content = content()
    }

    public func build() -> DOM.Node {
      div {
        SheetView(class: "dialog-sheet \(`class`)", placement: .pane) {
          div {
            div {
              div { title }
                .class("dialog-sheet-title")
              CloseButtonView(ariaLabel: "Close", class: "dialog-sheet-close")
            }
            .class("dialog-sheet-header")
            div { content }
              .class("dialog-sheet-body")
          }
          .class("dialog-sheet-content")
          .role("dialog")
          .ariaModal(true)
          .ariaLabel(ariaLabel)
        }
      }
      .class("dialog-sheet-view")
      .style {
        selector("&") {
          display(.contents)
        }
        // Over a pane, the panel is the pane: its header stays, its body
        // scrolls.
        descendant(".dialog-sheet-content") {
          display(.flex)
          flexDirection(.column)
          gap(spacing16)
          flex(1)
          width(perc(100))
          minWidth(0)
          minHeight(0)
          boxSizing(.borderBox)
        }
        descendant(".dialog-sheet-header") {
          display(.flex)
          alignItems(.flexStart)
          justifyContent(.spaceBetween)
          gap(spacing12)
          minWidth(0)
          flexShrink(0)
          paddingInline(spacing16)
        }
        descendant(".dialog-sheet-title") {
          flex(1)
          minWidth(0)
        }
        descendant(".dialog-sheet-body") {
          flex(1)
          width(perc(100))
          minWidth(0)
          minHeight(0)
          boxSizing(.borderBox)
          // Keep inline padding inside the scroller so outer 1px rings
          // (`.outliner-marker::after`, focus outlines) are never clipped
          // at the start edge and content pills stay clear of the scrollbar.
          paddingInline(spacing16)
          paddingBlock(borderWidthBase)
          overflowX(.hidden)
          overflowY(.auto)
        }
        descendant(".dialog-sheet-body:empty") {
          display(.none)
        }
      }
      .style(prefix: false) {
        // The pane a sheet covers holds still under it: the sheet sits over
        // what the pane shows, from where it had scrolled to. A host is
        // positioned itself (relative, or absolute as a reader's pane frame
        // is laid beside its image): forced relative here, a reader's
        // absolute frame fell into the flow and grew over the image pane
        // (user, 2026-10-14).
        // A marked host (`data-sheet-host`, a reader's pane frame) neither
        // scrolls nor zooms and clips (`overflow: clip`): made hidden here it
        // became a box a focus could scroll sideways, its pane left cut off
        // at its start (user, 2026-11-05). It is left as it is.
        selector("[data-sheet-covered='true']:not([data-sheet-host])") {
          overflow(.hidden).important()
        }
      }
      .build()
    }
  }
#endif

#if CLIENT
  import DOMBuilder
  import WebAPIs
  import WebTypes

  /// A `DialogSheetView` on the client: opened over what it covers, closed
  /// by Esc, its close button or its backdrop, Tab kept inside it while it
  /// is open, the focus given back to what opened it. Its listeners are the
  /// document's, and act only while it is open.
  public final class DialogSheet: @unchecked Sendable {
    /// The view (`.dialog-sheet-view`).
    public let view: DOM.Element
    /// What moves to the host: the view, or the component wrapping it, whose
    /// rules hold only inside it.
    private let moving: DOM.Element
    /// The sheet in it (`.sheet-view`).
    public let sheet: DOM.Element
    /// Called as it closes.
    public var onClose: (() -> Void)?
    /// Incremented on every open, pop, and close so delayed close-completion
    /// reparenting never races with a subsequent open/pop.
    private var closeGeneration = 0
    /// What it covers; nil for the screen.
    private var host: DOM.Element?
    /// What opened it, which has the focus again when it closes.
    public private(set) var opener: DOM.Element?
    /// Where a popover stands beside: the box it was anchored to, kept so it
    /// can be placed again once what it holds has grown; nil while it is a
    /// sheet.
    private var anchor: DOM.Rect?
    /// Whether its popover follows its opener as the page scrolls (it was
    /// anchored to it); else a scroll closes it.
    private var followsOpener = false
    /// Whether the currently open popover is positioned natively via CSS Anchor
    /// Positioning (zero JS/WASM work on scroll).
    private var cssAnchored = false
    /// The opener carrying this sheet's CSS anchor name.
    private var anchoredOpener: DOM.Element?
    /// Native CSS Anchor Positioning feature detection (runs once per page).
    private static let supportsCSSAnchor: Bool = {
      let probe = document.createElement("div")
      defer { probe.forgetIfDetached() }
      probe.style.setProperty("position-area", "block-end")
      probe.style.setProperty("anchor-name", "--dialog-sheet-probe")
      return !stringIsEmpty(probe.style.getPropertyValue("position-area"))
        && !stringIsEmpty(probe.style.getPropertyValue("anchor-name"))
    }()
    /// Ref-count of modal pane `DialogSheet` instances holding `inert` per element ID.
    private nonisolated(unsafe) static var inertRefCounts: [Int32: Int] = [:]
    /// The exact sibling elements this instance acquired `inert` on.
    private var acquiredInert: [DOM.Element] = []
    /// Observes a stable connected ancestor for subtree removals while a sheet
    /// is open so removing its host itself immediately releases background
    /// `inert` and clears surviving host/opener/stack state.
    private var hostDetachObserver: Int32 = -1
    private var observedAncestor: DOM.Element?
    /// Whether the click that opened the popover is still on its way up:
    /// that click is never one outside it.
    private var opening = false
    /// Generation counter for popover open turns so an older `setTimeout(0)`
    /// cannot clear `opening` during a subsequent `pop(...)`.
    private var popGeneration = 0
    /// Open `DialogSheet` instances ordered by most recent open/pop so only the
    /// topmost sheet handles Escape, Tab focus trapping, and arrow suppression.
    private nonisolated(unsafe) static var openStack: [DialogSheet] = []

    static var topmostOpenSheet: DOM.Element? {
      openStack.last(where: { $0.isOpen && $0.sheet.isConnected })?.sheet
    }

    private nonisolated(unsafe) static var listening = false
    private var placementQueued = false

    private static func pushOpen(_ instance: DialogSheet) {
      pruneDisconnectedOpenSheets()
      openStack.removeAll { $0.sheet.id == instance.sheet.id }
      openStack.append(instance)
    }

    private static func removeOpen(_ instance: DialogSheet) {
      pruneDisconnectedOpenSheets()
      openStack.removeAll { $0.sheet.id == instance.sheet.id }
    }

    private static func pruneDisconnectedOpenSheets() {
      var remaining: [DialogSheet] = []
      var detached: [DialogSheet] = []
      for inst in openStack {
        let hostDetached = inst.host != nil && (!inst.host!.isConnected || !inst.host!.contains(inst.moving))
        if inst.sheet.isConnected && inst.moving.isConnected && !hostDetached {
          remaining.append(inst)
        } else {
          detached.append(inst)
        }
      }
      openStack = remaining
      for inst in detached {
        inst.cleanupDetachedOpenState()
      }
    }

    private static func shouldSkipInert(_ el: DOM.Element) -> Bool {
      let tag = el.tagName
      return stringEquals(tag, "SCRIPT")
        || stringEquals(tag, "STYLE")
        || stringEquals(tag, "TEMPLATE")
    }

    private func stopObservingHost() {
      if hostDetachObserver >= 0, let observed = observedAncestor {
        observed.unobserveMutations(hostDetachObserver)
      }
      hostDetachObserver = -1
      observedAncestor = nil
    }

    private func observeUnexpectedDetachment() {
      stopObservingHost()
      guard moving.isConnected else { return }
      let ancestor: DOM.Element =
        document.body.contains(moving) ? document.body : document.documentElement
      observedAncestor = ancestor
      hostDetachObserver = ancestor.observeMutations(childList: true, subtree: true) { [self] in
        self.handleUnexpectedDetachmentIfNeeded()
      }
    }

    private func handleUnexpectedDetachmentIfNeeded() {
      let detached =
        !moving.isConnected
        || !sheet.isConnected
        || (host != nil && (!host!.isConnected || !host!.contains(moving)))
      guard detached else { return }
      cleanupDetachedOpenState()
    }

    /// Unified teardown when an open sheet or its host is unexpectedly detached
    /// from the document: releases background `inert`, disconnects observers,
    /// removes the stack entry, and clears surviving host and opener state.
    private func cleanupDetachedOpenState() {
      let wasActive =
        !acquiredInert.isEmpty
        || host != nil
        || opener != nil
        || anchor != nil
        || isOpen
        || Self.openStack.contains(where: { $0.sheet.id == sheet.id })
      popGeneration += 1
      closeGeneration += 1
      opening = false
      releaseBackgroundInert()
      clearCSSAnchor()
      Self.openStack.removeAll { $0.sheet.id == sheet.id }
      if let previousHost = host {
        previousHost.removeAttribute(data("sheet-covered"))
        host = nil
      }
      if let previousOpener = opener {
        previousOpener.setAttribute("aria-expanded", "false")
        opener = nil
      }
      anchor = nil
      followsOpener = false
      if sheet.isConnected || isOpen {
        SheetMotion.closeImmediately(sheet)
      }
      clearClosingGeometry()
      if wasActive {
        onClose?()
      }
    }

    /// Releases modal-pane `inert` ownership on an element being reparented
    /// inside an active sheet (such as an interactive tooltip or popover portal).
    static func releaseInert(on element: DOM.Element) {
      Self.inertRefCounts[element.id] = nil
      for sheet in Self.openStack {
        sheet.acquiredInert.removeAll { $0.id == element.id }
      }
      if element.hasAttribute(data("dialog-sheet-inert")) {
        element.removeAttribute("inert")
        element.removeAttribute(data("dialog-sheet-inert"))
      }
    }

    private static var fullscreenOrBodyContainer: DOM.Element {
      if let fullscreen = document.fullscreenElement, !stringEquals(fullscreen.tagName, "HTML") {
        return fullscreen
      }
      return document.body
    }

    /// Resolves the nearest enclosing active modal container—an open native
    /// `<dialog open>`, an open/opening `DialogSheet`'s `.dialog-sheet-content`,
    /// or the active `document.fullscreenElement`—falling back to `document.body`.
    static func activeModalContainer(for element: DOM.Element) -> DOM.Element {
      var current: DOM.Element? = element
      while let el = current {
        if stringEquals(el.tagName, "DIALOG"), el.hasAttribute("open") {
          return el
        }
        if el.classList.contains("dialog-sheet-content"),
          let sheet = el.closest(".dialog-sheet"),
          SheetMotion.isOpen(sheet)
        {
          return el
        }
        current = el.parentElement
      }
      return fullscreenOrBodyContainer
    }

    private func acquireBackgroundInert() {
      releaseBackgroundInert()
      let isPane = stringEquals(sheet.getAttribute(data("placement")) ?? "", "pane")
      let isModal = stringEquals(content?.getAttribute("aria-modal") ?? "", "true")
      guard isPane && isModal else { return }

      var current: DOM.Element? = moving
      while let node = current, let parent = node.parentElement {
        if node.id == document.body.id || parent.id == document.documentElement.id { break }
        for sibling in parent.querySelectorAll(":scope > *") {
          if sibling.id == node.id || Self.shouldSkipInert(sibling) { continue }
          if sibling.hasAttribute("inert") {
            // Only share ref-counting with elements already locked by `DialogSheet`;
            // never take ownership of externally inert elements.
            if Self.inertRefCounts[sibling.id] != nil {
              Self.inertRefCounts[sibling.id] = (Self.inertRefCounts[sibling.id] ?? 0) + 1
              acquiredInert.append(sibling)
            }
            continue
          }
          sibling.setAttribute("inert", "")
          sibling.setAttribute(data("dialog-sheet-inert"), "true")
          Self.inertRefCounts[sibling.id] = (Self.inertRefCounts[sibling.id] ?? 0) + 1
          acquiredInert.append(sibling)
        }
        current = parent
      }

      observeUnexpectedDetachment()
    }

    private func releaseBackgroundInert() {
      stopObservingHost()
      guard !acquiredInert.isEmpty else { return }
      let released = acquiredInert
      acquiredInert = []
      for el in released {
        let next = (Self.inertRefCounts[el.id] ?? 1) - 1
        if next <= 0 {
          Self.inertRefCounts[el.id] = nil
          if el.hasAttribute(data("dialog-sheet-inert")) {
            el.removeAttribute("inert")
            el.removeAttribute(data("dialog-sheet-inert"))
          }
        } else {
          Self.inertRefCounts[el.id] = next
        }
      }
    }

    /// Whether a sheet opened here opens as a popover: on a wide screen,
    /// past the tablet breakpoint (`minWidthBreakpointTablet`); a narrow one
    /// keeps the sheet (user, 2026-11-01).
    public static var popsOver: Bool { window.matchMedia("(min-width: 769px)") }

    /// Whether it is open as a popover.
    public var isPopover: Bool {
      guard isOpen, let _ = anchor else { return false }
      return true
    }

    /// The dialog of `view` (`.dialog-sheet-view`), moved to its host with
    /// `moving` (a component wrapping it), else alone; nil when it holds
    /// none.
    public init?(view: DOM.Element, moving: DOM.Element? = nil) {
      guard let sheet = view.querySelector(".dialog-sheet") else { return nil }
      self.view = view
      self.moving = moving ?? view
      self.sheet = sheet
      Self.listen()
      if let closeButton = sheet.querySelector(".dialog-sheet-close") {
        _ = closeButton.addEventListener(.click) { [self] event in
          guard self.isOpen else { return }
          event.stopPropagation()
          self.close(fromKeyboard: false)
        }
      }
      // Prevent unrelated single-key global shortcuts from firing while a
      // modal pane/viewport sheet owns keyboard focus.
      _ = sheet.addEventListener(.keydown) { [self] event in
        guard self.isOpen, !self.isPopover, !event.metaKey, !event.ctrlKey, !event.altKey else { return }
        let k = event.key
        if stringEquals(k, "Escape") || stringEquals(k, "Tab") { return }
        event.stopPropagation()
      }
    }

    // Only the open stack owns document events. A sheet removed from the
    // stack no longer has global listeners retaining it.
    private static func listen() {
      guard !listening else { return }
      listening = true
      _ = document.addEventListener(.click) { event in
        pruneDisconnectedOpenSheets()
        openStack.last?.click(event)
      }
      _ = document.addEventListener(.keydown) { event in
        pruneDisconnectedOpenSheets()
        openStack.last?.key(event)
      }
      _ = document.addEventListener("ellipsis-menu-opened") { _ in
        for sheet in openStack.reversed() { sheet.close(fromKeyboard: false) }
      }
      _ = document.addEventListener("search-menu-opened") { _ in
        for sheet in openStack.reversed() { sheet.close(fromKeyboard: false) }
      }
      _ = document.addEventListener("scroll", { event in
        guard !openStack.isEmpty, event.target?.closest(".dialog-sheet") == nil else { return }
        for sheet in openStack where sheet.isPopover && !sheet.cssAnchored {
          if sheet.followsOpener { sheet.schedulePlacement() }
          else { sheet.close(fromKeyboard: false) }
        }
      }, capture: true, passive: true)
      _ = window.addEventListener("resize", { _ in
        for sheet in openStack where sheet.isPopover && !sheet.cssAnchored {
          sheet.schedulePlacement()
        }
      }, capture: false, passive: true)
    }

    private func schedulePlacement() {
      guard !placementQueued else { return }
      placementQueued = true
      _ = window.requestAnimationFrame { [self] in
        placementQueued = false
        guard isPopover, !cssAnchored else { return }
        if followsOpener, let opener, let box = opener.getBoundingClientRect() {
          anchor = box
        }
        place()
      }
    }

    public var isOpen: Bool { SheetMotion.isOpen(sheet) }

    /// Its title (`.dialog-sheet-title`), its body (`.dialog-sheet-body`)
    /// and the dialog itself (`.dialog-sheet-content`).
    public var title: DOM.Element? { sheet.querySelector(".dialog-sheet-title") }
    public var body: DOM.Element? { sheet.querySelector(".dialog-sheet-body") }
    public var content: DOM.Element? { sheet.querySelector(".dialog-sheet-content") }

    /// Where a sheet opened from `element` goes: the nearest box around it
    /// marked `data-sheet-host`; nil for the screen.
    public static func host(of element: DOM.Element) -> DOM.Element? {
      element.closest("[data-sheet-host]")
    }

    /// Opens it over `host` (nil: the screen), from where the host had
    /// scrolled to, from `opener`, and puts the focus on its close button,
    /// its ring shown when it was opened from the keyboard. Open already, it
    /// moves.
    public func open(over host: DOM.Element?, opener: DOM.Element?, fromKeyboard: Bool = false) {
      closeGeneration += 1
      releaseBackgroundInert()
      clearClosingGeometry()
      if let previous = self.host {
        var same = false
        if let host { same = previous.id == host.id }
        if !same { previous.removeAttribute(data("sheet-covered")) }
      }
      self.host = host
      anchor = nil
      clearCSSAnchor()
      _ = sheet.style.removeProperty("left")
      _ = sheet.style.removeProperty("right")
      content?.setAttribute("aria-modal", "true")
      if let host {
        demoteFromTopLayer()
        if !moving.isConnected || !host.contains(moving) { host.appendChild(moving) }
        host.setAttribute(data("sheet-covered"), "true")
        sheet.setAttribute(data("placement"), "pane")
        sheet.style.setProperty("top", "\(Int(host.scrollTop))px")
      } else {
        let container = opener?.closest("dialog[open]") ?? Self.fullscreenOrBodyContainer
        if !moving.isConnected || moving.parentElement?.id != container.id { container.appendChild(moving) }
        sheet.setAttribute(data("placement"), "viewport")
        sheet.style.setProperty("top", "0px")
        promoteToTopLayer()
      }
      self.opener?.setAttribute("aria-expanded", "false")
      self.opener = opener
      opener?.setAttribute("aria-expanded", "true")
      if !isOpen { SheetMotion.open(sheet) }
      TooltipHydration.syncPortals(in: sheet)
      acquireBackgroundInert()
      if hostDetachObserver < 0 { observeUnexpectedDetachment() }
      Self.pushOpen(self)
      // Without a scroll: the panel slides in from above its host, and the
      // page would jump up to where it starts.
      sheet.querySelector(".dialog-sheet-close")?.focus(DOM.FocusOptions(preventScroll: true, focusVisible: fromKeyboard))
    }

    /// Opens it as a popover (user, 2026-11-01), over the page with no
    /// backdrop, beside `box` (what opened it, or the point it was opened
    /// at): below it where there is room, else above, its start edge at the
    /// box's start (its end in right-to-left text), kept inside the screen.
    /// `follows`: the box is `opener`'s, which it stays by as the page
    /// scrolls. The focus goes to its close button, as a sheet's does
    /// (only a click, a tap or a key opens one, user, 2026-11-01). Open
    /// already, it moves.
    public func pop(at box: DOM.Rect, opener: DOM.Element?, follows: Bool, fromKeyboard: Bool = false) {
      closeGeneration += 1
      releaseBackgroundInert()
      clearClosingGeometry()
      if let previous = host { previous.removeAttribute(data("sheet-covered")) }
      host = nil
      let container = opener?.closest("dialog[open]") ?? Self.fullscreenOrBodyContainer
      if !moving.isConnected || moving.parentElement?.id != container.id { container.appendChild(moving) }
      sheet.setAttribute(data("placement"), "popover")
      content?.setAttribute("aria-modal", "false")
      promoteToTopLayer()
      anchor = box
      followsOpener = follows
      clearCSSAnchor()
      if follows, let opener, Self.supportsCSSAnchor {
        let name = DialogSheetAnchor.name(for: sheet.id)
        let names = DialogSheetAnchor.updating(opener.style.getPropertyValue("anchor-name"), name: name, active: true)
        opener.style.setProperty("anchor-name", names)
        sheet.style.setProperty("position-anchor", name)
        anchoredOpener = opener
        cssAnchored = true
        sheet.setAttribute(data("anchored"), "true")
        _ = sheet.style.removeProperty("top")
        _ = sheet.style.removeProperty("left")
        _ = sheet.style.removeProperty("right")
      }
      popGeneration += 1
      let generation = popGeneration
      opening = true
      _ = window.setTimeout(0) { [self] in
        if self.popGeneration == generation {
          self.opening = false
        }
      }
      self.opener?.setAttribute("aria-expanded", "false")
      self.opener = opener
      opener?.setAttribute("aria-expanded", "true")
      if !isOpen { SheetMotion.open(sheet) }
      TooltipHydration.syncPortals(in: sheet)
      observeUnexpectedDetachment()
      Self.pushOpen(self)
      if !cssAnchored { place() }
      sheet.querySelector(".dialog-sheet-close")?.focus(
        DOM.FocusOptions(preventScroll: true, focusVisible: fromKeyboard))
    }

    private func clearCSSAnchor() {
      if let previous = anchoredOpener {
        let names = DialogSheetAnchor.updating(
          previous.style.getPropertyValue("anchor-name"), name: DialogSheetAnchor.name(for: sheet.id), active: false)
        if stringIsEmpty(names) {
          _ = previous.style.removeProperty("anchor-name")
        } else {
          previous.style.setProperty("anchor-name", names)
        }
        _ = sheet.style.removeProperty("position-anchor")
        anchoredOpener = nil
      }
      cssAnchored = false
      sheet.removeAttribute(data("anchored"))
    }

    /// Promotes a viewport/popover sheet into the browser top layer so it
    /// paints above fullscreen `ArtifactView` and modal `DialogView` layers.
    private func promoteToTopLayer() {
      sheet.setAttribute("popover", "manual")
      sheet.hidePopover()
      if !sheet.showPopover() {
        sheet.removeAttribute("popover")
      }
    }

    private func demoteFromTopLayer() {
      if sheet.hasAttribute("popover") {
        sheet.hidePopover()
        sheet.removeAttribute("popover")
      }
    }

    /// Places a popover again beside its box, as large as it now is (what
    /// it holds may have arrived since it opened).
    public func place() {
      if cssAnchored { return }
      guard let box = anchor, let panel = sheet.querySelector(".sheet-panel"),
        let size = panel.getBoundingClientRect()
      else { return }
      let gutter = 16.0
      let gap = 8.0
      let width = window.innerWidth
      let height = window.innerHeight
      let rightToLeft: Bool = {
        guard let opener else { return false }
        return stringEquals(window.getComputedStyle(opener).getPropertyValue("direction"), "rtl")
      }()
      var left = rightToLeft ? box.right - size.width : box.left
      left = Swift.max(gutter, Swift.min(left, width - size.width - gutter))
      var top = box.bottom + gap
      if top + size.height > height - gutter {
        let above = box.top - gap - size.height
        if above >= gutter {
          top = above
        } else {
          // Room on neither side: where there is more, kept on the screen.
          top = box.top > height - box.bottom ? gutter : Swift.max(gutter, height - gutter - size.height)
        }
      }
      sheet.style.setProperty("left", "\(Int(left))px")
      sheet.style.setProperty("right", "auto")
      sheet.style.setProperty("top", "\(Int(top))px")
    }

    private func pinClosingGeometry(_ rect: DOM.Rect) {
      sheet.style.setProperty("position", "fixed")
      sheet.style.setProperty("inset-inline-start", "auto")
      sheet.style.setProperty("left", stringJoin([doubleToString(rect.left), "px"], separator: ""))
      sheet.style.setProperty("right", "auto")
      sheet.style.setProperty("top", stringJoin([doubleToString(rect.top), "px"], separator: ""))
      sheet.style.setProperty("width", stringJoin([doubleToString(rect.width), "px"], separator: ""))
      sheet.style.setProperty("height", stringJoin([doubleToString(rect.height), "px"], separator: ""))
    }

    private func clearClosingGeometry() {
      _ = sheet.style.removeProperty("position")
      _ = sheet.style.removeProperty("inset-inline-start")
      _ = sheet.style.removeProperty("width")
      _ = sheet.style.removeProperty("height")
      if !isOpen {
        _ = sheet.style.removeProperty("left")
        _ = sheet.style.removeProperty("right")
        _ = sheet.style.removeProperty("top")
      }
    }

    /// What opened it has the focus again; its focus ring shows only when
    /// it was closed from the keyboard.
    public func close(fromKeyboard: Bool) {
      popGeneration += 1
      closeGeneration += 1
      let generation = closeGeneration
      opening = false
      let wasOpen = isOpen
      let closingHost = host
      let previousOpener = opener
      let needsBodyTransfer = !moving.isConnected || moving.parentElement?.id != document.body.id
      let closingRect: DOM.Rect? = {
        guard wasOpen, needsBodyTransfer, moving.isConnected else { return nil }
        return sheet.getBoundingClientRect()
      }()
      TooltipHydration.dismissAll(in: sheet)
      releaseBackgroundInert()
      Self.removeOpen(self)
      closingHost?.removeAttribute(data("sheet-covered"))
      host = nil
      previousOpener?.setAttribute("aria-expanded", "false")
      // A popover the focus never entered leaves it where it is.
      var refocuses = true
      if let _ = anchor {
        refocuses = false
        if let active = document.activeElement, let inside = active.closest(".dialog-sheet"), inside.id == sheet.id {
          refocuses = true
        }
      }
      if refocuses { previousOpener?.focus(DOM.FocusOptions(preventScroll: true, focusVisible: fromKeyboard)) }
      opener = nil
      anchor = nil
      followsOpener = false
      clearCSSAnchor()

      // Transfer ownership back to `document.body` synchronously before
      // `onClose?()` or the caller can clear a transient host
      // (`host.setInnerHTML("")`), preventing `loader.js` from forgetting the
      // singleton sheet's DOM handles before the close transition completes.
      var canAnimateClose = wasOpen
      if needsBodyTransfer {
        let hadPopover = sheet.hasAttribute("popover")
        if let rect = closingRect, rect.width > 0, rect.height > 0 {
          pinClosingGeometry(rect)
          document.body.appendChild(moving)
          if hadPopover {
            if !sheet.showPopover() {
              sheet.removeAttribute("popover")
            }
          }
          // Commit the pre-close frame in `document.body` so the closing
          // transition slides and fades smoothly from the host's screen rect.
          _ = sheet.getBoundingClientRect()
        } else {
          document.body.appendChild(moving)
          canAnimateClose = false
        }
      }

      if canAnimateClose {
        SheetMotion.close(sheet) { [self] in
          guard self.closeGeneration == generation, !self.isOpen else { return }
          self.clearClosingGeometry()
        }
      } else {
        SheetMotion.closeImmediately(sheet)
        clearClosingGeometry()
      }
      onClose?()
    }

    private func click(_ event: Event) {
      guard isOpen, let target = event.target else { return }
      // A popover closes on a click outside it and what opened it.
      guard let inside = target.closest(".dialog-sheet") else {
        if isPopover, !opening {
          if let opener, opener.contains(target) { return }
          close(fromKeyboard: false)
        }
        return
      }
      guard inside.id == sheet.id else { return }
      if let _ = target.closest(".dialog-sheet-close") {
        close(fromKeyboard: false)
      } else if target.classList.contains("sheet-backdrop") {
        close(fromKeyboard: false)
      }
    }

    /// Whether this sheet is currently the topmost keyboard owner: no newer
    /// `DialogSheet`, non-enclosing modal native `<dialog>`, or nested
    /// fill-window `ArtifactView` sits above it.
    private func ownsKeyboard() -> Bool {
      Self.pruneDisconnectedOpenSheets()
      guard isOpen, sheet.isConnected else { return false }
      Self.openStack.removeAll { !$0.isOpen || !$0.sheet.isConnected }
      if let topmost = Self.openStack.last, topmost.sheet.id != sheet.id {
        return false
      }
      for dialog in document.querySelectorAll("dialog:modal") {
        if !dialog.contains(moving) { return false }
      }
      for viewer in document.querySelectorAll(".artifact-view[data-fills-window='true']") {
        if moving.contains(viewer) { return false }
      }
      return true
    }

    private func key(_ event: Event) {
      guard isOpen else { return }
      let key = event.key
      if stringEquals(key, "Escape") {
        guard !event.defaultPrevented, ownsKeyboard() else { return }
        event.preventDefault()
        event.stopPropagation()
        close(fromKeyboard: true)
      } else if stringEquals(key, "Tab") {
        // A popover holds nothing modal: Tab moves on.
        guard !isPopover, !event.defaultPrevented, ownsKeyboard() else { return }
        trapTab(event)
      } else if stringEquals(key, "ArrowLeft") || stringEquals(key, "ArrowRight") {
        // A reader under it pages on these.
        guard ownsKeyboard() else { return }
        event.stopPropagation()
      }
    }

    /// Tab stays in the dialog while it is open, coming round at either end.
    private func trapTab(_ event: Event) {
      guard let content else { return }
      let focusable = TabFocus.stops(in: content).filter { el in
        if let covered = el.closest("[data-sheet-covered='true']"), content.contains(covered),
          el.closest(".dialog-sheet")?.id == sheet.id
        {
          return false
        }
        return true
      }
      guard !focusable.isEmpty else {
        event.preventDefault()
        return
      }
      let first = focusable[0]
      let last = focusable[focusable.count - 1]
      guard let active = document.activeElement,
        let inside = active.closest(".dialog-sheet-content"), inside.id == content.id else {
        event.preventDefault()
        focusInside(event.shiftKey ? last : first)
        return
      }
      if event.shiftKey {
        if active.id == first.id {
          event.preventDefault()
          focusInside(last)
        }
      } else if active.id == last.id {
        event.preventDefault()
        focusInside(first)
      }
    }

    /// `element` focused from the keyboard, its ring shown, and brought into
    /// view in the dialog's body alone (`ScrollPort.reveal`): a focus that
    /// scrolls its own way scrolls every box around the dialog too, the
    /// pane and the page under it among them (user, 2026-11-05).
    private func focusInside(_ element: DOM.Element) {
      element.focus(DOM.FocusOptions(preventScroll: true, focusVisible: true))
      if let body { ScrollPort.reveal(element, in: body) }
    }
  }
#endif
