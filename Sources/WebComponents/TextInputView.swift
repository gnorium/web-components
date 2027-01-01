import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

/// A form element that lets users input and edit a single-line text value.
public struct TextInputView: HTMLContent {
  let id: String
  let name: String
  let placeholder: String
  let value: String
  let type: InputType
  let status: ValidationStatus
  let disabled: Bool
  let readonly: Bool
  let required: Bool
  let clearable: Bool
  let startIcon: String?
  /// Text that stands at the start of the field, inside it and never part
  /// of its value: a typed Value's number, "1." (user, 2026-11-02), sans
  /// and subtle as a tree row's number, with the "." after it. Nil for none.
  let prefix: String?
  /// More classes on the prefix: what the page reads it as, as
  /// TextAreaView's `prefixClass`.
  let prefixClass: String
  /// Text that stands at the end of the field, inside it and never part of
  /// its value, as TextAreaView's `suffix`: sans and subtle, the value kept
  /// clear of it by its advance in the sans (`SansAdvance`). Nil for none.
  let suffix: String?
  /// More classes on the suffix: what the page reads it as.
  let suffixClass: String
  /// A control at the very end of the field, inside it and after its
  /// suffix, as TextAreaView's `endControl`: a line high and a line wide,
  /// its own cursor and its own click. It takes an end icon's place and a
  /// clear button's: a field has one of the three. Empty for none.
  let endControl: [DOM.Node]
  /// Its end control right after its value and not at the field's end, as
  /// a link's icon follows the link's text (user, 2026-11-11: at the end
  /// "it just gets missed"): the value is written again, unseen, to take
  /// its width (`.text-input-value-mirror`, kept in step as it is typed,
  /// `TextInputHydration.mirror`). A value longer than the field leaves the
  /// control at the field's end.
  let endControlFollowsValue: Bool
  let endIcon: String?
  let inputFontSize: CSS.Length
  let labelText: String
  let tooltip: String?
  let fullWidth: Bool
  let `class`: String
  let min: Int?
  let max: Int?
  /// The `step` granularity: for a time or `datetime-local` input, in
  /// seconds (1 takes seconds; the browser's default is 60).
  let step: Int?
  /// The id of the form it submits with, when it sits outside that form.
  let form: String?
  /// The virtual keyboard it asks for; `.none` for a field filled through a
  /// control of the page's own.
  let inputMode: HTML.InputMode?
  /// The standard `autocomplete` token: what a password manager or the
  /// browser may fill (`.currentPassword`, `.newPassword`, `.email`).
  let autocomplete: HTML.Input.Autocomplete?
  /// `minlength` and `maxlength`, counted as the browser counts them.
  let minLength: Int?
  let maxLength: Int?
  /// A regular expression the whole value must match.
  let pattern: String?
  /// The id of the control this one repeats (a confirmation): the form's
  /// own validation says `messages.mismatch` when the two differ.
  let matches: String?
  /// What the form's own validation says for each failed constraint
  /// (`FieldValidationHydration`, on a form with `novalidate`).
  let messages: ConstraintMessages
  /// Whether the label carries the lighter "(optional)" aside after its
  /// text, as LabelView draws it: not part of the label text.
  let optional: Bool
  let optionalFlag: String
  /// What stands after the label's text (and its "(optional)"), before
  /// its tooltip: a record page's reference marks. Not label text.
  let labelMarks: [DOM.Node]
  /// More attributes on the input itself, by name: what a control built on
  /// the field says it is (ComboboxView's `role`, `aria-expanded`…).
  let inputAttributes: [(String, String)]
  /// Accessible name when no visible label is drawn (for example, filter bar
  /// value inputs); ignored when `label` is non-empty or `aria-label` is set
  /// explicitly in `inputAttributes`.
  let ariaLabel: String?
  /// IDs of elements describing this input (help text, descriptions, or
  /// server-rendered validation messages), merged cleanly with any
  /// `aria-describedby` passed through `inputAttributes`.
  let ariaDescribedby: String?

