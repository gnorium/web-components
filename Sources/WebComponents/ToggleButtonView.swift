import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

/// A button that can be toggled on and off with state persistence.
///
/// Unselected (off): `colorBase` label + base surface / subtle border—same language
/// as ColorScheme “Dark”. Selected (on): solid blue fill + inverted label—same as
/// ColorScheme “Light”.
///
/// SERVER + CLIENT: a card the client builds (a streamed or replayed tool
/// call) carries the same switch as the server's.
public struct ToggleButtonView: HTMLContent {
  let label: String
  let icon: DOM.Node?
  let modelValue: Bool
  let weight: ButtonView.ButtonWeight
  let buttonColor: ButtonView.ButtonColor
  let disabled: Bool
  let iconOnly: Bool
  let fullWidth: Bool
  let ariaLabel: String?
  let ariaExpanded: Bool?
  let title: String?
  let indicateSelection: Bool
  let size: ButtonView.ButtonSize
  var `class`: String
  let labelFontWeight: CSS.FontWeight
  /// An icon after the label, like the chevron of a button that opens a
  /// menu (`MenuButtonView`).
  let trailingIcon: DOM.Node?
  /// The button's corner radius: a pill by default; `.circle` makes an
  /// icon-only toggle a true circle.
  let borderRadius: ButtonView.ButtonRadius

  public init<T: HTMLContent>(
    label: String,
    icon: T? = nil,
    modelValue: Bool = false,
    weight: ButtonView.ButtonWeight = .static,
    buttonColor: ButtonView.ButtonColor = .gray,
    disabled: Bool = false,
    iconOnly: Bool = false,
    fullWidth: Bool = false,
    ariaLabel: String? = nil,
    ariaExpanded: Bool? = nil,
    title: String? = nil,
    indicateSelection: Bool = true,
    size: ButtonView.ButtonSize = .medium,
    class: String = "",
    labelFontWeight: CSS.FontWeight = fontWeightNormal,
    trailingIcon: DOM.Node? = nil,
    borderRadius: ButtonView.ButtonRadius = .pill
  ) {
    self.label = label
    self.icon = icon.map { $0.build() }
    self.modelValue = modelValue
    self.weight = weight
    self.buttonColor = buttonColor
    self.disabled = disabled
    self.iconOnly = iconOnly
    self.fullWidth = fullWidth
    self.ariaLabel = ariaLabel
    self.ariaExpanded = ariaExpanded
    self.title = title
    self.indicateSelection = indicateSelection
    self.size = size
    self.class = `class`
    self.labelFontWeight = labelFontWeight
    self.trailingIcon = trailingIcon
    self.borderRadius = borderRadius
  }

