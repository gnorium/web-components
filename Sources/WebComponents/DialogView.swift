  import CSSBuilder
  import DesignTokens
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebTypes

  /// A Dialog is a container that is overlaid on a web page or app in order to present necessary information and tasks.
  public struct DialogView: HTMLContent {
    let open: Bool
    let title: String
    let titleID: String?
    let subtitle: String?
    let hideTitle: Bool
    let hideHeader: Bool
    let useCloseButton: Bool
    let closeButtonLabel: String
    let primaryAction: PrimaryAction?
    let defaultAction: DefaultAction?
    let stackedActions: Bool
    let headerContent: [DOM.Node]
    let bodyContent: [DOM.Node]
    let footerContent: [DOM.Node]
    let footerTextContent: [DOM.Node]
    let `class`: String

    public struct PrimaryAction {
      let label: String
      let color: ActionColor
      let disabled: Bool
      /// The mark of its verb, before its label, as the button that opened
      /// the dialog wears it.
      let icon: DOM.Node?

      /// Apple HIG color for the dialog action
      public enum ActionColor: String, Sendable {
        case blue
        case red

        // Legacy aliases
        public static let progressive = ActionColor.blue
        public static let destructive = ActionColor.red
      }
      
      public init(label: String, color: ActionColor = .blue, disabled: Bool = false, icon: DOM.Node? = nil) {
        self.label = label
        self.color = color
        self.disabled = disabled
        self.icon = icon
      }

      /// Legacy init
      public init(label: String, type: ActionColor, disabled: Bool = false) {
        self.label = label
        self.color = type
        self.disabled = disabled
        self.icon = nil
      }
    }

    public struct DefaultAction: Sendable {
      let label: String
      let disabled: Bool
      /// Wears the x before its label: a Cancel (user, 2026-10-21).
      let cancels: Bool

      public init(label: String, disabled: Bool = false) {
        self.label = label
        self.disabled = disabled
        self.cancels = false
      }

      private init(cancels: Bool) {
        self.label = "Cancel"
        self.disabled = false
        self.cancels = cancels
      }

      /// The dialog's Cancel: the x beside its label, at the label's line,
      /// in the button's own colors.
      public static var cancel: DefaultAction { DefaultAction(cancels: true) }
    }

    public init(
      open: Bool = false,
      title: String,
      titleID: String? = nil,
      subtitle: String? = nil,
      hideTitle: Bool = false,
      hideHeader: Bool = false,
      useCloseButton: Bool = false,
      closeButtonLabel: String = "Close",
      primaryAction: PrimaryAction? = nil,
      defaultAction: DefaultAction? = nil,
      stackedActions: Bool = false,
      class: String = "",
      @HTMLBuilder header: () -> [DOM.Node] = { [] },
      @HTMLBuilder body: () -> [DOM.Node],
      @HTMLBuilder footer: () -> [DOM.Node] = { [] },
      @HTMLBuilder footerText: () -> [DOM.Node] = { [] }
    ) {
      self.open = open
      self.title = title
      self.titleID = titleID
      self.subtitle = subtitle
      self.hideTitle = hideTitle
      self.hideHeader = hideHeader
      self.useCloseButton = useCloseButton
      self.closeButtonLabel = closeButtonLabel
      self.primaryAction = primaryAction
      self.defaultAction = defaultAction
      self.stackedActions = stackedActions
      self.`class` = `class`
      self.headerContent = header()
      self.bodyContent = body()
      self.footerContent = footer()
      self.footerTextContent = footerText()
    }

    public func build() -> DOM.Node {
      let hasCustomHeader = !headerContent.isEmpty
      let hasCustomFooter = !footerContent.isEmpty
      let hasFooterText = !footerTextContent.isEmpty
      let hasActions = primaryAction != nil || defaultAction != nil

      // Default header (when no custom header provided)
      let defaultHeader: DOM.Node = div {
        div {
          div {
            let heading = h2 { title }
              .class("dialog-header-title")
              .data("hidden", hideTitle)
            if let titleID { heading.id(titleID) } else { heading }

            if let subtitleText = subtitle {
              p { subtitleText }
                .class("dialog-header-subtitle")
            }
          }
          .class("dialog-header-text")

          if useCloseButton {
            CloseButtonView(
              ariaLabel: closeButtonLabel,
              class: "dialog-close-button"
            )
          }
        }
        .class("dialog-header-title-group")
      }
      .class("dialog-header")
      .data("default", !hasCustomHeader)

      // Default footer (when no custom footer provided)
      let defaultFooter: DOM.Node = div {
        if hasFooterText {
          div { footerTextContent }
            .class("dialog-footer-text")
        }

        if hasActions {
          div {
            // Default action button (comes second visually, but first in DOM for stacked)
            if let defAction = defaultAction {
              div {
                if defAction.cancels {
                  ButtonView(
                    label: defAction.label,
                    icon: IconView(icon: { s in XIconView(size: s) }, size: ButtonView.ButtonSize.large.labelIconSize),
                    buttonColor: .gray,
                    weight: .subtle, size: .large,
                    disabled: defAction.disabled
                  )
                } else {
                  ButtonView(
                    label: defAction.label,
                    buttonColor: .gray,
                    weight: .subtle, size: .large,
                    disabled: defAction.disabled
                  )
                }
              }
              .class("dialog-default-button")
            }

            // Primary action button (comes first visually, but second in DOM for stacked)
            if let primAction = primaryAction {
              let buttonColor: ButtonView.ButtonColor = switch primAction.color {
              case .blue: .blue
              case .red: .red
              }
              div {
                if let icon = primAction.icon {
                  ButtonView(
                    label: primAction.label,
                    icon: icon,
                    buttonColor: buttonColor,
                    weight: .solid, size: .large,
                    disabled: primAction.disabled
                  )
                } else {
                  ButtonView(
                    label: primAction.label,
                    buttonColor: buttonColor,
                    weight: .solid, size: .large,
                    disabled: primAction.disabled
                  )
                }
              }
              .class("dialog-primary-button")
            }
          }
          .class("dialog-footer-actions")
          .data("stacked", stackedActions)
          .wrapToStackView()
        }
      }
      .class("dialog-footer")
      .data("default", !hasCustomFooter)
      .data("has-footer-text", hasFooterText)

      // A native dialog, opened modally (`DialogView.showModal` on the
      // client): the top layer holds it over everything on the page,
      // whatever the z-index or stacking context it is drawn in (a sticky
      // sidebar or navbar, an accordion raised around it), its backdrop the
      // scrim and the page behind inert. It is the shell's frame, without
      // padding: a press on it and not on what it holds is on the backdrop.
      var dialogElement = dialog {
        div {
          // Header
          if !hideHeader {
            if hasCustomHeader {
              headerContent
            } else {
              defaultHeader
            }
          }

          // Body
          div { bodyContent }
            .class("dialog-body")

          // Footer
          if hasCustomFooter {
            footerContent
          } else if hasFooterText || hasActions {
            defaultFooter
          }
        }
        .class("dialog-shell")
      }
      .open(open)
      .class(stringIsEmpty(`class`) ? "dialog-view" : stringJoin(["dialog-view ", `class`], separator: ""))
      if let titleID {
        dialogElement = dialogElement.ariaLabelledby(titleID)
      } else {
        dialogElement = dialogElement.ariaLabel(title)
      }
      return dialogElement
      .style {
        // Centered in the screen (the platform's own auto margins, which the
        // page's reset zeroes), 16 from every edge at most.
        selector("&") {
          margin(.auto)
          padding(0)
          border(.none)
          backgroundColor(backgroundColorTransparent)
          color(colorBase)
          maxWidth(calc(perc(100) - spacing32))
          maxHeight(calc(perc(100) - spacing32))
          overflow(.visible)
        }
        selector("&[open]") {
          display(.flex)
          flexDirection(.column)
        }
        selector("&::backdrop") {
          backgroundColor(backgroundColorBackdropDark)
          backdropFilter(blur(px(16)))
          webkitBackdropFilter(blur(px(16)))
        }
        descendant(".dialog-shell") {
          position(.relative)
          display(.flex)
          flexDirection(.column)
          CSS.Property("width", "min(calc(100dvw - 60px), 900px)")
          maxWidth(perc(100))
          minHeight(0)
          backgroundColor(backgroundColorBase)
          borderRadius(borderRadiusBase)
          overflow(.hidden)
          containerType(.inlineSize)
        }
        descendant(".dialog-header-title") {
          fontFamily(typographyFontSans)
          fontSize(fontSizeLarge18)
          fontWeight(fontWeightSemiBold)
          lineHeight(lineHeightSmall22)
          color(colorBase)
          margin(0)
          wordWrap(.breakWord)
        }
        descendant(".dialog-header-title[data-hidden='true']") {
          position(.absolute)
          width(px(1))
          height(px(1))
          margin(px(-1))
          padding(0)
          overflow(.hidden)
          clip(rect(0, 0, 0, 0))
          whiteSpace(.nowrap)
          borderWidth(0)
        }
        descendant(".dialog-header-subtitle") {
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          fontWeight(fontWeightNormal)
          lineHeight(lineHeightSmall22)
          color(colorSubtle)
          margin(0)
          wordWrap(.breakWord)
        }
        descendant(".dialog-header-text") {
          display(.flex)
          flexDirection(.column)
          gap(spacing4)
          flex(1)
          minWidth(0)
        }
        descendant(".dialog-close-button") {
          flexShrink(0)
        }
        descendant(".dialog-header-title-group") {
          display(.flex)
          alignItems(.center)
          gap(spacing16)
          minWidth(0)
        }
        descendant(".dialog-header[data-default='true']") {
          display(.flex)
          flexDirection(.column)
          gap(spacing4)
          // 16px on every outer edge, shared by header, body and footer so
          // their text lines up; 8px from the title to its text, 16px from
          // the text to the buttons; no dividers between them.
          padding(spacing16, spacing16, px(0))
        }
        descendant(".dialog-footer-text") {
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightSmall22)
          color(colorSubtle)
          margin(0)
        }
        descendant(".dialog-footer-actions") {
          display(.flex)
          gap(spacing12)
          width(perc(100))
          minWidth(0)
        }
        descendant(".dialog-footer-actions[data-stacked='true']") {
          flexDirection(.columnReverse)
          alignItems(.stretch)
        }
        descendant(".dialog-footer-actions[data-stacked='false']") {
          flexDirection(.rowReverse)
          flexWrap(.wrap)
          alignItems(.center)
          justifyContent(.flexStart)
        }
        descendant(".dialog-footer-actions[data-wrap-stacked='true']") {
          flexDirection(.columnReverse)
          alignItems(.stretch)
        }
        selector(
          "& .dialog-footer-actions[data-stacked='true'] .button-view",
          "& .dialog-footer-actions[data-wrap-stacked='true'] .button-view"
        ) {
          width(perc(100))
        }
        descendant(".dialog-footer[data-default='true']") {
          display(.flex)
          flexDirection(.column)
          gap(spacing12)
          padding(px(0), spacing16, spacing16)
        }
        descendant(".dialog-footer[data-default='true'][data-has-footer-text='false']") {
          flexDirection(.row)
          alignItems(.center)
          justifyContent(.flexEnd)
        }
        container(maxWidth(px(420))) {
          descendant(".dialog-footer[data-default='true'][data-has-footer-text='false']") {
            flexDirection(.column)
            alignItems(.stretch)
          }
          descendant(".dialog-footer-actions[data-stacked='false']") {
            flexDirection(.columnReverse)
            alignItems(.stretch)
          }
          descendant(".dialog-footer-actions .button-view") {
            width(perc(100))
            whiteSpace(.normal)
            height(.auto)
          }
        }
        descendant(".dialog-body") {
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightMedium26)
          color(colorBase)
          padding(spacing8, spacing16, spacing16)
          overflowY(.auto)
          flex(1)
          minHeight(0)
        }
        // With no header above it (a confirmation's sentence alone), 16
        // above the text as under it and under the buttons (user,
        // 2026-11-06: "make gap uniform top and bottom and middle").
        descendant(".dialog-shell > .dialog-body:first-child") {
          paddingBlockStart(spacing16)
        }
      }
      .style(prefix: false) {
        // The page behind a modal holds still.
        selector("body:has(.dialog-view:modal)") {
          overflow(.hidden)
        }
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

  /// Opening and closing a `DialogView` (`.dialog-view`, a `<dialog>`).
  extension DialogView {
    /// Opens `dialog` as a modal (`showModal()`): the top layer holds it
    /// over everything on the page, whatever the z-index or stacking context
    /// it was drawn in, its backdrop the scrim and the rest of the page inert
    /// (no focus, click or scroll). Escape, its close button or a press on
    /// the backdrop close it. However it closes, `opener` (what opened it)
    /// has the focus again: the platform gives it back only to what had it,
    /// and Safari never focuses a clicked button.
    public static func showModal(_ dialog: DOM.Element, opener: DOM.Element? = nil) {
      if DialogHydration.instance == nil { DialogHydration.instance = DialogHydration() }
      DialogHydration.instance?.instance(of: dialog)?.open(opener: opener)
    }

    /// Closes `dialog` (`close()`, firing `close`).
    public static func close(_ dialog: DOM.Element) {
      (dialog as? HTML.HTMLDialogElement)?.close()
    }
  }

  public class DialogHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: DialogHydration?
    private var instances: [Int32: DialogInstance] = [:]

    public init() {
      hydrateAllDialogs()
      hydrateTriggers()
    }

    public static func hydrateIfPresent() {
      if let instance {
        instance.hydrateAllDialogs()
        instance.hydrateTriggers()
      } else if document.querySelector(".dialog-view") != nil {
        instance = DialogHydration()
      }
    }

    public static func hydrateNew() { hydrateIfPresent() }

    /// The bound dialog `dialog` is, binding those drawn or reinserted since.
    fileprivate func instance(of dialog: DOM.Element) -> DialogInstance? {
      let id = dialog.id
      guard id >= 0 else { return nil }
      if let existing = instances[id] {
        if existing.dialog.isConnected { return existing }
        existing.dispose()
        instances[id] = nil
      }
      hydrateAllDialogs()
      if let hydrated = instances[id] { return hydrated }
      guard dialog.isConnected else { return nil }
      dialog.dataset["dialogHydrated"] = "true"
      let created = DialogInstance(dialog: dialog)
      instances[id] = created
      return created
    }

    private func hydrateAllDialogs() {
      var staleIDs: [Int32] = []
      for (id, inst) in instances where !inst.dialog.isConnected {
        staleIDs.append(id)
      }
      for id in staleIDs {
        if let inst = instances.removeValue(forKey: id) {
          inst.dispose()
        }
      }

      let allDialogs = document.querySelectorAll(".dialog-view")

      for dialog in allDialogs {
        let id = dialog.id
        guard id >= 0 else { continue }
        if instances[id] != nil { continue }
        dialog.dataset["dialogHydrated"] = "true"
        instances[id] = DialogInstance(dialog: dialog)
      }
    }

    private func hydrateTriggers() {
      let triggers = document.querySelectorAll("[data-dialog-trigger]")

      for trigger in triggers {
        if stringEquals(trigger.dataset["dialogTriggerHydrated"] ?? "", "true") { continue }
        trigger.dataset["dialogTriggerHydrated"] = "true"
        let openFrom: @Sendable (DOM.Element) -> Void = { [self] targetElement in
          guard let dialogIDStr = targetElement.dataset["dialogTrigger"],
            !stringIsEmpty(dialogIDStr),
            let dialog = document.getElementById(dialogIDStr),
            let instance = self.instance(of: dialog)
          else {
            return
          }
          instance.open(opener: targetElement)
        }
        _ = trigger.addEventListener(.click) { event in
          // A link inside a card trigger navigates to its target rather than
          // opening the enclosing dialog.
          if let link = event.target?.closest("a[href]"), link.id != trigger.id { return }
          // Find the closest element with the data attribute (in case click target is a child span/icon)
          guard let targetElement = event.target?.closest("[data-dialog-trigger]") else { return }
          openFrom(targetElement)
        }
        if !stringEquals(trigger.tagName, "BUTTON") && !stringEquals(trigger.tagName, "A") {
          _ = trigger.addEventListener(.keydown) { event in
            guard event.target?.id == trigger.id else { return }
            let key = event.key
            guard stringEquals(key, "Enter") || stringEquals(key, " ") else { return }
            event.preventDefault()
            openFrom(trigger)
          }
        }
      }
    }
  }

  private class DialogInstance: @unchecked Sendable {
    let dialog: DOM.Element
    /// What opened it, which has the focus again when it closes.
    private var opener: DOM.Element?
    /// Stable reactors host id of `opener` (when opened from a reaction
    /// count button), used to resolve a replacement opener if the original
    /// chip was swapped while the dialog was open.
    private var openerHostID: String = ""
    /// Whether the press a click ends began on the backdrop: a drag from
    /// inside the dialog that ends outside it (an image panned) closes
    /// nothing.
    private var pressedOnBackdrop = false
    private var closeButtonEl: DOM.Element?
    private var closeButtonListener: Int32 = -1
    private var pointerDownListener: Int32 = -1
    private var dialogClickListener: Int32 = -1
    private var closeListener: Int32 = -1
    private var primaryButtonEl: DOM.Element?
    private var primaryButtonListener: Int32 = -1
    private var defaultButtonEl: DOM.Element?
    private var defaultButtonListener: Int32 = -1

    init(dialog: DOM.Element) {
      self.dialog = dialog
      bindEvents()
      // Drawn open (`DialogView(open: true)`): shown as every dialog is, a
      // modal.
      if dialog.hasAttribute("open"), let modal = dialog as? HTML.HTMLDialogElement {
        modal.close()
        modal.showModal()
        if let actions = dialog.querySelector(".dialog-footer-actions[data-wrap-stacked]") {
          WrapToStackHydration.remeasure(actions)
        }
      }
    }

    private func bindEvents() {
      if let closeButton = dialog.querySelector(".dialog-close-button") {
        closeButtonEl = closeButton
        closeButtonListener = closeButton.addEventListener(.click) { [self] event in
          event.stopPropagation()
          self.close()
        }
      }

      // A press on the backdrop (`::backdrop`) is the dialog's own, never
      // on what it holds: the dialog is the shell's frame, without padding.
      pointerDownListener = dialog.addEventListener(.pointerdown) { [self] event in
        self.pressedOnBackdrop = event.target?.id == self.dialog.id
      }
      dialogClickListener = dialog.addEventListener(.click) { [self] event in
        guard self.pressedOnBackdrop, event.target?.id == self.dialog.id else { return }
        self.close()
      }

      // However it closes (Escape, its close button, the backdrop, the page),
      // what opened it has the focus again. If the original opener was
      // detached (e.g. a reaction chip swapped or removed while the reactors
      // dialog was open), resolve the current matching host button or fall
      // back to the enclosing reaction picker trigger.
      closeListener = dialog.addEventListener(.close) { [self] _ in
        // A queued close can arrive after showModal has set a new opener.
        guard !self.dialog.hasAttribute("open") else { return }
        self.pressedOnBackdrop = false
        let opener = self.opener
        let hostID = self.openerHostID
        self.opener = nil
        self.openerHostID = ""
        guard opener != nil || !stringIsEmpty(hostID) else { return }
        if let opener, opener.isConnected {
          opener.focus(DOM.FocusOptions(preventScroll: true))
          return
        }
        let reactionsView = self.dialog.closest(".reactions-view")
        if !stringIsEmpty(hostID) {
          let selector = stringJoin(
            ["[data-reactors-host=\"", cssEscapeString(hostID), "\"]"],
            separator: "")
          if let replacement = (reactionsView?.querySelector(selector) ?? document.querySelector(selector)),
            replacement.isConnected
          {
            replacement.focus(DOM.FocusOptions(preventScroll: true))
            return
          }
        }
        if let reactionsView {
          if let trigger = reactionsView.querySelector(".reaction-picker-trigger:not([disabled])"),
            trigger.isConnected
          {
            trigger.focus(DOM.FocusOptions(preventScroll: true))
            return
          }
          if let fallback = reactionsView.querySelector(
            ".reactions-count-button:not([disabled]), .reactions-actions-trigger:not([disabled]), .reactions-when:not([disabled])"
          ), fallback.isConnected {
            fallback.focus(DOM.FocusOptions(preventScroll: true))
          }
        }
      }

      if let primaryButton = dialog.querySelector(".dialog-primary-button button")
        ?? dialog.querySelector(".dialog-primary-button")
      {
        primaryButtonEl = primaryButton
        primaryButtonListener = primaryButton.addEventListener(.click) { [self] event in
          guard !primaryButton.hasAttribute("disabled"),
            !stringEquals(primaryButton.getAttribute("aria-disabled") ?? "", "true")
          else { return }
          event.stopPropagation()
          let customEvent = CustomEvent(type: "dialog-primary", detail: "")
          self.dialog.dispatchEvent(customEvent)
        }
      }

      if let defaultButton = dialog.querySelector(".dialog-default-button button")
        ?? dialog.querySelector(".dialog-default-button")
      {
        defaultButtonEl = defaultButton
        defaultButtonListener = defaultButton.addEventListener(.click) { [self] event in
          guard !defaultButton.hasAttribute("disabled"),
            !stringEquals(defaultButton.getAttribute("aria-disabled") ?? "", "true")
          else { return }
          event.stopPropagation()
          let customEvent = CustomEvent(type: "dialog-default", detail: "")
          self.dialog.dispatchEvent(customEvent)
        }
      }
    }

    func dispose() {
      if closeButtonListener >= 0, let closeButtonEl {
        closeButtonEl.removeEventListener(.click, closeButtonListener)
        closeButtonListener = -1
      }
      closeButtonEl = nil
      if pointerDownListener >= 0 {
        dialog.removeEventListener(.pointerdown, pointerDownListener)
        pointerDownListener = -1
      }
      if dialogClickListener >= 0 {
        dialog.removeEventListener(.click, dialogClickListener)
        dialogClickListener = -1
      }
      if closeListener >= 0 {
        dialog.removeEventListener(.close, closeListener)
        closeListener = -1
      }
      if primaryButtonListener >= 0, let primaryButtonEl {
        primaryButtonEl.removeEventListener(.click, primaryButtonListener)
        primaryButtonListener = -1
      }
      primaryButtonEl = nil
      if defaultButtonListener >= 0, let defaultButtonEl {
        defaultButtonEl.removeEventListener(.click, defaultButtonListener)
        defaultButtonListener = -1
      }
      defaultButtonEl = nil
      opener = nil
      openerHostID = ""
      pressedOnBackdrop = false
      dialog.removeAttribute("data-dialog-hydrated")
    }

    private func close() {
      (dialog as? HTML.HTMLDialogElement)?.close()
    }

    /// Opens it as a modal from `opener`; open already, it stays as it is.
    func open(opener: DOM.Element?) {
      guard !dialog.hasAttribute("open"), let modal = dialog as? HTML.HTMLDialogElement else { return }
      self.opener = opener
      self.openerHostID = opener?.getAttribute("data-reactors-host") ?? ""
      modal.showModal()
      if let actions = dialog.querySelector(".dialog-footer-actions[data-wrap-stacked]") {
        WrapToStackHydration.remeasure(actions)
      }
    }
  }
#endif
