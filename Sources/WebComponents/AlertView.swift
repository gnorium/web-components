#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import Foundation
  import HTMLBuilder
  import EmbeddedSwiftUtilities
  import WebTypes

  public struct AlertView: HTMLContent {
    let alertColor: AlertColor
    let inline: Bool
    /// A mark in place of the status icon, where one is given.
    let mark: DOM.Node?
    let animatesIn: Bool
    let allowUserDismiss: Bool
    let dismissButtonLabel: String
    let autoDismiss: AutoDismiss
    let clearQueryParam: String?
    let content: [DOM.Node]
    let `class`: String

    /// Apple HIG color for the alert
    public enum AlertColor: String, Sendable {
      case gray
      case blue
      case magenta
      case orange
      case red
      case green

      // Legacy aliases
      public static let notice = AlertColor.gray
      public static let warning = AlertColor.orange
      public static let error = AlertColor.red
      public static let success = AlertColor.green
    }
    
    public enum AutoDismiss: Sendable {
      case disabled
      case `default`  // 10000ms
      case custom(Int)  // milliseconds
    }

    /// Legacy init
    public init(
      type: AlertColor,
      inline: Bool = false,
      animatesIn: Bool = false,
      allowUserDismiss: Bool = false,
      dismissButtonLabel: String = "Close",
      autoDismiss: AutoDismiss = .disabled,
      clearQueryParam: String? = nil,
      class: String = "",
      @HTMLBuilder content: () -> [DOM.Node]
    ) {
      self.alertColor = type
      self.inline = inline
      self.mark = nil
      self.animatesIn = animatesIn
      self.allowUserDismiss = allowUserDismiss
      self.dismissButtonLabel = dismissButtonLabel
      self.autoDismiss = autoDismiss
      self.clearQueryParam = clearQueryParam
      self.content = content()
      self.`class` = `class`
    }

    public init(
      color: AlertColor = .gray,
      inline: Bool = false,
      mark: DOM.Node? = nil,
      animatesIn: Bool = false,
      allowUserDismiss: Bool = false,
      dismissButtonLabel: String = "Close",
      autoDismiss: AutoDismiss = .disabled,
      clearQueryParam: String? = nil,
      class: String = "",
      @HTMLBuilder content: () -> [DOM.Node]
    ) {
      self.mark = mark
      self.alertColor = color
      self.inline = inline
      self.animatesIn = animatesIn
      self.allowUserDismiss = allowUserDismiss
      self.dismissButtonLabel = dismissButtonLabel
      self.autoDismiss = autoDismiss
      self.clearQueryParam = clearQueryParam
      self.content = content()
      self.`class` = `class`
    }

    /// Registers the component stylesheet when client code may create alerts on
    /// a page that has no server-rendered `AlertView` instance.
    public static func preloadStyleSheet() {
      _ = AlertView(color: .gray, inline: true) { [] }.build()
    }

    public func build() -> DOM.Node {
      // The color gives the icon (blue: info, orange: warning, red: error,
      // green: success), never the other way: a failure is a red alert.
      let displayIcon: StatusIconView.Status = {
        switch alertColor {
        case .gray, .blue, .magenta:
          return .info
        case .orange:
          return .warning
        case .red:
          return .error
        case .green:
          return .success
        }
      }()

      let ariaLive: String = {
        switch alertColor {
        case .red: return "assertive"
        default: return "polite"
        }
      }()

      let role: String? = alertColor == .red ? "alert" : nil

      let autoDismissValue: Int? = {
        switch autoDismiss {
        case .disabled:
          return nil
        case .default:
          // Red and blue both persist: red because it needs a person, blue
          // because the condition it reports—a dropped stream, a stalled
          // worker—outlives any 10s timeout. Vanishing while the run is still
          // stopped is worse than not appearing at all.
          return alertColor == .red || alertColor == .blue || alertColor == .magenta ? nil : 10000
        case .custom(let ms):
          return alertColor == .red || alertColor == .blue || alertColor == .magenta ? nil : ms
        }
      }()

      let alertClasses: String = {
        let base = "alert-view alert-\(alertColor.rawValue)"
        let inlinePart = inline ? " alert-inline" : ""
        // Opens as an AlertAPI alert does, once hydrated (AlertAPI.open);
        // until then it waits closed, but only where script runs.
        let motionPart = animatesIn ? " alert-motion alert-motion-pending" : ""
        let classPart = stringIsEmpty(`class`) ? "" : " \(`class`)"
        return "\(base)\(inlinePart)\(motionPart)\(classPart)"
      }()

      var alert = div {
        // The panel AlertAPI opens and closes. A static alert lays it out as
        // if it weren't there (`display: contents`).
        div {
          span {
            // The alert's mark, not a word of its message: as large as the
            // close button's × across from it.
            // A state rather than a verdict (a session waiting or running)
            // shows its own mark: the ring, the rotating sector.
            if let mark { mark } else { StatusIconView(displayIcon, size: lineHeightSmall22) }
          }
          .class("alert-icon")
          .ariaHidden(true)
          .data("color", alertColor.rawValue)
          .style {
            // A line high, so the mark stands level with the content's first
            // line whatever the content wraps to (user, 2026-10-17).
            selector("&") {
              display(.flex)
              alignItems(.center)
              justifyContent(.center)
              height(lineHeightSmall22)
              flexShrink(0)
              // A caller's mark sized with the icon token fills the line.
              customProperty("--size-icon-small", lineHeightSmall22.value)
            }
            selector("& svg") {
              display(.block)
              flexShrink(0)
            }
            // Every case of AlertColor, or the missing one silently falls back
            // to the body color—as blue did, in the only place it was used.
            selector("&[data-color='gray']") { color(colorGray) }
            selector("&[data-color='blue']") { color(colorBlue) }
            selector("&[data-color='magenta']") { color(colorMagenta) }
            selector("&[data-color='magenta'] *") { color(colorMagenta) }
            selector("&[data-color='orange']") { color(colorOrange) }
            selector("&[data-color='red']") { color(colorRed) }
            selector("&[data-color='green']") { color(colorGreen) }
          }

          div {
            content
          }
          .class("alert-content")
          .style {
            selector("&") {
              display(.flex)
              flexDirection(.column)
              flexGrow(1)
              minWidth(0)
              fontFamily(typographyFontSans)
              fontSize(fontSizeMedium16)
              fontWeight(fontWeightNormal)
              lineHeight(lineHeightSmall22)
              color(colorBase)
              justifyContent(.center)
            }
          }

          if allowUserDismiss {
            CloseButtonView(ariaLabel: dismissButtonLabel, size: inline ? .medium : .large, class: "alert-dismiss")
          }
        }
        .class("alert-motion-content")
      }
      .class(alertClasses)
      .ariaLive(ariaLive)

      if let role = role {
        alert = alert.role(role)
      }

      if let autoDismissValue = autoDismissValue {
        alert = alert.data("auto-dismiss", "\(autoDismissValue)")
      }

      if let param = clearQueryParam {
        alert = alert.data("clear-param", param)
      }

      return
        alert
        .style {
          // A boxed alert: the mark, the content and the close button in one
          // row of columns, each at the top of it—the mark level with the
          // content's first line, the content wrapping in its own column,
          // however many lines it takes (user, 2026-10-17). A row shorter
          // than the alert's minimum height is centered in it as a block, so
          // a line of text sits where it always did. An inline alert is a
          // line of text instead (below).
          selector("&") {
            display(.grid)
            CSS.Property("grid-auto-flow", "column")
            gridTemplateColumns("auto minmax(0, 1fr)")
            alignItems(.start)
            alignContent(.center)
            gap(spacing8)
            boxSizing(.borderBox)
          }
          selector("&:has(.alert-dismiss)") {
            gridTemplateColumns("auto minmax(0, 1fr) auto")
          }
          // The mark, text and close glyph share the first line. The close
          // button keeps its full hit area within the surrounding padding.
          selector("&") { customProperty("--alert-dismiss-size", ButtonView.ButtonSize.large.minSize.value) }
          selector("&.alert-inline") { customProperty("--alert-dismiss-size", ButtonView.ButtonSize.medium.minSize.value) }
          media(maxWidth(maxWidthBreakpointPhoneNarrow)) {
            selector("\(ButtonView.phoneStep) &") {
              customProperty("--alert-dismiss-size", ButtonView.ButtonSize.medium.minSize.value)
            }
            selector("\(ButtonView.phoneStep) &.alert-inline") {
              customProperty("--alert-dismiss-size", ButtonView.smallMinSize.value)
            }
          }
          let boxedInset = spacing16
          selector("&:not(.alert-inline) .alert-icon") { height(lineHeightMedium26) }
          selector("&:not(.alert-inline) .alert-content") {
            lineHeight(lineHeightMedium26)
            minHeight(lineHeightMedium26)
          }
          selector("&:not(.alert-inline) button.alert-dismiss") {
            CSS.Property("margin-block", "calc((\(lineHeightMedium26.value) - var(--alert-dismiss-size)) / 2)")
          }
          selector("&:not(.alert-inline)") {
            padding(boxedInset)
            borderWidth(borderWidthBase)
            borderStyle(.solid)
            borderRadius(borderRadiusBase)
          }
          selector("&.alert-inline") { padding(spacing8) }
          // An inline alert is a line of text that wraps (user, 2026-10-17):
          // no column of its own for the mark, which stands at the start of
          // the first line as an inline icon does—the text's icon size,
          // centered on the line, its own space after it—and the lines the
          // content wraps to start at the alert's start edge, under the
          // mark. The content is inline too, so whatever it holds inline (a
          // link, a thumbnail a line high) stays in the flow; the alert's
          // own type is the content's, so every line is one line high. A
          // close button stands at the end, the text running beside it.
          selector("&.alert-inline") {
            display(.flowRoot)
            fontFamily(typographyFontSans)
            fontSize(fontSizeMedium16)
            lineHeight(lineHeightSmall22)
          }
          selector("&.alert-inline .alert-icon") {
            display(.inlineFlex)
            height(lineHeightSmall22)
            // Like a line-height thumbnail, sit within the line box. Aligning
            // its center to the type's x-height adds space to the first line.
            verticalAlign(.top)
            paddingInlineEnd(spacing8)
          }
          selector("&.alert-inline .alert-content") { display(.inline) }
          selector("&.alert-inline .alert-dismiss") { CSS.Property("float", "inline-end") }
          // A moving alert's padding is its panel's, so the shell can close to
          // nothing while the panel's spacing closes with it.
          selector("&.alert-motion") {
            display(.flex)
            padding(0)
            // The panel can be taller than the animating shell. Keep its top
            // at the shell's top so overflow reveals downward, not outward
            // from a vertically centered slice.
            alignItems(.flexStart)
          }
          selector("& .alert-motion-content") { display(.contents) }
          // The panel is the row the mark, the content and the close button
          // stand in, each at the top of it, as a static alert's.
          selector("&.alert-motion .alert-motion-content") {
            display(.flex)
            alignItems(.flexStart)
            gap(spacing8)
            width(perc(100))
            minWidth(0)
            boxSizing(.borderBox)
            padding(boxedInset)
          }
          selector("&.alert-motion.alert-inline .alert-motion-content") { padding(spacing8) }
          // A moving inline alert's panel is the line's block, not a row
          // (AlertAPI sets the panel's display in its style attribute).
          selector("&.alert-motion.alert-inline .alert-motion-content") { display(.flowRoot).important() }
          // A server-rendered moving alert waits closed until it hydrates, so
          // it never shows open and then snaps shut to open again. Only where
          // script runs (the layout marks <html data-js>); should hydration
          // never come, it shows anyway after 3s.
          selector("[data-js] &.alert-motion-pending") {
            height(0)
            minHeight(0)
            overflow(.hidden)
            animation("alert-motion-unblock 0s linear 3s 1 forwards")
          }
          selector("[data-js] &.alert-motion-pending .alert-motion-content") {
            opacity(0)
            paddingBlock(0)
            animation("alert-motion-unblock 0s linear 3s 1 forwards")
          }
          keyframes("alert-motion-unblock") {
            to {
              height(.auto)
              overflow(.visible)
              opacity(1)
            }
          }
          selector("&.alert-gray:not(.alert-inline)") {
            backgroundColor(backgroundColorGraySubtle)
            borderColor(borderColorGray)
          }
          // Informational rather than a failure: nothing is broken and nothing is
          // asked of the reader. Used for recoverable conditions—a dropped
          // stream, a stalled worker—so red keeps meaning "this needs a person".
          selector("&.alert-blue:not(.alert-inline)") {
            backgroundColor(backgroundColorBlueSubtle)
            borderColor(borderColorBlue)
          }
          selector("&.alert-magenta:not(.alert-inline)") {
            backgroundColor(backgroundColorMagentaSubtle)
            borderColor(borderColorMagenta)
          }
          selector("&.alert-orange:not(.alert-inline)") {
            backgroundColor(backgroundColorOrangeSubtle)
            borderColor(borderColorOrange)
          }
          selector("&.alert-red:not(.alert-inline)") {
            backgroundColor(backgroundColorRedSubtle)
            borderColor(borderColorRed)
          }
          selector("&.alert-green:not(.alert-inline)") {
            backgroundColor(backgroundColorGreenSubtle)
            borderColor(borderColorGreen)
          }
          selector("&.alert-dynamic") {
            pointerEvents(.auto)
          }
          descendant(".alert-motion-content-entering") {
            animation(
              duration: .time(s(0.4)),
              easingFunction: .ease,
              iterationCount: 1,
              fillMode: .both,
              name: .name("alert-motion-content-enter")
            )
          }
          // The dismiss button, server-rendered or built by AlertAPI: no fill
          // of its own on the alert's background, the ✕ in the alert's text
          // color at the status icon's size, a target on the button scale, and a tint of
          // the alert's own color on hover and focus. `.important()` beats
          // ButtonView's plain-weight fill, and `button.` outranks its
          // `.button-view[data-weight]`, which loads later.
          selector("& button.alert-dismiss") {
            display(.flex).important()
            alignItems(.center).important()
            justifyContent(.center).important()
            flexShrink(0)
            minWidth(`var`("--alert-dismiss-size") as CSS.Length).important()
            minHeight(`var`("--alert-dismiss-size") as CSS.Length).important()
            width(`var`("--alert-dismiss-size") as CSS.Length).important()
            height(`var`("--alert-dismiss-size") as CSS.Length).important()
            padding(0).important()
            border(borderTransparent).important()
            borderRadius(borderRadiusCircle).important()
            backgroundColor(backgroundColorTransparent).important()
            color(colorBase).important()
            cursor(cursorBaseHover)
            transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
          }
          selector("& .alert-dismiss svg") { display(.block) }
          selector("&.alert-gray .alert-dismiss:hover", "&.alert-gray .alert-dismiss:focus-visible") {
            backgroundColor(backgroundColorGraySubtleHover).important()
          }
          selector("&.alert-gray .alert-dismiss:active") {
            backgroundColor(backgroundColorGraySubtleActive).important()
          }
          selector("&.alert-blue .alert-dismiss:hover", "&.alert-blue .alert-dismiss:focus-visible") {
            backgroundColor(backgroundColorBlueSubtleHover).important()
          }
          selector("&.alert-blue .alert-dismiss:active") {
            backgroundColor(backgroundColorBlueSubtleActive).important()
          }
          selector("&.alert-magenta .alert-dismiss:hover", "&.alert-magenta .alert-dismiss:focus-visible") {
            backgroundColor(backgroundColorMagentaSubtleHover).important()
          }
          selector("&.alert-magenta .alert-dismiss:active") {
            backgroundColor(backgroundColorMagentaSubtleActive).important()
          }
          selector("&.alert-orange .alert-dismiss:hover", "&.alert-orange .alert-dismiss:focus-visible") {
            backgroundColor(backgroundColorOrangeSubtleHover).important()
          }
          selector("&.alert-orange .alert-dismiss:active") {
            backgroundColor(backgroundColorOrangeSubtleActive).important()
          }
          selector("&.alert-red .alert-dismiss:hover", "&.alert-red .alert-dismiss:focus-visible") {
            backgroundColor(backgroundColorRedSubtleHover).important()
          }
          selector("&.alert-red .alert-dismiss:active") {
            backgroundColor(backgroundColorRedSubtleActive).important()
          }
          selector("&.alert-green .alert-dismiss:hover", "&.alert-green .alert-dismiss:focus-visible") {
            backgroundColor(backgroundColorGreenSubtleHover).important()
          }
          selector("&.alert-green .alert-dismiss:active") {
            backgroundColor(backgroundColorGreenSubtleActive).important()
          }
          keyframes("alert-motion-content-enter") {
            from { opacity(0) }
            to { opacity(1) }
          }
        }

    }
  }
