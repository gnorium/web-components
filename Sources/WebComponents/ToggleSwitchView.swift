#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import WebTypes

  /// A ToggleSwitch enables the user to instantly toggle between on and off states.
  ///
  /// Component Integration:
  /// - Integrates LabelView for label and description rendering
  public struct ToggleSwitchView: HTMLContent {
    let id: String
    let name: String
    let inputValue: String
    let checked: Bool
    let alignSwitch: Bool
    let hideLabel: Bool
    let disabled: Bool
    let labelContent: [DOM.Node]
    let descriptionContent: [DOM.Node]
    let `class`: String

    public init(
      id: String,
      name: String,
      inputValue: String = "",
      checked: Bool = false,
      alignSwitch: Bool = false,
      hideLabel: Bool = false,
      disabled: Bool = false,
      class: String = "",
      @HTMLBuilder label: () -> [DOM.Node],
      @HTMLBuilder description: () -> [DOM.Node] = { [] }
    ) {
      self.id = id
      self.name = name
      self.inputValue = inputValue
      self.checked = checked
      self.alignSwitch = alignSwitch
      self.hideLabel = hideLabel
      self.disabled = disabled
      self.`class` = `class`
      self.labelContent = label()
      self.descriptionContent = description()
    }

  public func build() -> DOM.Node {
    let hasDescription = !descriptionContent.isEmpty
    let descriptionID = hasDescription ? "\(id)-description" : nil

    // Create a wrapper div to hold LabelView and apply toggle-specific styles
    let labelWrapper: HTML.HTMLDivElement = div {
      LabelView(
        visuallyHidden: hideLabel,
        inputID: id,
        descriptionID: descriptionID,
        disabled: false
      ) {
        labelContent
      } description: {
        if hasDescription {
          descriptionContent
        }
      }
    }
    .class("toggle-switch-label-wrapper")
    .data("align-switch", alignSwitch)

    return div {
      span {
        input()
          .type(.checkbox)
          .role("switch")
          .id(id)
          .name(name)
          .value(inputValue)
          .checked(checked)
          .disabled(disabled)
          .ariaDescribedby(descriptionID)
          .class("toggle-switch-input")

        span {
          span {}
            .class("toggle-switch-grip")
            .ariaHidden(true)
        }
        .class("toggle-switch-switch")
        .ariaHidden(true)
      }
      .class("toggle-switch-control")

      labelWrapper
    }
    .class(`class`.isEmpty ? "toggle-switch-view" : "toggle-switch-view \(`class`)")
    .data("align-switch", alignSwitch)
    .style {
      selector("&") {
        display(.flex)
        alignItems(.center)
        minHeight(minSizeInteractivePointer)
        gap(spacing8)
      }
      selector("&[data-align-switch='true']") {
        justifyContent(.spaceBetween).important()
      }
      descendant(".toggle-switch-control") {
        position(.relative)
        display(.inlineFlex)
        flexShrink(0)
      }
      descendant(".toggle-switch-label-wrapper") {
        fontWeight(fontWeightNormal).important()
        cursor(cursorBase).important()
        userSelect(.none).important()
      }
      selector("& .toggle-switch-label-wrapper[data-align-switch='true']") {
        flex(1).important()
      }
      selector("&:has(> .toggle-switch-control > .toggle-switch-input:disabled) > .toggle-switch-label-wrapper") {
        cursor(cursorNotAllowed).important()
      }
      selector(
        "&:has(> .toggle-switch-control > .toggle-switch-input:disabled) > .toggle-switch-label-wrapper > .label-view > .label-text",
        "&:has(> .toggle-switch-control > .toggle-switch-input:disabled) > .toggle-switch-label-wrapper > .label-view > .label-text .label-icon",
        "&:has(> .toggle-switch-control > .toggle-switch-input:disabled) > .toggle-switch-label-wrapper > .label-view > .label-description"
      ) {
        color(colorDisabled)
      }
      selector(
        "&:has(> .toggle-switch-control > .toggle-switch-input:disabled) > .toggle-switch-label-wrapper > .label-view > .label-text .label-optional-flag"
      ) {
        display(.none)
      }
      descendant(".toggle-switch-input") {
        position(.absolute)
        top(0)
        left(0)
        width(perc(100))
        height(perc(100))
        margin(0)
        opacity(0)
        zIndex(zIndexAboveContent)
        cursor(cursorBase)
        pseudoClass(.disabled) {
          cursor(cursorNotAllowed)
          nextSibling(".toggle-switch-switch") {
            backgroundColor(backgroundColorDisabled)
            borderColor(borderColorDisabled)
            cursor(cursorNotAllowed)
            opacity(opacityMedium).important()
          }
        }
        pseudoClass(.checked) {
          selector("+ .toggle-switch-switch .toggle-switch-grip") {
            insetInlineStart(spacingToggleSwitchGripEnd).important()
          }
        }
        pseudoClass(.checked, .not(.disabled)) {
          nextSibling(".toggle-switch-switch") {
            backgroundColor(backgroundColorInputBinaryChecked).important()
          }
        }
        pseudoClass(.focusVisible) {
          nextSibling(".toggle-switch-switch") {
            borderColor(borderColorInputBinaryFocus).important()
            outline(borderWidthThick, .solid, borderColorBlueFocus).important()
            outlineOffset(borderWidthBase).important()
          }
        }
        pseudoClass(.hover, .not(.disabled)) {
          nextSibling(".toggle-switch-switch") {
            borderColor(borderColorInputBinaryHover).important()
          }
        }
      }
      descendant(".toggle-switch-switch") {
        position(.relative)
        display(.inlineBlock)
        pointerEvents(.none)
        flexShrink(0)
        width(widthToggleSwitch)
        height(heightToggleSwitch)
        minWidth(minWidthToggleSwitch)
        minHeight(minHeightToggleSwitch)
        backgroundColor(backgroundColorInteractive)
        border(borderWidthBase, .solid, borderColorInputBinary)
        borderRadius(borderRadiusPill)
        transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
        cursor(cursorBase)
        media(prefersReducedMotion(.reduce)) { transition(.none).important() }
      }
      descendant(".toggle-switch-grip") {
        position(.absolute)
        top(perc(50))
        insetInlineStart(spacingToggleSwitchGripStart)
        transform(translateY(perc(-50)))
        width(minSizeToggleSwitchGrip)
        height(minSizeToggleSwitchGrip)
        backgroundColor(colorInvertedFixed)
        borderRadius(borderRadiusCircle)
        transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
        media(prefersReducedMotion(.reduce)) { transition(.none).important() }
        // Its edge a border, never a shadow: only what floats casts one.
        border(borderWidthBase, .solid, borderColorBase)
      }
    }
  }
  }
