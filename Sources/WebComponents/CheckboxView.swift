import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import DesignTokens
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

private extension HTML.HTMLInputElement {
  func form(_ value: String?) -> Self {
    guard let value else { return self }
    return form(value)
  }
}

/// A Checkbox is a binary input that can appear by itself or in a multiselect group.
/// Checkboxes can be selected, unselected or in an indeterminate state.
public struct CheckboxView: HTMLContent {
  let id: String
  let name: String
  let value: String
  let form: String?
  let checked: Bool
  let disabled: Bool
  let indeterminate: Bool
  let inline: Bool
  let hideLabel: Bool
  let status: ValidationStatus
  let required: Bool
  /// What the form's own validation says when a required box is unticked.
  let messages: ConstraintMessages
  let labelContent: [DOM.Node]
  let descriptionContent: [DOM.Node]
  let afterLabelContent: [DOM.Node]
  let `class`: String
  let labelFontWeight: CSS.FontWeight
  let labelFontSize: CSS.Length
  /// The box's accessible name where it differs from its label's words: a
  /// list's "select all" box, whose label is hidden.
  let ariaLabel: String?

  public enum ValidationStatus: String, Sendable {
    case `default`
    case error
  }

  public init(
    id: String,
    name: String,
    value: String = "1",
    form: String? = nil,
    checked: Bool = false,
    disabled: Bool = false,
    indeterminate: Bool = false,
    inline: Bool = false,
    hideLabel: Bool = false,
    status: ValidationStatus = .default,
    required: Bool = false,
    messages: ConstraintMessages = ConstraintMessages(),
    class: String = "",
    labelFontWeight: CSS.FontWeight = fontWeightNormal,
    labelFontSize: CSS.Length = fontSizeMedium16,
    ariaLabel: String? = nil,
    @HTMLBuilder label: () -> [DOM.Node],
    @HTMLBuilder description: () -> [DOM.Node] = { [] },
    @HTMLBuilder afterLabel: () -> [DOM.Node] = { [] }
  ) {
    self.id = id
    self.name = name
    self.value = value
    self.form = form
    self.checked = checked
    self.disabled = disabled
    self.indeterminate = indeterminate
    self.inline = inline
    self.hideLabel = hideLabel
    self.status = status
    self.required = required
    self.messages = messages
    self.`class` = `class`
    self.labelFontWeight = labelFontWeight
    self.labelFontSize = labelFontSize
    self.ariaLabel = ariaLabel
    self.labelContent = label()
    self.descriptionContent = description()
    self.afterLabelContent = afterLabel()
  }

  public init(
  id: String,
  name: String,
  value: Bool,
  form: String? = nil,
  checked: Bool = false,
  disabled: Bool = false,
  indeterminate: Bool = false,
  inline: Bool = false,
  hideLabel: Bool = false,
  status: ValidationStatus = .default,
  required: Bool = false,
  messages: ConstraintMessages = ConstraintMessages(),
  class: String = "",
  labelFontWeight: CSS.FontWeight = fontWeightNormal,
  labelFontSize: CSS.Length = fontSizeMedium16,
  @HTMLBuilder label: () -> [DOM.Node],
  @HTMLBuilder description: () -> [DOM.Node] = { [] },
  @HTMLBuilder afterLabel: () -> [DOM.Node] = { [] }
  ) {
    self.init(
      id: id,
      name: name,
      value: value ? "true" : "false",
      form: form,
      checked: checked,
      disabled: disabled,
      indeterminate: indeterminate,
      inline: inline,
      hideLabel: hideLabel,
      status: status,
      required: required,
      messages: messages,
      class: `class`,
      labelFontWeight: labelFontWeight,
      labelFontSize: labelFontSize,
      label: label,
      description: description,
      afterLabel: afterLabel
    )
  }