#endif

#if CLIENT
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  // Remove a single query parameter from a URL search string (e.g. "?error=foo&x=1" → "?x=1")
  private func removeQueryParam(_ search: String, _ param: String) -> String {
    let searchBytes = Array(search.utf8)
    let paramBytes = Array(param.utf8)
    guard !searchBytes.isEmpty, searchBytes[0] == 0x3F else { return search }  // must start with '?'

    // Parse params from after the '?'
    var kept: [[UInt8]] = []
    var i = 1  // skip '?'
    while i < searchBytes.count {
      var j = i
      while j < searchBytes.count && searchBytes[j] != 0x26 { j += 1 }  // find '&'
      // param segment is searchBytes[i..<j]
      // Check if it starts with param=
      let segLen = j - i
      if segLen > paramBytes.count && searchBytes[i + paramBytes.count] == 0x3D {  // '='
        var matches = true
        for k in 0..<paramBytes.count {
          if searchBytes[i + k] != paramBytes[k] {
            matches = false
            break
          }
        }
        if !matches {
          kept.append(Array(searchBytes[i..<j]))
        }
      } else if segLen == paramBytes.count {
        // param with no value (just "error" with no =)
        var matches = true
        for k in 0..<paramBytes.count {
          if searchBytes[i + k] != paramBytes[k] {
            matches = false
            break
          }
        }
        if !matches {
          kept.append(Array(searchBytes[i..<j]))
        }
      } else {
        kept.append(Array(searchBytes[i..<j]))
      }
      i = j + 1  // skip '&'
    }
    if kept.isEmpty { return "" }
    var result: [UInt8] = [0x3F]  // '?'
    for (idx, seg) in kept.enumerated() {
      if idx > 0 { result.append(0x26) }  // '&'
      result.append(contentsOf: seg)
    }
    return String(decoding: result, as: UTF8.self)
  }

  // Helper for parsing Int from String safely
  private func localParseInt(_ str: String) -> Int? {
    parseInt(str)
  }

  /// Dynamic alert creation functions
  public enum AlertAPI {
    /// The height motion's, shared with every box that comes and goes
    /// (`RevealMotionView`).
    private static let motionDuration = RevealMotionView.duration
    // Safari can paint a flex shell's first text line before resolving its
    // block padding. Keep the shell's padding at zero and animate spacing on
    // its child instead, so both the spacing and content can fade in from the
    // first frame without a flex-shell relayout.
    private static let openingContentDuration = motionDuration

    /// Alert color for dynamic alerts
    public enum AlertColor: Sendable {
      case gray
      case blue
      case magenta
      case orange
      case red
      case green

      // Legacy aliases
      public static let notice = AlertColor.gray
      public static let warning = AlertColor.orange
      public static let error = AlertColor.red
      public static let success = AlertColor.green
    }

    /// Show a dynamic plain-text alert without page reload
    public static func show(
      _ text: String,
      type: AlertColor = .gray,
      inline: Bool = false,
      allowUserDismiss: Bool = true,
      autoDismiss: Bool = false,
      autoDismissTime: Int = 10000,
      container: DOM.Element? = nil,
      onDismiss: (@Sendable () -> Void)? = nil
    ) {
      showContent(
        { content in content.textContent = text },
        type: type, inline: inline, allowUserDismiss: allowUserDismiss,
        autoDismiss: autoDismiss, autoDismissTime: autoDismissTime,
        container: container, onDismiss: onDismiss)
    }

    /// Show a dynamic alert populated with a DOM element (avoids raw `innerHTML`).
    public static func show(
      _ contentNode: DOM.Element,
      type: AlertColor = .gray,
      inline: Bool = false,
      allowUserDismiss: Bool = true,
      autoDismiss: Bool = false,
      autoDismissTime: Int = 10000,
      container: DOM.Element? = nil,
      onDismiss: (@Sendable () -> Void)? = nil
    ) {
      showContent(
        { content in content.appendChild(contentNode) },
        type: type, inline: inline, allowUserDismiss: allowUserDismiss,
        autoDismiss: autoDismiss, autoDismissTime: autoDismissTime,
        container: container, onDismiss: onDismiss)
    }

    private static func showContent(
      _ populate: (DOM.Element) -> Void,
      type: AlertColor,
      inline: Bool,
      allowUserDismiss: Bool,
      autoDismiss: Bool,
      autoDismissTime: Int,
      container: DOM.Element?,
      onDismiss: (@Sendable () -> Void)?
    ) {

      let alertContainer: DOM.Element

      if let providedContainer = container {
        alertContainer = providedContainer
      } else if let pageAlerts = document.querySelector(".page-alerts") {
        alertContainer = pageAlerts
      } else {
        var existingContainer = document.querySelector(".alert-container")
        if existingContainer == nil {
          let newContainer = document.createElement(.div)
          newContainer.className = "alert-container"
          document.body.appendChild(newContainer)
          existingContainer = newContainer
        }
        guard let c = existingContainer else { return }
        alertContainer = c
      }

      // The same icons as the server's AlertView: the color gives the icon.
      let displayIcon: StatusIconView.Status
      switch type {
      case .gray, .blue, .magenta: displayIcon = .info
      case .orange: displayIcon = .warning
      case .red: displayIcon = .error
      case .green: displayIcon = .success
      }

      let ariaLive: ARIA.Live
      switch type {
      case .red:
        ariaLive = .assertive
      default:
        ariaLive = .polite
      }

      // Create alert element
      // The page could not have linked these: an alert is raised because
      // something happened, long after the render.
      StyleSheetLoader.ensure("alert-view")
      let alertEl = document.createElement(.div)
      let alertColorClass: String
      switch type {
      case .gray:
        alertColorClass = "alert-gray"
      case .blue:
        alertColorClass = "alert-blue"
      case .magenta:
        alertColorClass = "alert-magenta"
      case .orange:
        alertColorClass = "alert-orange"
      case .red:
        alertColorClass = "alert-red"
      case .green:
        alertColorClass = "alert-green"
      }
      alertEl.className = inline
        ? "alert-view \(alertColorClass) alert-inline alert-dynamic alert-motion"
        : "alert-view \(alertColorClass) alert-dynamic alert-motion"
      alertEl.setAttribute(.ariaLive, ariaLive)
      if type == .red {
        alertEl.setAttribute(.role, .alert)
      }

      // The shell owns geometry. Giving this inner panel a second height
      // transition makes Safari sequence it after the shell's padding, which
      // produces the visible late jump. It only fades while the shell reveals
      // its natural height through overflow clipping.
      let motionContent = document.createElement(.div)
      motionContent.className = "alert-motion-content"
      motionContent.style.setProperty("display", "flex")
      motionContent.style.setProperty("align-items", "flex-start")
      motionContent.style.setProperty("gap", "var(--spacing-8)")
      motionContent.style.setProperty("width", "100%")
      motionContent.style.setProperty("min-width", "0")
      motionContent.style.setProperty("min-height", "0")
      motionContent.style.setProperty("box-sizing", "border-box")

      // Icon
      let iconElement = document.createElement(.span)
      iconElement.className = "alert-icon"
      iconElement.innerHTML = StatusIconView(displayIcon, size: lineHeightSmall22).render()
      iconElement.setAttribute(.ariaHidden, true)
      switch type {
      case .gray: iconElement.setAttribute(data("color"), "gray")
      case .blue: iconElement.setAttribute(data("color"), "blue")
      case .magenta: iconElement.setAttribute(data("color"), "magenta")
      case .orange: iconElement.setAttribute(data("color"), "orange")
      case .red: iconElement.setAttribute(data("color"), "red")
      case .green: iconElement.setAttribute(data("color"), "green")
      }
      motionContent.appendChild(iconElement)

      // Content
      let content = document.createElement(.div)
      content.className = "alert-content"
      populate(content)
      motionContent.appendChild(content)

      // Dismiss button
      if allowUserDismiss {
        let dismissBtn = document.createElement(.button)
        dismissBtn.className = "alert-dismiss"
        dismissBtn.innerHTML = XIconView(size: lineHeightSmall22).render()
        // Sized inline as well: the opening measures the alert's height at
        // once, before a just-requested alert-view.css may have arrived, and
        // a button measured at its unstyled size makes the alert jump 2px
        // taller when the motion ends.
        let dismissSize = inline ? ButtonView.ButtonSize.medium.minSize : ButtonView.ButtonSize.large.minSize
        dismissBtn.style.setProperty("width", dismissSize.value)
        dismissBtn.style.setProperty("height", dismissSize.value)
        dismissBtn.style.setProperty("flex-shrink", "0")
        let buttonType: HTML.Button.`Type` = .button
        dismissBtn.setAttribute(.type, buttonType)
        dismissBtn.setAttribute(.ariaLabel, "Close")

        _ = dismissBtn.addEventListener(.click) { _ in
          dismissAlert(alertEl, onDismiss: onDismiss, userInitiated: true)
        }

        motionContent.appendChild(dismissBtn)
      }

      alertEl.appendChild(motionContent)
      alertContainer.appendChild(alertEl)
      open(alertEl)

      // Auto-dismiss (never red errors, blue notices, or magenta integration notices, matching server AlertView)
      if autoDismiss && type != .red && type != .blue && type != .magenta {
        let timerID = setTimeout(autoDismissTime) {
          dismissAlert(alertEl, onDismiss: onDismiss, userInitiated: false)
        }
        alertEl.setAttribute(data("auto-dismiss-timer"), intToString(Int(timerID)))
      }
    }

    /// The one motion every alert opens with: AlertAPI's own, and a
    /// server-rendered one (`AlertView(animatesIn: true)`) when it hydrates.
    /// The alert is in the page, its panel `.alert-motion-content`.
    static func open(_ alertEl: DOM.Element) {
      guard let motionContent = alertEl.querySelector(".alert-motion-content") else { return }
      let inline = alertEl.classList.contains("alert-inline")
      let finishedPadding = inline ? "8px" : "16px"
      // The stylesheet normally puts padding on .alert-view. Safari resolves
      // that flex shell as a line-height box before it applies the padding, so
      // dynamic alerts hold the shell's padding at zero and give it to the
      // inner panel. This keeps one stable outer height timeline.
      alertEl.style.setProperty("box-sizing", "border-box")
      alertEl.style.setProperty("min-height", "0px")
      alertEl.style.setProperty("padding", "0px")
      motionContent.style.setProperty("padding-inline", finishedPadding)
      motionContent.style.setProperty("padding-block", finishedPadding)
      // A server-rendered alert waits closed (`alert-motion-pending`) until
      // now; measured open in the same task, it never paints open first.
      alertEl.classList.remove("alert-motion-pending")
      let finishedHeight = alertEl.offsetHeight
      alertEl.setAttribute(data("motion-padding"), finishedPadding)
      if window.matchMedia("(prefers-reduced-motion: reduce)") { return }
      alertEl.style.setProperty("height", "0px")
      alertEl.style.setProperty("min-height", "0")
      motionContent.style.setProperty("padding-block", "0px")
      alertEl.style.setProperty("overflow", "hidden")
      alertEl.style.setProperty(
        "transition", "height \(motionDuration)ms \(RevealMotionView.easing)")
      motionContent.style.setProperty("opacity", "0")
      motionContent.style.setProperty(
        "transition",
        "padding-block \(motionDuration)ms \(RevealMotionView.easing)")
      _ = alertEl.offsetHeight
      _ = motionContent.offsetHeight
      // Let the closed state paint before changing either
      // property. A forced layout alone can still be coalesced into the
      // insertion frame, especially on WebKit.
      _ = window.requestAnimationFrame {
        guard !stringEquals(alertEl.getAttribute(data("dismissing")) ?? "", "true"), alertEl.isConnected else { return }
        // A second frame gives Safari a committed collapsed frame before the
        // transition starts, rather than coalescing both states on insertion.
        _ = window.requestAnimationFrame {
          guard !stringEquals(alertEl.getAttribute(data("dismissing")) ?? "", "true"), alertEl.isConnected else { return }
          alertEl.style.setProperty("height", "\(finishedHeight)px")
          motionContent.style.setProperty("padding-block", finishedPadding)
          // A keyframe gives WebKit a concrete transparent first frame. Its
          // transition path can otherwise coalesce with the parent becoming
          // visible and paint this panel at full opacity.
          _ = window.requestAnimationFrame {
            guard !stringEquals(alertEl.getAttribute(data("dismissing")) ?? "", "true"), alertEl.isConnected else { return }
            motionContent.classList.add("alert-motion-content-entering")
          }

          _ = setTimeout(motionDuration + 50) {
            guard !stringEquals(alertEl.getAttribute(data("dismissing")) ?? "", "true"), alertEl.isConnected else { return }
            _ = alertEl.style.removeProperty("min-height")
            _ = alertEl.style.removeProperty("height")
            _ = alertEl.style.removeProperty("overflow")
            _ = alertEl.style.removeProperty("transition")
            motionContent.style.setProperty("opacity", "1")
            motionContent.classList.remove("alert-motion-content-entering")
            _ = motionContent.style.removeProperty("transition")
          }
        }
      }
    }

    /// The one motion every alert closes with, then its removal and a
    /// `user_dismissed` or `auto_dismissed` event.
    static func dismissAlert(
      _ element: DOM.Element, onDismiss: (@Sendable () -> Void)?, userInitiated: Bool
    ) {
      guard !stringEquals(element.getAttribute(data("dismissing")) ?? "", "true") else { return }
      element.setAttribute(data("dismissing"), "true")
      if let rawTimer = element.getAttribute(data("auto-dismiss-timer")),
        let timerID = localParseInt(rawTimer)
      {
        clearTimeout(Int32(timerID))
        element.removeAttribute(data("auto-dismiss-timer"))
      }
      let eventType: String
      if userInitiated {
        eventType = "user_dismissed"
      } else {
        eventType = "auto_dismissed"
      }
      guard let motionContent = element.querySelector(".alert-motion-content"),
        !window.matchMedia("(prefers-reduced-motion: reduce)")
      else {
        element.dispatchEvent(CustomEvent(type: eventType, detail: ""))
        element.remove()
        element.forgetIfDetached()
        onDismiss?()
        return
      }
      // A static server alert's panel is `display: contents` and its padding
      // the shell's; moving makes the panel the padded box, at the same size.
      element.classList.add("alert-motion")
      let startHeight = element.offsetHeight
      let finishedPadding = element.getAttribute(data("motion-padding")) ?? "16px"
      motionContent.style.setProperty("opacity", "1")
      motionContent.classList.remove("alert-motion-content-entering")
      element.style.setProperty("height", "\(startHeight)px")
      element.style.setProperty("min-height", "0")
      element.style.setProperty("overflow", "hidden")
      _ = element.offsetHeight
      element.style.setProperty(
        "transition", "height \(motionDuration)ms \(RevealMotionView.easing)")
      motionContent.style.setProperty("padding-block", finishedPadding)
      motionContent.style.setProperty(
        "transition", "padding-block \(motionDuration)ms \(RevealMotionView.easing), opacity \(motionDuration)ms ease")
      _ = window.requestAnimationFrame {
        element.style.setProperty("height", "0px")
        motionContent.style.setProperty("padding-block", "0px")
        motionContent.style.setProperty("opacity", "0")

        _ = setTimeout(motionDuration) {
          element.dispatchEvent(CustomEvent(type: eventType, detail: ""))
          element.remove()
          element.forgetIfDetached()
          onDismiss?()
        }
      }
    }

    /// Convenience methods
    public static func showNotice(
      _ text: String, container: DOM.Element? = nil, onDismiss: (@Sendable () -> Void)? = nil
    ) {
      show(text, type: .gray, container: container, onDismiss: onDismiss)
    }

    public static func showWarning(
      _ text: String, container: DOM.Element? = nil, onDismiss: (@Sendable () -> Void)? = nil
    ) {
      show(text, type: .orange, container: container, onDismiss: onDismiss)
    }

    public static func showError(
      _ text: String, container: DOM.Element? = nil, onDismiss: (@Sendable () -> Void)? = nil
    ) {
      show(text, type: .red, container: container, onDismiss: onDismiss)
    }

    public static func showSuccess(
      _ text: String, container: DOM.Element? = nil, onDismiss: (@Sendable () -> Void)? = nil
    ) {
      show(text, type: .green, autoDismiss: true, container: container, onDismiss: onDismiss)
    }

    public static func showSuccess(
      _ contentNode: DOM.Element, container: DOM.Element? = nil, onDismiss: (@Sendable () -> Void)? = nil
    ) {
      show(contentNode, type: .green, autoDismiss: true, container: container, onDismiss: onDismiss)
    }
  }

  private class AlertInstance: @unchecked Sendable {
    private var alertElement: DOM.Element
    private var dismissButton: DOM.Element?
    private var autoDismissTimer: Int32?

    var isConnected: Bool { alertElement.isConnected }

    init(alert: DOM.Element) {
      self.alertElement = alert
      self.dismissButton = alert.querySelector(".alert-dismiss")

      bindEvents()
      setupAutoDismiss()
      if alert.classList.contains("alert-motion-pending") {
        AlertAPI.open(alert)
      }
    }

    private func bindEvents() {
      guard let button = dismissButton else { return }

      _ = button.addEventListener(.click) { [self] _ in
        self.dismissAlert(userInitiated: true)
      }
    }

    private func setupAutoDismiss() {
      let autoDismissAttr = alertElement.getAttribute(data("auto-dismiss")) ?? ""
      if !stringEquals(autoDismissAttr, ""), let ms = localParseInt(autoDismissAttr) {
        autoDismissTimer = setTimeout(ms) { [self] in
          self.dismissAlert(userInitiated: false)
        }
      }
    }

    private func dismissAlert(userInitiated: Bool) {
      if let timer = autoDismissTimer {
        clearTimeout(timer)
        autoDismissTimer = nil
      }

      // Clear query param from URL if specified (prevents alert returning on refresh)
      let paramName = alertElement.getAttribute(data("clear-param")) ?? ""
      if !stringEquals(paramName, "") {
        let pathname = window.location.pathname
        let search = window.location.search
        let cleaned = removeQueryParam(search, paramName)
        let hash = location.hash
        window.replaceURL("\(pathname)\(cleaned)\(hash)")
      }

      AlertAPI.dismissAlert(alertElement, onDismiss: nil, userInitiated: userInitiated)
    }
  }

  /// Hydration for server-rendered alerts
  public class AlertHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: AlertHydration?
    private var instances: [AlertInstance] = []

    public init() {
      hydrateAllAlerts()
    }

    public static func hydrateIfPresent() {
      guard document.querySelector(".alert-view") != nil else { return }
      if let instance {
        instance.hydrateAllAlerts()
      } else {
        instance = AlertHydration()
      }
    }

    /// An alert put on the page after its own pass—one cloned from a
    /// rendered `AlertView` to say something that has just happened.
    public static func hydrate(alert: DOM.Element) {
      guard let instance else {
        instance = AlertHydration()
        return
      }
      instance.bind(alert)
    }

    private func bind(_ alert: DOM.Element) {
      instances.removeAll { !$0.isConnected }
      guard !alert.hasAttribute("data-alert-hydrated") else { return }
      alert.setAttribute(data("alert-hydrated"), "true")
      instances.append(AlertInstance(alert: alert))
    }

    private func hydrateAllAlerts() {
      instances.removeAll { !$0.isConnected }
      for alert in document.querySelectorAll(".alert-view") {
        if alert.closest(".outliner-feedback-template") != nil { continue }
        bind(alert)
      }
    }
  }
#endif