  public enum InputType: String, Sendable {
    case text
    case search
    case number
    case email
    case password
    case tel
    case url
    case week
    case month
    case date
    case datetimeLocal = "datetime-local"
    case time
  }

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
    placeholder: String = "",
    value: String = "",
    type: InputType = .text,
    status: ValidationStatus = .default,
    disabled: Bool = false,
    readonly: Bool = false,
    required: Bool = false,
    clearable: Bool = false,
    startIcon: String? = nil,
    endIcon: String? = nil,
    prefix: String? = nil,
    prefixClass: String = "",
    suffix: String? = nil,
    suffixClass: String = "",
    endControl: [DOM.Node] = [],
    endControlFollowsValue: Bool = false,
    inputFontSize: CSS.Length = fontSizeMedium16,
    label: String = "",
    optional: Bool = false,
    optionalFlag: String = "(optional)",
    labelMarks: [DOM.Node] = [],
    tooltip: String? = nil,
    fullWidth: Bool = true,
    class: String = "",
    min: Int? = nil,
    max: Int? = nil,
    step: Int? = nil,
    form: String? = nil,
    inputMode: HTML.InputMode? = nil,
    autocomplete: HTML.Input.Autocomplete? = nil,
    minLength: Int? = nil,
    maxLength: Int? = nil,
    pattern: String? = nil,
    matches: String? = nil,
    messages: ConstraintMessages = ConstraintMessages(),
    inputAttributes: [(String, String)] = [],
    ariaLabel: String? = nil,
    ariaDescribedby: String? = nil
  ) {
    self.id = id
    self.name = name
    self.placeholder = placeholder
    self.value = value
    self.type = type
    self.status = status
    self.disabled = disabled
    self.readonly = readonly
    self.required = required
    self.clearable = clearable
    self.startIcon = startIcon
    self.prefix = prefix
    self.prefixClass = prefixClass
    self.suffix = suffix
    self.suffixClass = suffixClass
    self.endControl = endControl
    self.endControlFollowsValue = endControlFollowsValue
    self.endIcon = endIcon
    self.inputFontSize = inputFontSize
    self.labelText = label
    self.tooltip = tooltip
    self.fullWidth = fullWidth
    self.`class` = `class`
    self.min = min
    self.max = max
    self.step = step
    self.form = form
    self.inputMode = inputMode
    self.autocomplete = autocomplete
    self.minLength = minLength
    self.maxLength = maxLength
    self.pattern = pattern
    self.matches = matches
    self.messages = messages
    self.optional = optional
    self.optionalFlag = optionalFlag
    self.labelMarks = labelMarks
    self.inputAttributes = inputAttributes
    self.ariaLabel = ariaLabel
    self.ariaDescribedby = ariaDescribedby
  }

  public func build() -> DOM.Node {
    let hasStartIcon = if let _ = startIcon { true } else { false }
    let hasEndIcon = if let _ = endIcon { true } else { false }
    let hasPrefix = if let _ = prefix { true } else { false }
    let hasSuffix = if let _ = suffix { true } else { false }
    let hasEndControl = !endControl.isEmpty
    let htmlInputType = getHTMLInputType(type)
    let stateClass = "\(fullWidth ? "text-input-full-width " : "")\(disabled ? "text-input-disabled " : "")\(readonly ? "text-input-read-only " : "")\(status.isError ? "text-input-error " : "")\(hasStartIcon ? "text-input-has-start-icon " : "")\(hasEndIcon ? "text-input-has-end-icon " : "")\(clearable ? "text-input-clearable " : "")\(hasPrefix ? "text-input-has-prefix " : "")\(hasSuffix ? "text-input-has-suffix " : "")\(hasEndControl ? "text-input-has-end-control" : "")"
    let textInputClass = stringIsEmpty(`class`)
      ? "text-input-view \(stateClass)"
      : "text-input-view \(stateClass) \(`class`)"

    // Build input element before the div block
    var inputEl = input()
      .type(htmlInputType)
      .id(id)
      .name(name)
      .placeholder(placeholder)
      .value(value)
      .disabled(disabled)
      .readonly(readonly)
      .required(required)
      .class("text-input-input")
      // A long value fades at rest (`edgeFadeView(control:input:)`).
      .data("edge-fade-view", true)

    if let minValue = min {
      inputEl = inputEl.min(minValue)
    }
    if let maxValue = max {
      inputEl = inputEl.max(maxValue)
    }
    if let step {
      inputEl = inputEl.step(step)
    }
    if let form {
      inputEl = inputEl.form(form)
    }
    if let autocomplete {
      inputEl = inputEl.autocomplete(autocomplete)
    }
    if let inputMode {
      inputEl = inputEl.inputmode(inputMode)
    }
    if let minLength {
      inputEl = inputEl.minlength(minLength)
    }
    if let maxLength {
      inputEl = inputEl.maxlength(maxLength)
    }
    if let pattern {
      inputEl = inputEl.pattern(pattern)
    }
    if let matches {
      inputEl = inputEl.data("matches", matches)
    }
    for (name, message) in messages.dataAttributes {
      inputEl = inputEl.data(name, message)
    }
    var hasExplicitAriaInvalid = false
    var hasExplicitAriaLabel = false
    var hasExplicitDir = false
    var describedByLists: [String?] = []
    for (attrName, attrValue) in inputAttributes {
      let loweredName = stringLowercased(attrName)
      if stringEquals(loweredName, "aria-describedby") {
        describedByLists.append(attrValue)
      } else {
        if stringEquals(loweredName, "aria-invalid") {
          hasExplicitAriaInvalid = true
        }
        if stringEquals(loweredName, "aria-label") {
          hasExplicitAriaLabel = true
        }
        if stringEquals(loweredName, "dir") {
          hasExplicitDir = true
        }
        inputEl = inputEl.addingAttribute(attrName, attrValue)
      }
    }
    let usesAutoDir: Bool
    switch type {
    case .text, .search: usesAutoDir = true
    case .number, .email, .password, .tel, .url, .week, .month, .date, .datetimeLocal, .time:
      usesAutoDir = false
    }
    if usesAutoDir && !hasExplicitDir {
      inputEl = inputEl.dir("auto")
    }
    if stringIsEmpty(labelText), !hasExplicitAriaLabel, let ariaLabel, !stringIsEmpty(ariaLabel) {
      inputEl = inputEl.ariaLabel(ariaLabel)
    }
    if let ariaDescribedby {
      describedByLists.append(ariaDescribedby)
    }
    if let mergedDescribedBy = FieldValidationARIA.mergedDescribedBy(describedByLists) {
      inputEl = inputEl.ariaDescribedby(mergedDescribedBy)
    }
    if status.isError && !hasExplicitAriaInvalid {
      inputEl = inputEl.ariaInvalid(true)
    }

    var container = div {
      if !stringIsEmpty(labelText) {
        let labelElement: DOM.Node = {
          var el = label {
            span { labelText }
              .class("text-input-label")
            if optional {
              span { optionalFlag }
                .class("text-input-optional-flag")
                .data("optional-flag", true)
            }
            labelMarks
          }
          .class("text-input-label-group")
          if !stringIsEmpty(id) {
            el = el.for(id)
          }
          return el
        }()
        div {
          labelElement
          if let tooltip = tooltip {
            TooltipView(tooltip: tooltip, placement: .bottom) {
              IconView(icon: { size in InfoIconView(size: size) }, size: lineHeightSmall22)
            }
          }
        }
        .class("text-input-label-row")
      }

      div {
        if let icon = startIcon {
          span { icon }
            .class("text-input-start-icon")
            .ariaHidden(true)
        }

        if let prefix {
          span { prefix }
            .class(stringIsEmpty(prefixClass) ? "text-input-prefix" : "text-input-prefix \(prefixClass)")
            .ariaHidden(true)
        }

        inputEl

        if clearable {
          button {
            span { "×" }
              .ariaHidden(true)
          }
          .type(.button)
          .class("text-input-clear-button")
          .ariaLabel("Clear")
          .tabindex(-1)
          .data("visible", !stringIsEmpty(value))
        }

        if let suffix {
          span { suffix }
            .class(stringIsEmpty(suffixClass) ? "text-input-suffix" : "text-input-suffix \(suffixClass)")
        }

        if let icon = endIcon {
          span { icon }
            .class("text-input-end-icon")
            .ariaHidden(true)
        }

        if hasEndControl {
          if endControlFollowsValue {
            span {
              span { value }
                .class("text-input-value-mirror")
                .ariaHidden(true)
              span { endControl }
                .class("text-input-end-control")
            }
            .class("text-input-value-end")
          } else {
            span { endControl }
              .class("text-input-end-control")
          }
        }
      }
      .class("text-input-control")
    }
    .class(textInputClass)

    if status.isError {
      container = container.data("status", "error")
    }

    if clearable {
      container = container.data("clearable", "true")
    }

    return container.style {
      // This input's text size, per instance: the shared rule reads it.
      customProperty("--text-input-font-size", inputFontSize.value)
      // A prefix's width: as far as the number runs in the sans, its "."
      // after it (`OutlineNumberAdvance`, thousandths of the em).
      if let prefix {
        customProperty("--text-input-prefix-width", "calc(\(OutlineNumberAdvance.of(prefix)) * 0.001em)")
      }
      // A suffix's width: as far as its text runs in the sans
      // (`SansAdvance`).
      if let suffix {
        customProperty("--text-input-suffix-width", SansAdvance.length(suffix))
      }

      // The label row and the box in a column, 8px apart as every field's
      // label and control (FieldView, DropdownView, ComboboxView): the gap,
      // never a margin on the label.
      selector("&") {
        display(.inlineFlex)
        flexDirection(.column)
        gap(spacing8)
      }
      selector("&.text-input-full-width") { width(perc(100)) }
      // The box the input is drawn in, and its fades at rest: the input's
      // ground, and its border and padding at each side (EdgeFadeView.swift).
      descendant(".text-input-control") {
        position(.relative)
        customProperty("--edge-fade-ground", backgroundColorBase)
        customProperty("--edge-fade-inset-start", "calc(\(borderWidthBase.value) + \(spacing12.value))")
        customProperty("--edge-fade-inset-end", "calc(\(borderWidthBase.value) + \(spacing12.value))")
      }
      selector("&.text-input-disabled .text-input-control", "&:has(.text-input-input:disabled) .text-input-control", ":where([data-disabled-region='true']) & .text-input-control") {
        customProperty("--edge-fade-ground", backgroundColorDisabled)
      }
      selector("&.text-input-read-only .text-input-control") {
        customProperty("--edge-fade-ground", backgroundColorNeutralSubtle)
      }
      selector("&.text-input-has-start-icon .text-input-control") {
        customProperty(
          "--edge-fade-inset-start", "calc(\(borderWidthBase.value) + \(spacing12.value) + \(lineHeightSmall22.value) + \(spacing8.value))")
      }
      selector(
        "&.text-input-has-end-icon .text-input-control", "&.text-input-clearable .text-input-control",
        "&.text-input-has-end-control .text-input-control"
      ) {
        customProperty(
          "--edge-fade-inset-end", "calc(\(borderWidthBase.value) + \(spacing12.value) + \(lineHeightSmall22.value) + \(spacing8.value))")
      }
      // The value ends before its suffix, 8 from it; before its end
      // control (or end icon, or clear button) too, 8 from that.
      selector("&.text-input-has-suffix .text-input-control") {
        customProperty("--text-input-end-width", "calc(var(--text-input-suffix-width) + \(spacing8.value))")
        customProperty(
          "--edge-fade-inset-end",
          "calc(\(borderWidthBase.value) + \(spacing12.value) + var(--text-input-end-width))")
      }
      selector(
        "&.text-input-has-suffix.text-input-has-end-icon .text-input-control",
        "&.text-input-has-suffix.text-input-clearable .text-input-control",
        "&.text-input-has-suffix.text-input-has-end-control .text-input-control"
      ) {
        customProperty(
          "--text-input-end-width",
          "calc(var(--text-input-suffix-width) + \(spacing8.value) + \(lineHeightSmall22.value) + \(spacing8.value))")
      }
      edgeFadeView(control: "& .text-input-control", input: ".text-input-input")
      descendant(".text-input-input") {
        width(perc(100))
        // A field is inset 12 inside its border on every side, its height
        // its line and that inset: 22 + 24 + 2 = 48, a large button's (user,
        // 2026-10-10).
        padding(spacing12)
        fontFamily(typographyFontSans)
        fontSize(`var`("--text-input-font-size") as CSS.Length)
        lineHeight(lineHeightSmall22)
        color(colorBase)
        backgroundColor(backgroundColorBase)
        border(borderWidthBase, .solid, borderColorBase)
        borderRadius(borderRadiusBase)
        transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
        outline(.none)
        cursor(cursorText)
        boxSizing(.borderBox)
      }
      // WebKit paints a disabled control's text with -webkit-text-fill-color,
      // which its UA sheet sets for :disabled—so `color` alone left Safari
      // painting system grey over ours, for the value and the placeholder both.
      // A disabled field's value reads in the base color on the disabled
      // ground, as every disabled field's does (DropdownView's too); its
      // placeholder stays the placeholder's. So does a field in a part
      // drawn disabled (`DisabledRegion`).
      selector("&.text-input-disabled .text-input-input", "&:has(.text-input-input:disabled) .text-input-input", ":where([data-disabled-region='true']) & .text-input-input") {
        color(colorBase)
        customProperty("-webkit-text-fill-color", colorBase)
        backgroundColor(backgroundColorDisabled)
        borderColor(borderColorDisabled)
        cursor(cursorNotAllowed)
      }
      // A disabled input hears no wheel and no touch, so its long value
      // could not be scrolled (user, 2026-11-12): the pointer goes through
      // it to its control, whose wheel and swipe scroll it
      // (`EdgeFadeViewHydration.wheel`).
      selector("&.text-input-disabled .text-input-control", "&:has(.text-input-input:disabled) .text-input-control") {
        cursor(cursorNotAllowed)
      }
      selector("&.text-input-disabled .text-input-input:disabled", "&:has(.text-input-input:disabled) .text-input-input:disabled") {
        pointerEvents(.none)
      }
      selector("&.text-input-read-only .text-input-input") {
        backgroundColor(backgroundColorNeutralSubtle)
      }
      // In error, the field's ring in red: its border and a 1px outline of
      // the same color, two pixels in all, as its focus ring is drawn.
      selector("&.text-input-error .text-input-input") {
        borderColor(borderColorRed)
        outline(borderWidthBase, .solid, borderColorRed)
        outlineOffset(px(0))
      }
      // The value starts after its prefix, 8 from it.
      selector("&.text-input-has-prefix .text-input-control") {
        customProperty(
          "--edge-fade-inset-start",
          "calc(\(borderWidthBase.value) + \(spacing12.value) + var(--text-input-prefix-width) + \(spacing8.value))")
      }
      selector("&.text-input-has-prefix .text-input-input") {
        paddingInlineStart(calc(spacing12 + (`var`("--text-input-prefix-width") as CSS.Length) + spacing8)).important()
      }
      // As a tree row's number (`.record-node-number`) and a dropdown
      // option's (`.dropdown-option-number`): sans, subtle, a "." after it.
      descendant(".text-input-prefix") {
        position(.absolute)
        top(perc(50))
        insetInlineStart(calc(borderWidthBase + spacing12))
        transform(translateY(perc(-50)))
        fontFamily(typographyFontSans)
        fontSize(`var`("--text-input-font-size") as CSS.Length)
        fontWeight(fontWeightNormal)
        lineHeight(lineHeightSmall22)
        color(colorSubtle)
        pointerEvents(.none)
      }
      descendant(".text-input-prefix::after") {
        content("\".\"")
      }
      selector("&.text-input-has-start-icon .text-input-input") {
        paddingInlineStart(calc(spacing12 + lineHeightSmall22 + spacing8)).important()
      }
      selector(
        "&.text-input-has-end-icon .text-input-input", "&.text-input-clearable .text-input-input",
        "&.text-input-has-end-control .text-input-input"
      ) {
        paddingInlineEnd(calc(spacing12 + lineHeightSmall22 + spacing8)).important()
      }
      selector("&.text-input-has-suffix .text-input-input") {
        paddingInlineEnd(calc(spacing12 + (`var`("--text-input-end-width") as CSS.Length))).important()
      }
      // Its suffix as its prefix, at its end: sans, subtle; before its end
      // control, end icon or clear button, where it has one.
      descendant(".text-input-suffix") {
        position(.absolute)
        top(perc(50))
        insetInlineEnd(calc(borderWidthBase + spacing12))
        transform(translateY(perc(-50)))
        fontFamily(typographyFontSans)
        fontSize(`var`("--text-input-font-size") as CSS.Length)
        fontWeight(fontWeightNormal)
        lineHeight(lineHeightSmall22)
        color(colorSubtle)
        whiteSpace(.nowrap)
        pointerEvents(.none)
      }
      selector(
        "&.text-input-has-end-icon .text-input-suffix", "&.text-input-clearable .text-input-suffix",
        "&.text-input-has-end-control .text-input-suffix"
      ) {
        insetInlineEnd(calc(borderWidthBase + spacing12 + lineHeightSmall22 + spacing8))
      }
      // Its end control where an end icon stands, a line high and wide,
      // taking its own pointer.
      descendant(".text-input-end-control") {
        position(.absolute)
        top(perc(50))
        insetInlineEnd(calc(borderWidthBase + spacing12))
        transform(translateY(perc(-50)))
        display(.inlineFlex)
        alignItems(.center)
        justifyContent(.center)
        minWidth(lineHeightSmall22)
        height(lineHeightSmall22)
        customProperty("--size-icon-small", lineHeightSmall22.value)
      }
      // Under a live diff's line its control is a grid of two rows
      // (`FieldDiffView.stateCSS`): everything laid over its input keeps
      // to the input's row, which is then what it is placed in.
      selector(
        "& .text-input-prefix", "& .text-input-suffix", "& .text-input-start-icon", "& .text-input-end-icon",
        "& .text-input-clear-button", "& .text-input-control > .text-input-end-control", "& .text-input-value-end"
      ) {
        // Each line named: an end left `auto` is the grid's own edge to
        // what is laid over it.
        gridRow("1 / 2")
        gridColumn("1 / 2")
      }
      // Its end control right after its value (`endControlFollowsValue`): a
      // row over the input's text box that lets the pointer through to
      // the input, the value written again unseen to take its width and
      // the control 8 after it, as wide as it is and no wider. A value
      // longer than the field takes what the control leaves, so the
      // control stands at the field's end, where the value fades before it.
      descendant(".text-input-value-end") {
        position(.absolute)
        top(0)
        bottom(0)
        insetInlineStart(`var`("--edge-fade-inset-start") as CSS.Length)
        insetInlineEnd(calc(borderWidthBase + spacing12))
        display(.flex)
        alignItems(.center)
        gap(spacing8)
        pointerEvents(.none)
      }
      descendant(".text-input-value-mirror") {
        flexShrink(1)
        minWidth(0)
        overflow(.hidden)
        whiteSpace(.pre)
        visibility(.hidden)
        fontFamily(typographyFontSans)
        fontSize(`var`("--text-input-font-size") as CSS.Length)
        fontWeight(fontWeightNormal)
        lineHeight(lineHeightSmall22)
      }
      selector("& .text-input-value-end .text-input-end-control") {
        position(.static)
        transform("none")
        flexShrink(0)
        minWidth(0)
        pointerEvents(.auto)
      }
      // No value, nothing for the control to follow: its gap goes with it.
      selector("& .text-input-value-mirror:empty") {
        display(.none)
      }
      ButtonView.phoneStepFieldCSS(".text-input-input")
      selector("& .text-input-input::placeholder") {
        color(colorPlaceholder).important()
        customProperty("-webkit-text-fill-color", colorPlaceholder).important()
      }
      // Focused, the field's ring: its border blue and a 1px outline of the
      // same color, two pixels in all—no shadow. Focus only, like the
      // search bar: a hover border on a field reads as a half-finished focus
      // ring, and tells the reader nothing the cursor has not already told
      // them.
      selector("&:not(.text-input-disabled):not(:has(.text-input-input:disabled)):not(.text-input-read-only):not(.text-input-error) .text-input-input:focus") {
        borderColor(borderColorBlue).important()
        outline(borderWidthBase, .solid, borderColorBlueFocus).important()
        outlineOffset(px(0)).important()
      }
      // Every enabled focusable input—including read-only fields such as
      // date-range endpoints and primary keys—shows a clear keyboard focus ring.
      selector("&:not(.text-input-disabled):not(:has(.text-input-input:disabled)):not(.text-input-error) .text-input-input:focus-visible") {
        borderColor(borderColorBlueFocus).important()
        outline(borderWidthBase, .solid, borderColorBlueFocus).important()
        outlineOffset(px(0)).important()
      }
      // Error inputs keep their red border while adding a separated blue
      // keyboard focus ring so both states remain perceivable together.
      selector("&.text-input-error:not(.text-input-disabled):not(:has(.text-input-input:disabled)) .text-input-input:focus-visible") {
        borderColor(borderColorRed).important()
        outline(borderWidthThick, .solid, borderColorBlueFocus).important()
        outlineOffset(px(2)).important()
      }
      selector("& .text-input-start-icon", "& .text-input-end-icon") {
        position(.absolute)
        top(perc(50))
        transform(translateY(perc(-50)))
        display(.inlineFlex)
        alignItems(.center)
        justifyContent(.center)
        width(lineHeightSmall22)
        height(lineHeightSmall22)
        // The field's line: an icon a caller sized with the icon token
        // fills it.
        customProperty("--size-icon-small", lineHeightSmall22.value)
        color(colorSubtle)
        pointerEvents(.none)
      }
      descendant(".text-input-start-icon") { insetInlineStart(calc(borderWidthBase + spacing12)) }
      descendant(".text-input-end-icon") { insetInlineEnd(calc(borderWidthBase + spacing12)) }
      descendant(".text-input-clear-button") {
        position(.absolute)
        top(perc(50))
        insetInlineEnd(calc(borderWidthBase + spacing12))
        transform(translateY(perc(-50)))
        display(.none)
        alignItems(.center)
        justifyContent(.center)
        width(lineHeightSmall22)
        height(lineHeightSmall22)
        padding(0)
        backgroundColor(.transparent)
        border(.none)
        borderRadius(borderRadiusCircle)
        color(colorSubtle)
        cursor(cursorBase)
        transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
      }
      selector("&.text-input-disabled .text-input-clear-button", "&:has(.text-input-input:disabled) .text-input-clear-button") {
        cursor(cursorNotAllowed)
        opacity(opacityMedium).important()
      }
      selector("&:not(.text-input-disabled):not(:has(.text-input-input:disabled)) .text-input-clear-button:hover") {
        backgroundColor(backgroundColorInteractiveSubtleHover).important()
        color(colorBase).important()
      }
      selector("&:not(.text-input-disabled):not(:has(.text-input-input:disabled)) .text-input-clear-button:active") {
        backgroundColor(backgroundColorInteractiveSubtleActive).important()
      }
      descendant(".text-input-clear-button:focus") {
        outline(px(2), .solid, borderColorBlueFocus).important()
        outlineOffset(px(-2)).important()
      }
      descendant(".text-input-clear-button[data-visible='true']") { display(.inlineFlex) }
      // An aside affixed to the label, not label text: LabelView's
      // `.label-optional-flag`.
      descendant(".text-input-optional-flag") {
        fontWeight(fontWeightNormal)
        color(colorSubtle)
      }
      descendant(".text-input-label-group") {
        display(.inlineFlex)
        alignItems(.center)
        gap(spacing8)
      }
      descendant(".text-input-label-row") {
        display(.flex)
        alignItems(.center)
        gap(spacing8)
        fontSize(fontSizeMedium16)
        fontWeight(fontWeightSemiBold)
        color(colorBase)
        fontFamily(typographyFontSans)
      }
    }
  }

  private func getHTMLInputType(_ type: InputType) -> HTML.Input.`Type` {
    switch type {
    case .text: return .text
    case .search: return .search
    case .number: return .number
    case .email: return .email
    case .password: return .password
    case .tel: return .tel
    case .url: return .url
    case .week: return .week
    case .month: return .month
    case .date: return .date
    case .datetimeLocal: return .datetimeLocal
    case .time: return .time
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

  private class TextInputInstance: @unchecked Sendable {
    private var textInput: DOM.Element
    private var input: DOM.Element?
    private var clearButton: DOM.Element?
    private var isClearable: Bool = false
    private var lifecycle: FilterControlLifecycle

    fileprivate var isConnected: Bool { textInput.isConnected }

    fileprivate func shouldPrune() -> Bool {
      lifecycle.shouldPrune(isConnected: isConnected)
    }

    fileprivate func isInside(_ target: DOM.Element) -> Bool {
      textInput.id == target.id || target.contains(textInput)
    }

    fileprivate func shouldDispose(in target: DOM.Element) -> Bool {
      lifecycle.shouldDispose(targetMatches: isInside(target), isConnected: isConnected)
    }

    fileprivate func dispose() {
      guard lifecycle.markDisposed() else { return }
      textInput.removeAttribute(data("text-input-hydrated"))
    }

    init(textInput: DOM.Element) {
      self.textInput = textInput
      self.lifecycle = FilterControlLifecycle(initiallyConnected: textInput.isConnected)

      input = textInput.querySelector(".text-input-input")
      clearButton = textInput.querySelector(".text-input-clear-button")

      // Check if clearable
      if let clearableAttr = textInput.getAttribute("data-clearable") {
        isClearable = stringEquals(clearableAttr, "true")
      }

      if isClearable {
        bindClearableEvents()
        // Update clear button visibility based on initial value
        updateClearButtonVisibility()
      }

      // Its value written again for its end control to follow, as it is typed.
      if let input, textInput.querySelector(".text-input-value-mirror") != nil {
        _ = input.addEventListener(.input) { _ in
          TextInputHydration.mirror(textInput)
        }
      }

      // A right-click should land the paste that follows it. Chromium focuses
      // on the click; Safari does not, and Paste from its menu then goes
      // nowhere. Focus on the context menu opening, in every browser.
      if let input {
        _ = input.addEventListener(.contextmenu) { _ in
          input.focus()
        }
      }

      // A focused number input steps its value on a wheel event in Chromium,
      // and the only way to stop that is to cancel the event—which also
      // cancels the scroll. So the scroll is done by hand: the value stands,
      // focus stays, the page moves, exactly as it does over a text field.
      if let input, stringEquals(input.getAttribute("type") ?? "", "number") {
        _ = input.addEventListener(.wheel) { event in
          guard let active = document.activeElement, active.id == input.id else { return }
          event.preventDefault()
          window.scrollTo(window.scrollX, window.scrollY + event.deltaY)
        }
      }
    }

    private func bindClearableEvents() {
      guard let input = input, let clearButton = clearButton else { return }

      // Show/hide clear button based on input value
      _ = input.addEventListener(.input) { [self] _ in
        self.updateClearButtonVisibility()
      }

      // Clear input when clear button is clicked
      _ = clearButton.addEventListener(.click) { [self] _ in
        guard let input = self.input else { return }
        (input as? HTML.HTMLInputElement)?.value = ""
        self.updateClearButtonVisibility()
        input.focus()

        // Dispatch input event for reactivity
        input.dispatchEvent(Event.input)

        // Dispatch custom clear event
        let clearEvent = CustomEvent(type: "text-input-clear", detail: "")
        self.textInput.dispatchEvent(clearEvent)
      }

      // Prevent clear button from taking focus away from input
      _ = clearButton.addEventListener(.mousedown) { event in
        event.preventDefault()
      }
    }

    private func updateClearButtonVisibility() {
      guard let input = input, let clearButton = clearButton else { return }

      clearButton.setAttribute(data("visible"), !stringEquals((input as? HTML.HTMLInputElement)?.value ?? "", ""))
    }
  }

  public class TextInputHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: TextInputHydration?
    private var instances: [TextInputInstance] = []

    public init() {
      hydrateAllTextInputs()
    }

    private func pruneDisconnectedInstances() {
      var kept: [TextInputInstance] = []
      kept.reserveCapacity(instances.count)
      for input in instances {
        if input.shouldPrune() {
          input.dispose()
        } else {
          kept.append(input)
        }
      }
      instances = kept
    }

    public static func hydrateIfPresent() {
      instance?.pruneDisconnectedInstances()
      guard document.querySelector(".text-input-view") != nil else { return }
      if let instance {
        instance.hydrateAllTextInputs()
      } else {
        instance = TextInputHydration()
      }
    }

    public static func shared() -> TextInputHydration {
      if let instance { return instance }
      let created = TextInputHydration(binding: false)
      instance = created
      return created
    }

    private func hydrateAllTextInputs() {
      let allTextInputs = document.querySelectorAll(".text-input-view")
      for textInput in allTextInputs {
        hydrate(element: textInput)
      }
    }

    public func hydrate(element: DOM.Element) {
      if stringEquals(element.dataset["textInputHydrated"] ?? "", "true") { return }
      element.dataset["textInputHydrated"] = "true"
      pruneDisconnectedInstances()
      let instance = TextInputInstance(textInput: element)
      instances.append(instance)
    }

    /// The text inputs a fragment brought in after the page was hydrated
    /// (`FragmentHostView`), each bound once.
    public static func hydrate(in root: DOM.Element) {
      let hydrator = shared()
      hydrator.pruneDisconnectedInstances()
      for textInput in root.querySelectorAll(".text-input-view") {
        hydrator.hydrate(element: textInput)
      }
    }

    /// Disposes any text input instances at or inside `root` (and prunes
    /// already disconnected instances) before `root` is removed from the DOM.
    public static func dispose(in root: DOM.Element) {
      guard let hydration = instance else { return }
      var kept: [TextInputInstance] = []
      kept.reserveCapacity(hydration.instances.count)
      for input in hydration.instances {
        if input.shouldDispose(in: root) {
          input.dispose()
        } else {
          kept.append(input)
        }
      }
      hydration.instances = kept
    }

    private init(binding: Bool) {}

    /// A field's value written again for its end control to follow
    /// (`endControlFollowsValue`), after a value set by code: an input's
    /// `value` set that way sends no event.
    public static func mirror(_ textInput: DOM.Element) {
      guard let mirror = textInput.querySelector(".text-input-value-mirror"),
        let input = textInput.querySelector(".text-input-input") as? HTML.HTMLInputElement
      else { return }
      mirror.textContent = input.value
    }
  }

  public enum TextInputFactory {
    public static func createElement(
      id: String,
      name: String,
      placeholder: String = "",
      value: String = "",
      type: TextInputView.InputType = .text,
      fullWidth: Bool = true,
      class: String = "",
      ariaLabel: String? = nil,
      hydrator: TextInputHydration? = nil
    ) -> DOM.Element {
      let view = TextInputView(
        id: id,
        name: name,
        placeholder: placeholder,
        value: value,
        type: type,
        fullWidth: fullWidth,
        class: `class`,
        ariaLabel: ariaLabel
      )
      let element = renderDetachedElement(view.render())
      hydrator?.hydrate(element: element)
      return element
    }
  }
#endif
