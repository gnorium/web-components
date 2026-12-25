import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import DesignTokens
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

/// A Label provides a descriptive title for an input or form field.
/// Every input or form field must have an associated label for accessibility.
public struct LabelView: HTMLContent {
  let icon: String?
  let optional: Bool
  let optionalFlag: String
  /// What stands after the label's text (and its "(optional)"), before
  /// its tooltip: a record page's reference marks. Not label text.
  let labelMarks: [DOM.Node]
  let visuallyHidden: Bool
  let isLegend: Bool
  let inputID: String?
  let labelID: String?
  let isLabelable: Bool
  let descriptionID: String?
  let disabled: Bool
  let labelContent: [DOM.Node]
  let descriptionContent: [DOM.Node]
  let `class`: String
  let labelFontWeight: CSS.FontWeight
  let labelFontSize: CSS.Length
  let tooltip: String?

  public init(
    icon: String? = nil,
    optional: Bool = false,
    optionalFlag: String = "(optional)",
    labelMarks: [DOM.Node] = [],
    visuallyHidden: Bool = false,
    isLegend: Bool = false,
    inputID: String? = nil,
    descriptionID: String? = nil,
    disabled: Bool = false,
    labelFontWeight: CSS.FontWeight = fontWeightSemiBold,
    labelFontSize: CSS.Length = fontSizeMedium16,
    tooltip: String? = nil,
    class: String = "",
    labelID: String? = nil,
    isLabelable: Bool = true,
    @HTMLBuilder label: () -> [DOM.Node],
    @HTMLBuilder description: () -> [DOM.Node] = { [] }
  ) {
    self.icon = icon
    self.optional = optional
    self.optionalFlag = optionalFlag
    self.labelMarks = labelMarks
    self.visuallyHidden = visuallyHidden
    self.isLegend = isLegend
    self.inputID = inputID
    self.labelID = labelID
    self.isLabelable = isLabelable
    self.descriptionID = descriptionID
    self.disabled = disabled
    self.labelFontWeight = labelFontWeight
    self.labelFontSize = labelFontSize
    self.tooltip = tooltip
    self.`class` = `class`
    self.labelContent = label()
    self.descriptionContent = description()
  }

  /// The info icon beside the label: a tooltip's control, as tall as the
  /// label's 26px line.
  private var infoIconSize: CSS.Length { lineHeightMedium26 }

