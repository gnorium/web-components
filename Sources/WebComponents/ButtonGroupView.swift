#if SERVER
  import CSSBuilder
  import DesignTokens
  import DOMBuilder
  import Foundation
  import HTMLBuilder
  import WebTypes

  /// A ButtonGroup consists of a set of two or more normal buttons.
  /// Where its buttons don't fit on one line (`wrapToStackView()`, kept by
  /// `WrapToStackHydration`), each stretches to the row's full width, so the
  /// group reads as a column—no hardcoded breakpoint required.
  public struct ButtonGroupView: HTMLContent {
    public struct ButtonItem: Sendable {
      public let value: String
      public let label: String
      public let icon: DOM.Node?
      public let disabled: Bool
      public let ariaLabel: String?
      public let url: String?
      public let buttonColor: ButtonView.ButtonColor
      public let weight: ButtonView.ButtonWeight
      public let size: ButtonView.ButtonSize
      public let type: ButtonView.ButtonType
      public let `class`: String
      public let fullWidth: Bool
      public let labelFontWeight: CSS.FontWeight
      public let contentJustifyContent: CSS.JustifyContent
      /// The id of the form a submit button submits with, when the group
      /// sits outside that form (`ButtonView.form(_:)`).
      public let form: String?
      /// Its native tooltip (`ButtonView.title(_:)`): why it is disabled,
      /// where it is.
      public let title: String?
      /// A tooltip on the button (`TooltipView`), which opens on a click or
      /// tap even while the button is disabled; `tooltipActive` false keeps
      /// it from showing (a page's client turns it on and off).
      public let tooltip: String?
      public let tooltipActive: Bool
      /// When non-nil, emits `aria-pressed` on the button so toggle preference
      /// groups (e.g. color scheme, contrast) expose toggle-button semantics.
      public let ariaPressed: Bool?

      public init(
        value: String,
        label: String,
        icon: DOM.Node? = nil,
        disabled: Bool = false,
        ariaLabel: String? = nil,
        url: String? = nil,
        buttonColor: ButtonView.ButtonColor = .gray,
        weight: ButtonView.ButtonWeight = .subtle,
        size: ButtonView.ButtonSize = .medium,
        type: ButtonView.ButtonType = .button,
        class: String = "",
        fullWidth: Bool = false,
        labelFontWeight: CSS.FontWeight = fontWeightSemiBold,
        contentJustifyContent: CSS.JustifyContent = .center,
        form: String? = nil,
        title: String? = nil,
        tooltip: String? = nil,
        tooltipActive: Bool = true,
        ariaPressed: Bool? = nil
      ) {
        self.tooltip = tooltip
        self.tooltipActive = tooltipActive
        self.ariaPressed = ariaPressed
        self.value = value
        self.label = label
        self.icon = icon
        self.disabled = disabled
        self.ariaLabel = ariaLabel
        self.url = url
        self.buttonColor = buttonColor
        self.weight = weight
        self.size = size
        self.type = type
        self.`class` = `class`
        self.fullWidth = fullWidth
        self.labelFontWeight = labelFontWeight
        self.contentJustifyContent = contentJustifyContent
        self.form = form
        self.title = title
      }

      /// Its button, submitting with its form when it names one, with its
      /// title and toggle state when it has them.
      fileprivate func formed(_ button: ButtonView) -> ButtonView {
        let titled = title.map { button.title($0) } ?? button
        let pressed = ariaPressed.map { titled.ariaPressed($0) } ?? titled
        return form.map { pressed.form($0) } ?? pressed
      }
    }

    /// `.fused` is a single segmented control with joined borders and one
    /// shared radius across the whole group (the classic toggle-group look).
    /// `.apart` spaces each button apart with a gap, keeping each button's
    /// own independent shape—used for action toolbars and preference
    /// pickers like color scheme / contrast toggles.
    public enum Shape: Sendable, Equatable {
      case fused
      case apart
    }

    let buttons: [ButtonItem]
    let disabled: Bool
    let `class`: String
    let shape: Shape
    let direction: CSS.FlexDirection
    let data: [String: String]
    let ariaLabel: String?

    public init(
      buttons: [ButtonItem],
      disabled: Bool = false,
      shape: Shape = .apart,
      direction: CSS.FlexDirection = .row,
      class: String = "",
      data: [String: String] = [:],
      ariaLabel: String? = nil
    ) {
      self.buttons = buttons
      self.disabled = disabled
      self.shape = shape
      self.direction = direction
      self.`class` = `class`
      self.data = data
      self.ariaLabel = ariaLabel
    }

    public func build() -> DOM.Node {
      var group =
        div {
          for item in buttons {
            let isDisabled = disabled || item.disabled
            let itemData = [("value", item.value)]
            let itemClass = item.class.isEmpty ? "button-group-button" : "button-group-button \(item.class)"

            let button: ButtonView
            if let icon = item.icon {
              button = ButtonView(
                label: item.label,
                icon: icon,
                buttonColor: item.buttonColor,
                weight: item.weight,
                size: item.size,
                disabled: isDisabled,
                url: item.url,
                type: item.type,
                ariaLabel: item.ariaLabel ?? item.label,
                fullWidth: item.fullWidth,
                class: itemClass,
                labelFontWeight: item.labelFontWeight,
                contentJustifyContent: item.contentJustifyContent,
                data: itemData
              )
            } else {
              button = ButtonView(
                label: item.label,
                buttonColor: item.buttonColor,
                weight: item.weight,
                size: item.size,
                disabled: isDisabled,
                url: item.url,
                type: item.type,
                ariaLabel: item.ariaLabel ?? item.label,
                fullWidth: item.fullWidth,
                class: itemClass,
                labelFontWeight: item.labelFontWeight,
                contentJustifyContent: item.contentJustifyContent,
                data: itemData
              )
            }
            if let tooltip = item.tooltip {
              let wrapped: DOM.Node = {
                let node = TooltipView(tooltip: tooltip, off: !item.tooltipActive, class: "button-tooltip") {
                  item.formed(button)
                }.build()
                if isDisabled && item.tooltipActive && item.url == nil, let el = node as? DOM.Element {
                  let name = item.ariaLabel ?? item.label
                  if !name.isEmpty && !tooltip.isEmpty {
                    _ = el.addingAttribute("aria-label", "\(name) unavailable: \(tooltip)")
                  }
                }
                return node
              }()
              wrapped
            } else {
              item.formed(button)
            }
          }
        }
        .class(`class`.isEmpty ? "button-group-view" : "button-group-view \(`class`)")
        .role(.group)
        .ariaLabel(ariaLabel)
        .data("direction", direction.rawValue)
        .data("shape", shape == .fused ? "fused" : "apart")
        .wrapToStackView()
        .style {
          // Every variant's rule is written once, keyed by its data
          // attribute: the rules are shared by all groups of this class.
          selector("&") {
            display(.flex)
            flexWrap(.wrap)
          }
          selector("&[data-direction='row']") { flexDirection(.row) }
          selector("&[data-direction='row-reverse']") { flexDirection(.rowReverse) }
          selector("&[data-direction='column']") {
            flexDirection(.column)
            width(perc(100))
          }
          selector("&[data-direction='column-reverse']") {
            flexDirection(.columnReverse)
            width(perc(100))
          }
          selector("&[data-shape='apart']") { gap(spacingHorizontalButton) }
          selector("&[data-shape='fused']") { gap(0) }
          // A column of buttons sits closer than a row's.
          selector("&[data-shape='apart'][data-direction^='column']") { gap(spacing4) }

          // Where the buttons don't fit on one line, stretch each to fill
          // the row, so a stacked group reads as a column.
          selector("&[data-wrap-stacked='true'] > *") {
            flexGrow(1)
            flexBasis(perc(100))
          }
          selector(
            "&[data-wrap-stacked='true'] > .tooltip-view.button-tooltip",
            "&[data-wrap-stacked='true'] > .tooltip-view.button-tooltip > .tooltip-trigger-content",
            "&[data-wrap-stacked='true'] > .tooltip-view.button-tooltip .button-view"
          ) {
            display(.flex)
            flexGrow(1)
            width(perc(100))
          }

          selector("&[data-shape='apart'] > .tooltip-view.button-tooltip[tabindex='0']:focus-visible") {
            borderRadius(borderRadiusPill)
          }
          selector("&[data-shape='fused'] .button-view") {
            borderRadius(0).important()
          }
          selector(
            "&[data-shape='fused'] > .button-view:first-child",
            "&[data-shape='fused'] > :first-child .button-view"
          ) {
            borderStartStartRadius(borderRadiusBase).important()
            borderEndStartRadius(borderRadiusBase).important()
          }
          selector(
            "&[data-shape='fused'] > .button-view:last-child",
            "&[data-shape='fused'] > :last-child .button-view"
          ) {
            borderStartEndRadius(borderRadiusBase).important()
            borderEndEndRadius(borderRadiusBase).important()
          }

          // The repeated class raises specificity above an individual
          // ButtonView's color/weight rules regardless of its variants.
          selector(".button-group-button.button-group-button.button-group-button.button-group-button.button-group-button.selected") {
            backgroundColor(backgroundColorBlue).important()
            borderColor(backgroundColorBlue).important()
            color(colorOnSolid).important()
          }
          selector(".button-group-button.button-group-button.button-group-button.button-group-button.button-group-button.selected:not(.button-weight-static):hover:not(:disabled)") {
            backgroundColor(backgroundColorBlueHover).important()
            borderColor(borderColorBlueHover).important()
          }
          selector(".button-group-button.button-group-button.button-group-button.button-group-button.button-group-button.selected:not(.button-weight-static):active:not(:disabled)") {
            backgroundColor(backgroundColorBlueActive).important()
            borderColor(borderColorBlueActive).important()
          }
        }

      for (key, value) in data {
        group = group.data(key, value)
      }

      return group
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

  /// Toggles a single `selected` class on each `.button-group-button` inside `group`—the
  /// button matching `selectedValue` (compared against its `data-value` attribute)
  /// gets `.selected`, every other button has it removed. Styling for `.selected` is
  /// emitted once, self-contained, by `ButtonGroupView`—it does
  /// not depend on any other button on the page sharing a particular color/weight, so
  /// it can't drift out of sync the way swapping `button-color-*`/`button-weight-*`
  /// classes across buttons could.
  public func selectButtonGroupValue(
    _ group: DOM.Element,
    selectedValue: String
  ) {
    let buttons = group.querySelectorAll(".button-group-button")
    for button in buttons {
      guard let value = button.getAttribute("data-value") else { continue }

      if stringEquals(value, selectedValue) {
        button.classList.add("selected")
        button.setAttribute("aria-pressed", "true")
      } else {
        button.classList.remove("selected")
        button.setAttribute("aria-pressed", "false")
      }
    }
  }

  private class ButtonGroupInstance: @unchecked Sendable {
    private var buttons: [DOM.Element] = []

    init(group: DOM.Element) {
      buttons = Array(group.querySelectorAll(".button-group-button"))
      bindEvents()
    }

    private func bindEvents() {
      for button in buttons {
        // Native <button> and <a> elements already translate Enter/Space
        // keyboard activation into a click event; a duplicate keydown handler
        // would double-fire `button-group-click`.
        _ = button.addEventListener(.click) { [self] _ in
          self.handleClick(button)
        }
      }
    }

    private func handleClick(_ button: DOM.Element) {
      if let ariaDisabled = button.getAttribute("aria-disabled"), stringEquals(ariaDisabled, "true") {
        return
      }

      guard let value = button.getAttribute("data-value") else { return }

      // Emit custom event
      let event = CustomEvent(type: "button-group-click", detail: value)
      button.dispatchEvent(event)
    }
  }

  public class ButtonGroupHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: ButtonGroupHydration?
    private var instances: [ButtonGroupInstance] = []

    public init() {
      hydrateAllButtonGroups()
    }

    public static func hydrateIfPresent() {
      guard document.querySelector(".button-group-view") != nil else { return }
      instance = ButtonGroupHydration()
    }

    private func hydrateAllButtonGroups() {
      let allGroups = document.querySelectorAll(".button-group-view")

      for group in allGroups {
        let instance = ButtonGroupInstance(group: group)
        instances.append(instance)
      }
    }
  }
#endif