  public func build() -> DOM.Node {
    let hasDescription = !descriptionContent.isEmpty
    let hasAfterLabel = !afterLabelContent.isEmpty
    let descriptionID = hasDescription ? "\(id)-description" : nil

    var checkboxInput = input()
      .type(.checkbox)
      .id(id)
      .value(value)
      .form(form)
      .checked(checked)
      .disabled(disabled)
      .required(required)
      .ariaDescribedby(descriptionID)
      .class("checkbox-input")
    if !stringIsEmpty(name) {
      checkboxInput = checkboxInput.name(name)
    }
    if let ariaLabel {
      checkboxInput = checkboxInput.ariaLabel(ariaLabel)
    }
    for (name, message) in messages.dataAttributes {
      checkboxInput = checkboxInput.data(name, message)
    }

    return div {
      span {
        checkboxInput
          .style {
            selector("&") {
              position(.absolute)
              top(0)
              left(0)
              width(perc(100))
              height(perc(100))
              margin(0)
              opacity(0)
              zIndex(zIndexAboveContent)
              cursor(.pointer)
            }
            pseudoClass(.disabled) {
              cursor(cursorNotAllowed)
              nextSibling(".checkbox-icon") {
                backgroundColor(backgroundColorDisabledSubtle)
                borderColor(borderColorDisabled)
              }
            }
            pseudoClass(.enabled) {
              nextSibling(".checkbox-icon[data-status='error']") {
                borderColor(borderColorRed)
              }
            }
            pseudoClass(.checked) {
              nextSibling(".checkbox-icon") {
                pseudoElement(.before) {
                  opacity(1).important()
                  transform(translate(perc(-50), perc(-60)), rotate(deg(45)), scale(1)).important()
                }
              }
            }
            pseudoClass(.indeterminate) {
              nextSibling(".checkbox-icon") {
                backgroundColor(backgroundColorInputBinaryChecked).important()
                borderColor(borderColorInputBinaryChecked).important()
                pseudoElement(.before) {
                  opacity(1).important()
                  width(px(10)).important()
                  height(px(2)).important()
                  border(.none).important()
                  backgroundColor(colorOnSolid).important()
                  transform(translate(perc(-50), perc(-50)), scale(1)).important()
                }
              }
            }
            pseudoClass(.checked) {
              nextSibling(".checkbox-icon") {
                backgroundColor(backgroundColorInputBinaryChecked).important()
                borderColor(borderColorInputBinaryChecked).important()
              }
            }
            pseudoClass(.checked, .disabled) {
              nextSibling(".checkbox-icon") {
                backgroundColor(backgroundColorDisabledSubtle).important()
                borderColor(borderColorDisabled).important()
                pseudoElement(.before) {
                  borderRightColor(colorDisabled).important()
                  borderBottomColor(colorDisabled).important()
                }
              }
            }
            pseudoClass(.indeterminate, .disabled) {
              nextSibling(".checkbox-icon") {
                backgroundColor(backgroundColorDisabledSubtle).important()
                borderColor(borderColorDisabled).important()
                pseudoElement(.before) { backgroundColor(colorDisabled).important() }
              }
            }
            // A crisp ring for the keyboard only, as a text field has: no glow,
            // and nothing left behind on a box that was clicked.
            pseudoClass(.focusVisible) {
              nextSibling(".checkbox-icon") {
                borderColor(borderColorInputBinaryFocus).important()
                outline(borderWidthBase, .solid, borderColorBlueFocus).important()
                outlineOffset(px(0)).important()
              }
            }
            pseudoClass(.enabled, .hover) {
              nextSibling(".checkbox-icon") { borderColor(borderColorInputBinary).important() }
            }
            pseudoClass(.enabled, .hover, .checked) {
              nextSibling(".checkbox-icon") {
                backgroundColor(backgroundColorInputBinaryChecked).important()
                borderColor(borderColorInputBinaryCheckedHover).important()
              }
            }
            pseudoClass(.enabled, .active) {
              nextSibling(".checkbox-icon") {
                backgroundColor(backgroundColorInteractiveSubtleActive).important()
                borderColor(borderColorInputBinary).important()
              }
            }
            pseudoClass(.enabled, .active, .checked) {
              nextSibling(".checkbox-icon") {
                backgroundColor(backgroundColorInputBinaryChecked).important()
                borderColor(borderColorInputBinaryCheckedActive).important()
              }
            }
          }

        span()
          .class("checkbox-icon")
          .data("status", status.rawValue)
          .data("indeterminate", indeterminate)
          .style {
            selector("&") {
              display(.inlineBlock)
              position(.relative)
              pointerEvents(.none)
              width(minSizeInputBinary)
              height(minSizeInputBinary)
              borderRadius(borderRadiusMinimal)
              flexShrink(0)
              backgroundColor(backgroundColorBase)
              border(borderWidthBase, .solid, borderColorInputBinary)
            }
            pseudoElement(.before) {
              content("\"\"")
              position(.absolute)
              top(perc(50))
              left(perc(50))
              pointerEvents(.none)
              opacity(0)
            }
            selector("&[data-indeterminate='true']::before") {
              width(px(10))
              height(px(2))
              backgroundColor(colorOnSolid)
              transform(translate(perc(-50), perc(-50)), scale(1))
            }
            selector("&[data-indeterminate='false']::before") {
              width(px(5))
              height(px(10))
              borderRight(px(2), .solid, colorOnSolid)
              borderBottom(px(2), .solid, colorOnSolid)
              transform(translate(perc(-50), perc(-60)), rotate(deg(45)), scale(1))
            }
          }
      }
      .class("checkbox-icon-wrapper")
      .style {
        selector("&") {
          display(.inlineFlex)
          position(.relative)
          verticalAlign(.middle)
        }
      }

      div {
        LabelView(
          visuallyHidden: hideLabel,
          inputID: id,
          descriptionID: hasDescription ? descriptionID : nil,
          disabled: false,
          labelFontWeight: labelFontWeight,
          labelFontSize: labelFontSize
        ) {
          labelContent
        } description: {
          if hasDescription {
            descriptionContent
          }
        }

        if hasAfterLabel {
          div {
            afterLabelContent
          }
          .class("checkbox-after-label")
          .style {
            selector("&") { display(.block) }
          }
        }
      }
      .class("checkbox-label-wrapper")
    }
    .class(stringIsEmpty(`class`) ? "checkbox-view" : "checkbox-view \(`class`)")
    .data("inline", inline)
    .data("hide-label", hideLabel)
    .data("has-after-label", hasAfterLabel)
    .style {
      selector("&") {
        display(.flex)
        alignItems(.center)
        position(.relative)
      }
      selector("&[data-inline='true']") { display(.inlineFlex) }
      selector("&[data-inline='false']") {
        minHeight(minSizeInputBinary)
        marginBlockEnd(spacing8)
      }
      selector("&[data-hide-label='true'][data-has-after-label='false']") { justifyContent(.center) }
      selector("&:not([data-hide-label='true']), &[data-has-after-label='true']") { gap(spacing8) }
      selector("&[data-inline='true']:not([data-hide-label='true']), &[data-inline='true'][data-has-after-label='true']") {
        marginInlineEnd(spacing16)
      }
      selector("&[data-inline='true']:last-child") { marginInlineEnd(0).important() }
      selector("&[data-inline='false']:last-child") { marginBlockEnd(0).important() }
      selector(
        "&:has(> .checkbox-icon-wrapper > .checkbox-input:disabled) > .checkbox-label-wrapper > .label-view > .label-text",
        "&:has(> .checkbox-icon-wrapper > .checkbox-input:disabled) > .checkbox-label-wrapper > .label-view > .label-text .label-icon",
        "&:has(> .checkbox-icon-wrapper > .checkbox-input:disabled) > .checkbox-label-wrapper > .label-view > .label-description"
      ) {
        color(colorDisabled)
      }
      selector(
        "&:has(> .checkbox-icon-wrapper > .checkbox-input:disabled) > .checkbox-label-wrapper > .label-view > .label-text .label-optional-flag"
      ) {
        display(.none)
      }
    }
  }
}

#if CLIENT
  import WebAPIs

  /// CLIENT factory for creating CheckboxView DOM elements dynamically.
  public enum CheckboxFactory {
    /// Creates a CheckboxView DOM element matching the server-rendered CheckboxView.
    public static func createElement(
      id: String,
      name: String,
      value: String = "1",
      form: String? = nil,
      checked: Bool = false,
      disabled: Bool = false,
      indeterminate: Bool = false,
      inline: Bool = false,
      hideLabel: Bool = false,
      status: CheckboxView.ValidationStatus = .default,
      class: String = "",
      labelFontWeight: CSS.FontWeight = fontWeightNormal,
      labelFontSize: CSS.Length = fontSizeMedium16,
      title: String = ""
    ) -> DOM.Element {
      let view = CheckboxView(
        id: id,
        name: name,
        value: value,
        form: form,
        checked: checked,
        disabled: disabled,
        indeterminate: indeterminate,
        inline: inline,
        hideLabel: hideLabel,
        status: status,
        class: `class`,
        labelFontWeight: labelFontWeight,
        labelFontSize: labelFontSize,
        label: { title }
      )
      return renderDetachedElement(view.render())
    }
  }
#endif
