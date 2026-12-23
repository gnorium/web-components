import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

/// Shows the raw chat-template source; pressed while raw mode is visible.
/// SERVER + CLIENT: a streamed or replayed Computorium session carries it too.
public struct RawToggleButtonView: HTMLContent {
  let pressed: Bool
  let disabled: Bool
  let `class`: String

  public init(pressed: Bool = false, disabled: Bool = false, class: String = "") {
    self.pressed = pressed
    self.disabled = disabled
    self.class = `class`
  }

  public func build() -> DOM.Node {
    let view = ToggleButtonView(
      label: "Raw",
      icon: IconView(icon: { s in CodeIconView(size: s) }, size: ButtonView.ButtonSize.medium.iconSize),
      modelValue: pressed, weight: .subtle, buttonColor: .gray,
      disabled: disabled, iconOnly: true,
      ariaLabel: "Raw", size: .medium,
      class: stringIsEmpty(`class`) ? "raw-toggle-button-view" : "raw-toggle-button-view \(`class`)"
    ).build()
    return (view as? DOM.Element)?.addingAttribute("title", "Raw") ?? view
  }
}
