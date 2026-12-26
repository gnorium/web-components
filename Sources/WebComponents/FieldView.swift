#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
import EmbeddedSwiftUtilities
  import Foundation
  import HTMLBuilder
  import WebTypes

  /// A form field with a label, an input or control, and an optional validation message.
  /// Provides features for building accessible form fields to collect user input.
  public struct FieldView: HTMLContent {
    let id: String
    let labelIcon: String?
    let optional: Bool
    let optionalFlag: String
    let hideLabel: Bool
    let isFieldset: Bool
    let disabled: Bool
    let status: ValidationStatus
    let labelContent: [DOM.Node]
    let descriptionContent: [DOM.Node]
    let inputContent: [DOM.Node]
    let helpTextContent: [DOM.Node]
    let messages: ValidationMessages
    let `class`: String
    let labelFontWeight: CSS.FontWeight
    /// Guidance that belongs to the field but not under it. Help text
    /// pushes every later field down the page to say something a reader
    /// needs once; a tooltip is there when it is wanted and gone when it
    /// is not. Same affordance DropdownView already offers.
    let tooltip: String?
    let labelFontSize: CSS.Length
    let labelID: String?
    let isLabelable: Bool

    public enum ValidationStatus: String, Sendable {
      case `default`
      case error
      case warning
      case success
    }

    public struct ValidationMessages: Sendable {
      let error: String?
      let warning: String?
      let success: String?

      public init(error: String? = nil, warning: String? = nil, success: String? = nil) {
        self.error = error
        self.warning = warning
        self.success = success
      }
    }

    public init(
      id: String = "",
      labelIcon: String? = nil,
      optional: Bool = false,
      optionalFlag: String = "(optional)",
      hideLabel: Bool = false,
      isFieldset: Bool = false,
      disabled: Bool = false,
      status: ValidationStatus = .default,
      messages: ValidationMessages = ValidationMessages(),
      labelFontWeight: CSS.FontWeight = fontWeightSemiBold,
      labelFontSize: CSS.Length = fontSizeMedium16,
      tooltip: String? = nil,
      class: String = "",
      labelID: String? = nil,
      isLabelable: Bool = true,
      @HTMLBuilder label: () -> [DOM.Node],
      @HTMLBuilder description: () -> [DOM.Node] = { [] },
      @HTMLBuilder input: () -> [DOM.Node],
      @HTMLBuilder helpText: () -> [DOM.Node] = { [] }
    ) {
      self.id = id
      self.labelIcon = labelIcon
      self.optional = optional
      self.optionalFlag = optionalFlag
      self.hideLabel = hideLabel
      self.isFieldset = isFieldset
      self.disabled = disabled
      self.status = status
      self.messages = messages
      self.labelFontWeight = labelFontWeight
      self.tooltip = tooltip
      self.labelFontSize = labelFontSize
      self.`class` = `class`
      self.labelID = labelID
      self.isLabelable = isLabelable
      self.labelContent = label()
      self.descriptionContent = description()
      self.inputContent = input()
      self.helpTextContent = helpText()
    }

    public func build() -> DOM.Node {
      let hasDescription = !descriptionContent.isEmpty
      let hasHelpText = !helpTextContent.isEmpty
      let descriptionID = hasDescription ? "\(id)-description" : nil
      let helpTextID = hasHelpText ? "\(id)-help-text" : nil
      let validationMessageID =
        (status == .error && messages.error != nil && !id.isEmpty)
        ? "\(id)\(FieldValidationARIA.validationMessageSuffix)"
        : nil
      let describedByIDs: [String] = [
        !id.isEmpty ? descriptionID : nil,
        !id.isEmpty ? helpTextID : nil,
        validationMessageID,
      ].compactMap { $0 }
      // A form that validates itself draws messages on the client.
      FieldValidationMessageView.preloadStyleSheet()

      if isFieldset {
        let group = fieldset {
          LabelView(
            icon: labelIcon,
            optional: optional,
            optionalFlag: optionalFlag,
            visuallyHidden: hideLabel,
            isLegend: true,
            descriptionID: descriptionID,
            disabled: disabled,
            labelFontWeight: labelFontWeight,
            labelFontSize: labelFontSize,
            tooltip: tooltip,
            labelID: labelID
          ) {
            labelContent
          } description: {
            if hasDescription {
              descriptionContent
            }
          }

          div {
            inputContent
          }
          .class("field-input-wrapper")

          if hasHelpText {
            div { helpTextContent }
              .class("field-help-text")
              .id(helpTextID ?? "")
              .data("disabled", disabled)
          }

          // Named as the client names the message it draws for the control
          // (`FieldValidationHydration`): "<id>-validation-message".
          if status == .error, let errorMsg = messages.error {
            FieldValidationMessageView(id: stringIsEmpty(id) ? "" : "\(id)-validation-message", status: .error, message: errorMsg)
          }

          if status == .warning, let warningMsg = messages.warning {
            FieldValidationMessageView(status: .warning, message: warningMsg)
          }

          if status == .success, let successMsg = messages.success {
            FieldValidationMessageView(status: .success, message: successMsg)
          }
        }
        .class(`class`.isEmpty ? "field-view" : "field-view \(`class`)")
        .disabled(disabled)
        .data("disabled", disabled)
        if !describedByIDs.isEmpty {
          Self.mergeDescribedBy(describedByIDs, onto: group)
        }
        return group.style {
          selector("&") {
            display(.flex)
            flexDirection(.column)
            gap(spacing8)
            margin(0)
            padding(0)
            border(.none)
            minWidth(0)
          }
          // A fieldset's rendered legend sits in its border, outside the
          // flex layout, so the gap never reached it and the label hugged
          // its control. A floated legend escaped that in Chrome but not in
          // Safari, which still drew it as the rendered legend: the Record
          // field's label touched its dropdown. A legend whose box is its
          // children's (`display: contents`) is no rendered legend in any
          // engine: its label line is the fieldset's first flex item, the
          // gap applies, and the legend stays the fieldset's accessible
          // name. A visually hidden legend keeps its own box, which hides it.
          selector("& > legend:not(.visually-hidden)") {
            display(.contents)
          }
          selector("&[data-disabled='true']") { opacity(opacityMedium) }
          descendant(".field-input-wrapper") { display(.block) }
          descendant(".field-help-text") {
            display(.block)
            fontSize(fontSizeMedium16)
            lineHeight(lineHeightSmall22)
            color(colorSubtle)
          }
          selector("& .field-help-text[data-disabled='true']") { color(colorDisabled) }
        }

      } else {
        if !describedByIDs.isEmpty,
          let control = Self.primaryControl(in: inputContent, matchingID: id)
        {
          Self.mergeDescribedBy(describedByIDs, onto: control)
        }
        let resolvedLabelID = labelID ?? (!isLabelable && !id.isEmpty ? "\(id)-label" : nil)
        return div {
          LabelView(
            icon: labelIcon,
            optional: optional,
            optionalFlag: optionalFlag,
            visuallyHidden: hideLabel,
            isLegend: false,
            inputID: (isLabelable && !id.isEmpty) ? id : nil,
            descriptionID: descriptionID,
            disabled: disabled,
            labelFontWeight: labelFontWeight,
            labelFontSize: labelFontSize,
            tooltip: tooltip,
            labelID: resolvedLabelID,
            isLabelable: isLabelable
          ) {
            labelContent
          } description: {
            if hasDescription {
              descriptionContent
            }
          }

          div {
            inputContent
          }
          .class("field-input-wrapper")

          if hasHelpText {
            div { helpTextContent }
              .class("field-help-text")
              .id(helpTextID ?? "")
              .data("disabled", disabled)
          }

          // Named as the client names the message it draws for the control
          // (`FieldValidationHydration`): "<id>-validation-message".
          if status == .error, let errorMsg = messages.error {
            FieldValidationMessageView(id: stringIsEmpty(id) ? "" : "\(id)-validation-message", status: .error, message: errorMsg)
          }

          if status == .warning, let warningMsg = messages.warning {
            FieldValidationMessageView(status: .warning, message: warningMsg)
          }

          if status == .success, let successMsg = messages.success {
            FieldValidationMessageView(status: .success, message: successMsg)
          }
        }
        .class(`class`.isEmpty ? "field-view" : "field-view \(`class`)")
        .data("disabled", disabled)
        .style {
          selector("&") {
            display(.flex)
            flexDirection(.column)
            gap(spacing8)
          }
          selector("&[data-disabled='true']") { opacity(opacityMedium) }
          descendant(".field-input-wrapper") { display(.block) }
          descendant(".field-help-text") {
            display(.block)
            fontSize(fontSizeMedium16)
            lineHeight(lineHeightSmall22)
            color(colorSubtle)
          }
          selector("& .field-help-text[data-disabled='true']") { color(colorDisabled) }
        }

      }
    }

    private static func attributeValue(_ name: String, on element: DOM.Element) -> String? {
      element.attributes.first { $0.0.lowercased() == name }?.1
    }

    private static func isHiddenInput(_ element: DOM.Element) -> Bool {
      element.tag == "input" && attributeValue("type", on: element)?.lowercased() == "hidden"
    }

    private static func isInteractiveControl(_ element: DOM.Element) -> Bool {
      if isHiddenInput(element) { return false }
      if element.tag == "input" || element.tag == "textarea" || element.tag == "select" {
        return true
      }
      if let role = attributeValue("role", on: element)?.lowercased(),
        role == "combobox" || role == "listbox" || role == "textbox"
      {
        return true
      }
      return false
    }

    private static func primaryControl(in nodes: [DOM.Node], matchingID targetID: String) -> DOM.Element? {
      var all: [DOM.Element] = []
      func collect(_ node: DOM.Node) {
        if let element = node as? DOM.Element {
          all.append(element)
          for child in element.children { collect(child) }
        } else if let fragment = node as? DOM.DocumentFragment {
          for child in fragment.children { collect(child) }
        }
      }
      for node in nodes { collect(node) }

      if !targetID.isEmpty {
        if let exact = all.first(where: { !isHiddenInput($0) && attributeValue("id", on: $0) == targetID }) {
          return exact
        }
        let triggerID = "\(targetID)-trigger"
        let inputID = "\(targetID)-input"
        if let paired = all.first(where: {
          guard !isHiddenInput($0), let elementID = attributeValue("id", on: $0) else { return false }
          return elementID == triggerID || elementID == inputID
        }) {
          return paired
        }
      }

      return all.first(where: isInteractiveControl)
    }

    private static func mergeDescribedBy(_ ids: [String], onto element: DOM.Element) {
      guard !ids.isEmpty else { return }
      var lists: [String?] = []
      for (name, value) in element.attributes where name.lowercased() == "aria-describedby" {
        lists.append(value)
      }
      for id in ids {
        lists.append(id)
      }
      guard let merged = FieldValidationARIA.mergedDescribedBy(lists) else { return }
      element.attributes.removeAll { $0.0.lowercased() == "aria-describedby" }
      element.attributes.append(("aria-describedby", merged))
    }
  }
#endif