  public func build() -> DOM.Node {
    let hasDescription = !descriptionContent.isEmpty
    let rootClass = stringIsEmpty(`class`)
      ? (visuallyHidden ? "label-view visually-hidden" : "label-view")
      : (visuallyHidden ? "label-view visually-hidden \(`class`)" : "label-view \(`class`)")
    let root: HTML.HTMLElement

    if isLegend {
      let legendText: HTML.HTMLSpanElement = {
        var el = span {
          if let iconValue = icon {
            span { iconValue }
              .class("label-icon")
              .ariaHidden(true)
          }

          labelContent

          if optional {
            span { " \(optionalFlag)" }
              .class("label-optional-flag")
          }

          labelMarks

          // After "(optional)", as every other field draws it.
          if let tooltip {
            TooltipView(tooltip: tooltip) { IconView(icon: { size in InfoIconView(size: size) }, size: infoIconSize) }
          }
        }
        .class("label-text")
        if let labelID, !stringIsEmpty(labelID) {
          el = el.id(labelID)
        }
        return el
      }()

      root = legend {
        legendText

        if hasDescription {
          span { descriptionContent }
            .class("label-description")
            .id(descriptionID ?? "")
        }
      }
    } else {
      root = div {
        if isLabelable, let forID = inputID, !stringIsEmpty(forID) {
          span {
            let labelControl: HTML.HTMLLabelElement = {
              var el = label {
                if let iconValue = icon {
                  span { iconValue }
                    .class("label-icon")
                    .ariaHidden(true)
                }

                labelContent

                if optional {
                  span { " \(optionalFlag)" }
                    .class("label-optional-flag")
                }
              }
              .for(forID)
              .class("label-control")
              if let labelID, !stringIsEmpty(labelID) {
                el = el.id(labelID)
              }
              return el
            }()
            labelControl

            labelMarks

            if let tooltip {
              TooltipView(tooltip: tooltip) { IconView(icon: { size in InfoIconView(size: size) }, size: infoIconSize) }
            }
          }
          .class("label-text")
        } else {
          span {
            if let labelID, !stringIsEmpty(labelID) {
              span {
                if let iconValue = icon {
                  span { iconValue }
                    .class("label-icon")
                    .ariaHidden(true)
                }

                labelContent

                if optional {
                  span { " \(optionalFlag)" }
                    .class("label-optional-flag")
                }
              }
              .id(labelID)
              .class("label-control")
            } else {
              if let iconValue = icon {
                span { iconValue }
                  .class("label-icon")
                  .ariaHidden(true)
              }

              labelContent

              if optional {
                span { " \(optionalFlag)" }
                  .class("label-optional-flag")
              }
            }

            labelMarks

            if let tooltip {
              TooltipView(tooltip: tooltip) { IconView(icon: { size in InfoIconView(size: size) }, size: infoIconSize) }
            }
          }
          .class("label-text")
        }

        if hasDescription {
          span { descriptionContent }
            .class("label-description")
            .id(descriptionID ?? "")
        }
      }
    }

    // Each configuration its own selector: the stylesheet keeps one rule per
    // selector, so rules that differed by parameter under one shared
    // selector let whichever label was built last set every label's size,
    // weight and color.
    return root
      .class(rootClass)
      .data("label-size", labelFontSize.value)
      .data("label-weight", labelFontWeight.value)
      .data("disabled", disabled)
      .style {
        selector("&") {
          display(.flex)
          flexDirection(.column)
          gap(spacing4)
        }
        selector("&.visually-hidden") {
          position(.absolute)
          width(px(1))
          height(px(1))
          margin(px(-1))
          padding(0)
          overflow(.hidden)
          clip(rect(px(0), px(0), px(0), px(0)))
          whiteSpace(.nowrap)
          borderWidth(0)
        }
        descendant(".label-text") {
          display(.flex)
          alignItems(.center)
          // Words to the tight info icon: the icon has no room of its own.
          gap(spacing8)
          fontFamily(typographyFontSans)
          lineHeight(lineHeightMedium26)
          color(colorBase)
        }
        descendant(".label-control") {
          display(.inlineFlex)
          alignItems(.center)
          gap(spacing8)
        }
        // Its own text only, not a label nested inside it.
        selector("&[data-label-size='\(labelFontSize.value)'] > .label-text") {
          fontSize(labelFontSize)
        }
        selector("&[data-label-weight='\(labelFontWeight.value)'] > .label-text") {
          fontWeight(labelFontWeight)
        }
        descendant(".label-icon") {
          display(.inlineFlex)
          alignItems(.center)
          justifyContent(.center)
          // As tall as the label's 26px line.
          width(sizeIconSmall)
          height(sizeIconSmall)
          color(colorSubtle)
          flexShrink(0)
        }
        descendant(".label-optional-flag") {
          color(colorSubtle)
          fontWeight(fontWeightNormal)
        }
        descendant(".label-description") {
          display(.block)
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightSmall22)
          color(colorSubtle)
          fontWeight(fontWeightNormal)
        }
        selector(
          "&[data-disabled='true'] > .label-text",
          "&[data-disabled='true'] > .label-text .label-icon",
          "&[data-disabled='true'] > .label-description"
        ) {
          color(colorDisabled)
        }
        selector(
          "&[data-disabled='true'] > .label-text .label-optional-flag",
          ":where([data-disabled-region='true']) & .label-optional-flag"
        ) {
          display(.none)
        }
      }
  }
}

#if CLIENT
  import WebAPIs

  /// CLIENT factory for creating LabelView DOM elements dynamically.
  public enum LabelFactory {
    /// Creates a LabelView DOM element matching the server-rendered LabelView.
    public static func createElement(
      icon: String? = nil,
      optional: Bool = false,
      optionalFlag: String = "(optional)",
      visuallyHidden: Bool = false,
      isLegend: Bool = false,
      inputID: String? = nil,
      descriptionID: String? = nil,
      disabled: Bool = false,
      labelFontWeight: CSS.FontWeight = fontWeightSemiBold,
      labelFontSize: CSS.Length = fontSizeMedium16,
      class: String = "",
      labelID: String? = nil,
      isLabelable: Bool = true,
      title: String = "",
      description: String = ""
    ) -> DOM.Element {
      let view = LabelView(
        icon: icon,
        optional: optional,
        optionalFlag: optionalFlag,
        visuallyHidden: visuallyHidden,
        isLegend: isLegend,
        inputID: inputID,
        descriptionID: descriptionID,
        disabled: disabled,
        labelFontWeight: labelFontWeight,
        labelFontSize: labelFontSize,
        class: `class`,
        labelID: labelID,
        isLabelable: isLabelable,
        label: { title },
        description: { description }
      )
      return renderDetachedElement(view.render())
    }
  }
#endif