#endif

#if CLIENT
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  private class ToggleSwitchInstance: @unchecked Sendable {
    private var toggleSwitch: DOM.Element
    private var input: DOM.Element?

    init(toggleSwitch: DOM.Element) {
      self.toggleSwitch = toggleSwitch
      input = toggleSwitch.querySelector(".toggle-switch-input")

      bindEvents()
    }

    private func bindEvents() {
      guard let input else { return }

      // Dispatch custom change event when toggle state changes
      _ = input.addEventListener(.change) { [self] _ in
        let isChecked = (input as? HTML.HTMLInputElement)?.checked ?? false
        let event = CustomEvent(type: "toggle-switch-change", detail: isChecked ? "true" : "false")
        self.toggleSwitch.dispatchEvent(event)
      }
    }
  }

  public class ToggleSwitchHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: ToggleSwitchHydration?
    private var instances: [ToggleSwitchInstance] = []

    public init() {
      hydrateAllToggleSwitches()
    }

    public static func hydrateIfPresent() {
      guard document.querySelector(".toggle-switch-view") != nil else { return }
      if let instance {
        instance.hydrateAllToggleSwitches()
      } else {
        instance = ToggleSwitchHydration()
      }
    }

    private func hydrateAllToggleSwitches() {
      let allToggleSwitches = document.querySelectorAll(".toggle-switch-view")

      for toggleSwitch in allToggleSwitches {
        if stringEquals(toggleSwitch.dataset["toggleSwitchHydrated"] ?? "", "true") { continue }
        toggleSwitch.dataset["toggleSwitchHydrated"] = "true"
        let instance = ToggleSwitchInstance(toggleSwitch: toggleSwitch)
        instances.append(instance)
      }
    }
  }
#endif
