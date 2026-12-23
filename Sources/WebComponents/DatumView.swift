import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

/// One labeled read-only fact: a semibold label matching form field labels
/// above a plain, borderless value.
///
/// Unlike an editable or disabled form field, a datum carries no input box,
/// border, or disabled-field fill—nothing can be typed into it and nothing
/// submits it, so its appearance distinguishes non-editable facts from form
/// controls. A screen reader reads it as ordinary text rather than announcing
/// a read-only input, and the label is not a `<label>` since there is no
/// control for it to label.
///
/// One line by default: a long value (an id, a byline) never widens the page.
/// It fades at each edge that hides some of it and scrolls sideways, and on
/// touch a tap wraps it whole (`edgeFadeView`).
///
/// Built on the server and in the client alike (a live trace card's detail
/// shows its size as one).
public struct DatumView: HTMLContent {
  let label: String
  /// What stands after the label: a record page's reference marks.
  let labelMarks: [DOM.Node]
  let value: [DOM.Node]
  let `class`: String
  /// Its element's id, where something links to it (a revision's
  /// "Modified" line); none when empty.
  let id: String
  /// Whether the value is something sent out rather than given (tagged as
  /// `data-sent`, sitting on its container's white ground vs a seen box's gray).
  let sent: Bool
  /// Wraps long prose values across multiple lines instead of fading on one line.
  let wraps: Bool

  public init(
    _ label: String, labelMarks: [DOM.Node] = [], class: String = "", id: String = "", sent: Bool = false,
    wraps: Bool = false,
    @HTMLBuilder value: () -> [DOM.Node]
  ) {
    self.label = label
    self.labelMarks = labelMarks
    self.class = `class`
    self.id = id
    self.sent = sent
    self.wraps = wraps
    self.value = value()
  }

  /// The common case: a plain value.
  public init(
    _ label: String, labelMarks: [DOM.Node] = [], value: String, class: String = "", id: String = "",
    sent: Bool = false, wraps: Bool = false
  ) {
    self.init(label, labelMarks: labelMarks, class: `class`, id: id, sent: sent, wraps: wraps) { value }
  }

  public func build() -> DOM.Node {
    let textNode = div { value }.class("datum-text")
    let view = div {
      div {
        span { label }.class("datum-label-text")
        labelMarks
      }
      .class("datum-label")
      div {
        wraps ? textNode : textNode.data("edge-fade-view", "expand")
      }
      .class("datum-value")
    }
    .class(stringIsEmpty(`class`) ? "datum-view" : stringJoin(["datum-view ", `class`], separator: ""))
    let sentTagged = sent ? view.data("sent", "true") : view
    let tagged = wraps ? sentTagged.data("wraps", "true") : sentTagged
    return (stringIsEmpty(id) ? tagged : tagged.id(id))
    .styleSheet {
      selector("&") {
        display(.flex)
        flexDirection(.column)
        gap(spacing4)
        minWidth(0)
        backgroundColor(.transparent)
      }
      // Uniform field-label typography matching form labels, legends, and
      // table headers; editability is signaled by input boxes, not muted labels.
      descendant(".datum-label") {
        backgroundColor(.transparent)
        display(.flex)
        alignItems(.center)
        gap(spacing8)
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightSmall22)
        fontWeight(fontWeightSemiBold)
        color(colorBase)
      }
      // Plain borderless fact directly on its container's surface (never an
      // input-like box). Diff-marked datums receive a ring from `FieldDiffView`.
      descendant(".datum-value") {
        display(.flex)
        alignItems(.center)
        padding(0)
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightSmall22)
        color(colorBase)
        backgroundColor(.transparent)
        border(.none)
        borderRadius(0)
        minWidth(0)
      }
      // The value's one line, fading out at each edge that hides some of it
      // and scrolling sideways (EdgeFadeView.swift). Block (never flex), so
      // inline separators (`", "`, `", and "`) between sibling spans keep
      // their spaces instead of collapsing at flex boundaries.
      descendant(".datum-text") {
        display(.block)
        flex(1)
        minWidth(0)
        // An empty value keeps its line height.
        minHeight(lineHeightSmall22)
      }
      selector("&[data-wraps='true'] .datum-text") {
        whiteSpace(.normal)
        overflowWrap(.breakWord)
        wordBreak(.normal)
      }
      edgeFadeView("&:not([data-wraps='true']) .datum-text")
    }
    .build()
  }
}
