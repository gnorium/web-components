import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

// Both SERVER and CLIENT: DropdownView draws it on the server, the search
// menus draw it on the client from their JSON. Build() must stay
// embedded-safe (stringIsEmpty, not String.isEmpty).

/// A name under what it belongs to, as a breadcrumb reads: "English › computer".
///
/// The context comes first, plain and subtle (BreadcrumbView's trail color),
/// then BreadcrumbView's own chevron, then the name, which keeps whatever
/// weight and color its container gives it (link blue in the search menu,
/// semibold in a dropdown). Inline flow, as BreadcrumbView's trail is: a long
/// name wraps as running text and uses the whole width, where a column after
/// the chevron was left a narrow strip on a phone. The chevron never starts a
/// line: a no-break space holds it to the context.
public struct BreadcrumbLabelView: HTMLContent {
  let contexts: [String]
  let text: String
  let `class`: String

  public init(context: String, text: String, class: String = "") {
    self.contexts = stringIsEmpty(context) ? [] : [context]
    self.text = text
    self.`class` = `class`
  }

  public init(contexts: [String], text: String, class: String = "") {
    self.contexts = contexts
    self.text = text
    self.`class` = `class`
  }

  public func build() -> DOM.Node {
    // The spaces are the spacing (inline flow has no gap), and keep the text
    // readable as text ("English computer", not "Englishcomputer") for
    // copying and for a screen reader, which skips the chevron.
    span {
      for segment in contexts where !stringIsEmpty(segment) {
        bdi { segment }
          .dir("auto")
          .class("breadcrumb-label-context")
        "\u{00A0}"
        BreadcrumbSeparatorView()
        " "
      }
      bdi { text }
        .dir("auto")
        .class("breadcrumb-label-text")
    }
    .class(stringIsEmpty(`class`) ? "breadcrumb-label-view" : "breadcrumb-label-view \(`class`)")
    .style {
      selector("&") {
        display(.inline)
        overflowWrap(.breakWord)
      }
      descendant(".breadcrumb-label-context") {
        fontWeight(fontWeightNormal)
        color(colorSubtle)
      }
      // The chevron as quiet as what it follows, centered on its line by
      // the separator itself (user, 2026-11-03).
      descendant(".breadcrumb-separator-view") {
        color(colorSubtle)
      }
      // Punctuation between the words: their 16px font size, never the
      // line height (user, 2026-10-21).
      descendant(".breadcrumb-separator-view .chevron-right-icon-view") {
        height(fontSizeMedium16)
      }
    }
  }
}
