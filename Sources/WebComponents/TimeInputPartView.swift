import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

// Built on both sides, inside TimeInputView: embedded-safe.

/// One time in a time input's popover: its label (Time start, Time end),
/// with its tooltip as a form's labels have, over its hour (1–12), minutes
/// and AM/PM, each a listbox column that scrolls.
public struct TimeInputPartView: HTMLContent {
  /// "start" or "end".
  let part: String
  /// "Time start", "Time end"; empty for a single time.
  let caption: String
  /// "Start time of the range."
  let tooltip: String?
  let time: TimeOfDay?

  public init(part: String, caption: String, tooltip: String?, time: TimeOfDay?) {
    self.part = part
    self.caption = caption
    self.tooltip = tooltip
    self.time = time
  }

  public func build() -> DOM.Node {
    let hasCaption = !stringIsEmpty(caption)
    let prefix = hasCaption ? "\(caption) " : ""
    return div {
      if hasCaption {
        LabelView(labelFontSize: fontSizeMedium16, tooltip: tooltip, class: "time-input-part-caption") { caption }
      }
      div {
        column(
          unit: "hour", label: "\(prefix)hour", values: Array(1...12), selected: time?.hour12,
          text: { "\($0)" })
        span { ":" }
          .class("time-input-separator")
          .ariaHidden(true)
        column(
          unit: "minute", label: "\(prefix)minutes", values: Array(0..<60), selected: time?.minute,
          text: { TimeOfDay.twoDigits($0) })
        column(
          unit: "period", label: "\(prefix)AM or PM", values: [0, 1], selected: time.map { $0.isPM ? 1 : 0 },
          text: { $0 == 1 ? "PM" : "AM" })
      }
      .class("time-input-columns")
    }
    .class("time-input-part-view")
    .data("part", part)
    .style {
      selector("&") {
        display(.flex)
        flexDirection(.column)
        gap(spacing4)
        flex(1)
        minWidth(0)
      }
      descendant(".time-input-columns") {
        display(.flex)
        alignItems(.flexStart)
        gap(spacing8)
      }
      descendant(".time-input-separator") {
        alignSelf(.center)
        fontWeight(fontWeightSemiBold)
        color(colorSubtle)
      }
      // Five rows show at once; the rest scroll, each a large control's 48
      // (40 on a phone). Thin thumb on a transparent track so the scrollbar
      // never crowds the colon separators.
      descendant(".time-input-column") {
        flex(1)
        minWidth(0)
        maxHeight(calc("\(ButtonView.ButtonSize.large.minSize.value) * 5"))
        overflowY(.auto)
        scrollbarWidth(.thin)
        scrollbarColor(colorSubtle, backgroundColorTransparent)
        paddingInlineEnd(spacing4)
        margin(0)
        paddingBlock(0)
        paddingInlineStart(0)
        listStyle(.none)
        outline(.none)
      }
      descendant(".time-input-option") {
        display(.flex)
        alignItems(.center)
        justifyContent(.center)
        blockSize(ButtonView.ButtonSize.large.minSize)
        borderRadius(borderRadiusBase)
        fontSize(fontSizeMedium16)
        fontVariantNumeric(.tabularNums)
        color(colorBase)
        cursor(.pointer)
        outline(.none)
        userSelect(.none)
        transition("background-color 0.1s ease, color 0.1s ease")
      }
      descendant(".time-input-option:hover") {
        backgroundColor(backgroundColorInteractiveSubtleHover)
      }
      descendant(".time-input-option[aria-selected='true']") {
        backgroundColor(backgroundColorBlue).important()
        color(colorOnSolid).important()
        fontWeight(fontWeightSemiBold)
      }
      // The ring every control wears for keyboard focus.
      descendant(".time-input-option:focus-visible") {
        outline(borderWidthThick, .solid, borderColorBlueFocus)
        outlineOffset(calc("-1 * \(borderWidthThick.value)"))
      }
      // Selected options sit on a solid blue background where a blue inset
      // outline has 1:1 contrast; use `colorOnSolid` inset inside the fill.
      descendant(".time-input-option[aria-selected='true']:focus-visible") {
        outline(borderWidthThick, .solid, colorOnSolid)
        outlineOffset(calc("-2 * \(borderWidthThick.value)"))
      }
      ButtonView.phoneStepRowCSS(".time-input-option", fixed: true)
      media(maxWidth(maxWidthBreakpointPhoneNarrow)) {
        selector("\(ButtonView.phoneStep) & .time-input-column") {
          maxHeight(calc("\(ButtonView.ButtonSize.medium.minSize.value) * 5")).important()
        }
      }
    }
  }

  /// A column of hours, minutes or AM/PM: one option takes Tab, the
  /// selected one or else the first (roving tabindex).
  @HTMLBuilder
  private func column(
    unit: String, label: String, values: [Int], selected: Int?, text: (Int) -> String
  ) -> [DOM.Node] {
    let focus = selected ?? values[0]
    ul {
      for value in values {
        let isSelected = selected.map { $0 == value } ?? false
        li { text(value) }
          .class("time-input-option")
          .role(.option)
          .tabindex(value == focus ? 0 : -1)
          .data("value", "\(value)")
          .ariaSelected(isSelected)
      }
    }
    .class("time-input-column")
    .role(.listbox)
    .ariaLabel(label)
    .data("unit", unit)
  }
}