  public func build() -> DOM.Node {
    let isIconOnly = iconOnly || (icon != nil && stringIsEmpty(label))
    let fullClass = stringIsEmpty(`class`) ? "toggle-button-view" : stringJoin(["toggle-button-view", `class`], separator: " ")

    var control = ButtonView(
      label: "",
      buttonColor: buttonColor,
      weight: weight,
      size: size,
      disabled: disabled,
      iconOnly: isIconOnly,
      ariaLabel: ariaLabel ?? label,
      fullWidth: fullWidth,
      class: "",
      labelFontWeight: self.labelFontWeight,
      borderRadius: borderRadius
    ) {
      if let icon = icon {
        span { icon }
          .class("button-icon")
          .ariaHidden(true)
          .data("size", size.rawValue)
          .styleSheet {
            selector("&") {
              display(.flex)
              alignItems(.center)
              justifyContent(.center)
            }
            selector("&[data-size='medium']") { height(ButtonView.ButtonSize.medium.iconSize) }
            selector("&[data-size='large']") { height(ButtonView.ButtonSize.large.iconSize) }
          }
      }

      if !stringIsEmpty(label) {
        span { label }
          .class(isIconOnly ? "toggle-button-label-hidden" : "toggle-button-label")
      }

      if let trailingIcon {
        span { trailingIcon }
          .class("toggle-button-trailing-icon")
          .ariaHidden(true)
          .styleSheet {
            selector("&") {
              display(.flex)
              alignItems(.center)
              justifyContent(.center)
            }
          }
      }
    }
    .ariaPressed(modelValue)
    if let ariaExpanded { control = control.ariaExpanded(ariaExpanded) }
    if let title { control = control.title(title) }

    return div {
      control
    }
    .class(fullClass)
    .data("toggle-button", "true")
    .data("full-width", fullWidth)
    .data("indicate-selection", indicateSelection)
    .data("pressed", modelValue)
    .styleSheet {
      selector("&") {
        flexShrink(0)
      }
      selector("&[data-full-width='true']") {
        display(.flex)
      }
      selector("&[data-full-width='false']") {
        display(.inlineFlex)
      }

      // Each state below an enabled toggle's: never a disabled one's, nor
      // one in a part drawn disabled (`DisabledRegion`), which is drawn as
      // a disabled button (`ButtonView`).
      // Off: colorBase (ColorScheme unselected / “Dark”). Gated the same
      // way the ON rule below is—a caller that passes `indicateSelection:
      // false` to keep its own colored base (a permanently solid button
      // that merely toggles WHAT it does, not how it looks) was having its
      // white-on-blue label overridden back to colorBase regardless, which
      // read as black text on a blue pill.
      selector("&[data-indicate-selection='true'][data-pressed='false'] .button-view:not(:disabled):not(:where([data-disabled-region='true']) *)") {
        color(colorBase).important()
      }
      selector("&[data-indicate-selection='true'][data-pressed='false'] .button-view:not(:disabled):not(:where([data-disabled-region='true']) *) .button-label") {
        color(colorBase).important()
      }
      selector("&[data-indicate-selection='true'][data-pressed='false'] .button-view:not(:disabled):not(:where([data-disabled-region='true']) *) .button-icon") {
        color(colorBase).important()
      }

      // On: solid blue pill (ColorScheme selected / “Light”).
      selector("&[data-indicate-selection='true'][data-pressed='true'] .button-view:not(:disabled):not(:where([data-disabled-region='true']) *)") {
        backgroundColor(backgroundColorBlue).important()
        borderColor(backgroundColorBlue).important()
        color(colorOnSolid).important()
      }
      selector("&[data-indicate-selection='true'][data-pressed='true'] .button-view:not(:disabled):not(:where([data-disabled-region='true']) *) .button-label") {
        color(colorOnSolid).important()
      }
      selector("&[data-indicate-selection='true'][data-pressed='true'] .button-view:not(:disabled):not(:where([data-disabled-region='true']) *) .button-icon") {
        color(colorOnSolid).important()
      }
      selector(
        "&[data-indicate-selection='true'][data-pressed='true'] .button-view:hover:not(:disabled):not(:where([data-disabled-region='true']) *)"
      ) {
        backgroundColor(backgroundColorBlueHover).important()
        borderColor(borderColorBlueHover).important()
      }
      selector(
        "&[data-indicate-selection='true'][data-pressed='true'] .button-view:active:not(:disabled):not(:where([data-disabled-region='true']) *)"
      ) {
        backgroundColor(backgroundColorBlueActive).important()
        borderColor(borderColorBlueActive).important()
      }

      descendant(".toggle-button-label-hidden") {
        position(.absolute)
        width(px(1))
        height(px(1))
        padding(0)
        margin(px(-1))
        overflow(.hidden)
        clip(rect(0, 0, 0, 0))
        whiteSpace(.nowrap)
        borderWidth(0)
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

  private class ToggleButtonInstance: @unchecked Sendable {
    private var button: DOM.Element
    private var modelValue: Bool = false

    var isConnected: Bool { button.isConnected }

    init(button: DOM.Element) {
      self.button = button

      if let pressed = button.getAttribute(data("pressed")) {
        modelValue = stringEquals(pressed, "true")
      }

      bindEvents()
    }

    private func bindEvents() {
      // Enter and Space press the native <button>, which clicks it: a
      // keydown handler of its own toggled twice, back to where it was.
      _ = button.addEventListener(.click) { [self] _ in
        self.toggle()
      }
    }

    private func toggle() {
      guard button.querySelector("button")?.hasAttribute("disabled") != true else { return }
      if let pressed = button.getAttribute(data("pressed")) {
        modelValue = stringEquals(pressed, "true")
      }

      modelValue.toggle()
      button.setAttribute(data("pressed"), modelValue ? "true" : "false")
      button.querySelector("button")?.setAttribute(.ariaPressed, modelValue ? true : false)

      let event = CustomEvent(type: "toggle-button-update", detail: modelValue ? "true" : "false", bubbles: true)
      button.dispatchEvent(event)
    }
  }

  public class ToggleButtonHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: ToggleButtonHydration?
    private var instances: [ToggleButtonInstance] = []

    /// Number of currently retained toggle controllers (diagnostic counter).
    public static var activeCount: Int {
      instance?.instances.count ?? 0
    }

    public init(in root: DOM.Element = document.body) {
      hydrateAllToggleButtons(in: root)
    }

    public static func hydrateIfPresent() {
      guard document.querySelector(".toggle-button-view") != nil else { return }
      if let existing = instance {
        existing.hydrateAllToggleButtons(in: document.body)
      } else {
        instance = ToggleButtonHydration()
      }
    }

    /// Drops controllers whose toggle root has been detached from the document.
    public static func pruneDisconnected() {
      instance?.instances.removeAll { !$0.isConnected }
    }

    /// The toggles at or under `root`—a control or fragment swapped in after
    /// the page's own pass—join the page's.
    public static func hydrate(in root: DOM.Element) {
      if let instance {
        instance.hydrateAllToggleButtons(in: root)
      } else {
        instance = ToggleButtonHydration(in: root)
      }
    }

    private func hydrateOne(_ button: DOM.Element) {
      // Readers and other fragments can arrive after the document's first
      // hydration pass. Mark each binding so a later pass wires only those
      // new controls, rather than making every existing toggle fire twice.
      guard !stringEquals(button.getAttribute(data("toggle-hydrated")) ?? "", "true") else { return }
      button.setAttribute(data("toggle-hydrated"), "true")
      let instance = ToggleButtonInstance(button: button)
      instances.append(instance)
    }

    private func hydrateAllToggleButtons(in root: DOM.Element) {
      Self.pruneDisconnected()
      if stringEquals(root.getAttribute(data("toggle-button")) ?? "", "true") {
        hydrateOne(root)
      }
      for button in root.querySelectorAll("[data-toggle-button=\"true\"]") {
        hydrateOne(button)
      }
    }
  }
#endif
