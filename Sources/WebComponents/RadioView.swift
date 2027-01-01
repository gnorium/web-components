import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import DesignTokens
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

/// A radio input with label and optional description that supports single selection from a group.
public struct RadioView: HTMLContent {
  let id: String
  let name: String
  let value: String
  /// The form it belongs to where it stands outside it (`form`); nil, its
  /// enclosing one.
  let form: String?
  let checked: Bool
  let inline: Bool
  let disabled: Bool
  let hideLabel: Bool
  let status: ValidationStatus
  let labelContent: [DOM.Node]
  let descriptionContent: [DOM.Node]
  let customInputContent: [DOM.Node]
  let inputAttributes: [(String, String)]
  var `class`: String

  public enum ValidationStatus: String, Sendable {
    case `default`
    case error

    var isError: Bool {
      switch self {
      case .error: return true
      case .default: return false
      }
    }
  }

  public init(
    id: String,
    name: String,
    value: String,
    form: String? = nil,
    checked: Bool = false,
    inline: Bool = false,
    disabled: Bool = false,
    hideLabel: Bool = false,
    status: ValidationStatus = .default,
    inputAttributes: [(String, String)] = [],
    class: String = "",
    @HTMLBuilder label: () -> [DOM.Node],
    @HTMLBuilder description: () -> [DOM.Node] = { [] },
    @HTMLBuilder customInput: () -> [DOM.Node] = { [] }
  ) {
    self.id = id
    self.name = name
    self.value = value
    self.form = form
    self.hideLabel = hideLabel
    self.checked = checked
    self.inline = inline
    self.disabled = disabled
    self.status = status
    self.inputAttributes = inputAttributes
    self.`class` = `class`
    self.labelContent = label()
    self.descriptionContent = description()
    self.customInputContent = customInput()
  }

  public func `class`(_ value: String) -> Self {
    var copy = self
    copy.class = value
    return copy
  }

  public func build() -> DOM.Node {
    let hasDescription = !descriptionContent.isEmpty
    let hasCustomInput = !customInputContent.isEmpty
    let descriptionID = hasDescription && !hideLabel ? "\(id)-description" : nil

    let baseRadio = input()
      .type(.radio)
      .id(id)
      .name(name)
      .value(value)
    var radioInput = (form.map { baseRadio.form($0) } ?? baseRadio)
      .checked(checked)
      .disabled(disabled)
      .ariaDescribedby(descriptionID)
      .class("radio-input")
    for (attrName, attrValue) in inputAttributes {
      radioInput = radioInput.addingAttribute(attrName, attrValue)
    }

    var radioView = div {
      if hasCustomInput {
        customInputContent
      } else {
        radioInput
      }

      span {}
        .class("radio-icon")
        .ariaHidden(true)
        .data("status", status.rawValue)

      div {
        label {
          span {
            for item in labelContent { item }
          }
          .class(hideLabel ? "radio-label-text visually-hidden" : "radio-label-text")
        }
        .for(id)
        .class(hideLabel ? "radio-label visually-hidden" : "radio-label")

        if hasDescription && !hideLabel {
          div {
            for item in descriptionContent { item }
          }
          .class("radio-description")
          .id(descriptionID ?? "")
        }
      }
      .class(hideLabel ? "radio-label-wrapper visually-hidden" : "radio-label-wrapper")
    }
    .class(stringIsEmpty(`class`) ? "radio-view" : "radio-view \(`class`)")
    .data("inline", inline)
    .data("hide-label", hideLabel)

    if status.isError {
      radioView = radioView.data("status", "error")
    }

    return radioView
      .style {
        selector("&") {
          display(.flex)
          alignItems(.center)
          position(.relative)
        }
        selector("&[data-inline='true']") {
          display(.inlineFlex)
        }
        selector("&[data-hide-label='true']") {
          width(minSizeInputBinary)
          height(minSizeInputBinary)
          justifyContent(.center)
        }
        selector("&[data-hide-label='false']") {
          minHeight(minSizeInteractivePointer)
          gap(spacing8)
        }
        descendant(".radio-input") {
          position(.absolute)
          top(0)
          left(0)
          width(perc(100))
          height(perc(100))
          margin(0)
          opacity(0)
          zIndex(zIndexAboveContent)
          cursor(cursorBaseHover)
          pseudoClass(.disabled) {
            cursor(cursorNotAllowed)
            nextSibling(".radio-icon") {
              backgroundColor(backgroundColorDisabled)
              borderColor(borderColorDisabled)
              cursor(cursorNotAllowed)
            }
          }
          pseudoClass(.enabled) {
            nextSibling(".radio-icon[data-status='error']") {
              borderColor(borderColorRed)
            }
          }
          pseudoClass(.checked, .enabled) {
            nextSibling(".radio-icon") {
              backgroundColor(backgroundColorBase).important()
              borderColor(borderColorInputBinaryChecked).important()
              borderWidth(borderWidthInputRadioChecked).important()
            }
          }
          pseudoClass(.focus) {
            nextSibling(".radio-icon") {
              borderColor(borderColorInputBinaryFocus).important()
              outline(borderWidthBase, .solid, borderColorBlueFocus).important()
              outlineOffset(px(0)).important()
            }
          }
          pseudoClass(.hover, .not(.checked), .enabled) {
            nextSibling(".radio-icon") {
              borderColor(borderColorInputBinaryHover).important()
            }
          }
          pseudoClass(.hover, .checked, .enabled) {
            nextSibling(".radio-icon") {
              borderColor(borderColorInputBinaryCheckedHover).important()
            }
          }
          pseudoClass(.active, .checked, .enabled) {
            nextSibling(".radio-icon") {
              borderColor(borderColorInputBinaryCheckedActive).important()
            }
          }
        }
        descendant(".radio-icon") {
          display(.inlineBlock)
          position(.relative)
          width(minSizeInputBinary)
          height(minSizeInputBinary)
          flexShrink(0)
          backgroundColor(backgroundColorBase)
          border(borderWidthBase, .solid, borderColorInputBinary)
          borderRadius(borderRadiusCircle)
          transition(.all, transitionDurationBase, transitionTimingFunctionSystem)
          cursor(cursorBaseHover)
        }
        descendant(".radio-label-wrapper") {
          display(.flex)
          flexDirection(.column)
          gap(spacing4)
          cursor(cursorBaseHover)
          userSelect(.none)
        }
        selector("&:has(> .radio-input:disabled) > .radio-label-wrapper") {
          cursor(cursorNotAllowed)
        }
        descendant(".radio-label-text") {
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightSmall22)
          fontWeight(fontWeightNormal)
          color(colorBase)
        }
        descendant(".radio-description") {
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightSmall22)
          color(colorSubtle)
        }
        selector(
          "&:has(> .radio-input:disabled) > .radio-label-wrapper .radio-label-text",
          "&:has(> .radio-input:disabled) > .radio-label-wrapper .radio-description"
        ) {
          color(colorDisabled)
        }
        descendant(".visually-hidden") {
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
      }

  }
}

#if CLIENT
  import WebAPIs

  /// CLIENT factory for creating RadioView DOM elements dynamically.
  public enum RadioFactory {
    /// Creates a RadioView DOM element matching the server-rendered RadioView.
    public static func createElement(
      id: String,
      name: String,
      value: String,
      checked: Bool = false,
      inline: Bool = false,
      disabled: Bool = false,
      hideLabel: Bool = false,
      status: RadioView.ValidationStatus = .default,
      class: String = "",
      title: String = ""
    ) -> DOM.Element {
      let view = RadioView(
        id: id,
        name: name,
        value: value,
        checked: checked,
        inline: inline,
        disabled: disabled,
        hideLabel: hideLabel,
        status: status,
        class: `class`,
        label: { title }
      )
      return renderDetachedElement(view.render())
    }
  }
#endif
