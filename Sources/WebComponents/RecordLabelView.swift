import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

// Both SERVER and CLIENT: the search menu draws it on the client from its
// JSON, a gloss's title on the server. Build() must stay embedded-safe
// (stringIsEmpty, not String.isEmpty).

/// A record as the records search menu offers one, in two rows: its
/// language › its title (`BreadcrumbLabelView`), the language and chevron
/// subordinate by color (16px, as the title), the title the linked
/// grain the path leads to; then, small and subtle, a path of what tells it
/// from the records listed with it (`metas`, the clash rule), the same for
/// biblio-records and lexico-records, as its address is: Class › Voice names › Homograph—its
/// class always › its voice names only where another listed record has its
/// language, title and class › its homograph number only where another has
/// its voice names too. "Middle English › anker", "Noun"; "English
/// › bank", "Noun › Margery Kempe"; "Old English › An Anglo-Saxon
/// Dictionary", "Dictionary". One record alone (a gloss's title) is its
/// class alone. Only the title is ever a link.
///
/// With a `url` the title is a link to the record, in the link's colors
/// (a gloss's title); without, it takes its container's (a search menu
/// row, which is the link itself). With no `context`, the title alone: a
/// term with no record.
public struct RecordLabelView: HTMLContent {
  let kind: String
  let context: String
  let text: String
  /// The meta row's segments, a path as the first row is: class, then
  /// voice names, then a homograph's number, where the clash rule shows
  /// them.
  let meta: [String]
  let url: String
  let `class`: String
  let edgeFade: Bool
  let titleLanguageTag: String
  let titleDir: String
  let titleWritingMode: String

  /// A record among those listed together, as the clash rule reads it.
  public struct Entry: Sendable {
    public let language: String
    public let title: String
    /// Its class by its name ("Dictionary", "Noun"); "" when unknown.
    public let type: String
    /// Its voice names as its address takes them, as English lists them,
    /// the same on both sides: a biblio-record's own, a lexico-record's those of the work
    /// holding its earliest attestation ("Margery Kempe"); "" or "—" when
    /// none is recorded.
    public let voiceNames: String
    /// Its homograph number, its address's last segment where others share
    /// its title, class and voice names (`/eng/bank/noun/margery-kempe/2`); 0
    /// for none.
    public let homograph: Int

    public init(language: String, title: String, type: String, voiceNames: String = "", homograph: Int = 0) {
      self.language = language
      self.title = title
      self.type = type
      self.voiceNames = voiceNames
      self.homograph = homograph
    }
  }

  /// The clash rule (user, 2026-10-08), each record's meta row against the
  /// others listed with it, down its address—class › voice names ›
  /// homograph,
  /// the same for biblio-records and lexico-records: its class, always ("—" when unknown);
  /// then its voice names where another has the same language, title and
  /// class ("—" when none is recorded, a voice-names segment like any
  /// other); then its homograph number where another has the same voice
  /// names too.
  /// Embedded-safe: it runs in the search menu.
  public static func metas(_ entries: [Entry]) -> [[String]] {
    func same(_ a: Entry, _ b: Entry) -> Bool {
      stringEquals(a.language, b.language) && stringEquals(a.title, b.title) && stringEquals(a.type, b.type)
    }
    // None recorded reads one way, however it was sent.
    func voiceNames(_ entry: Entry) -> String { stringIsEmpty(entry.voiceNames) ? "—" : entry.voiceNames }
    var out: [[String]] = []
    for (index, entry) in entries.enumerated() {
      let type = stringIsEmpty(entry.type) ? "—" : entry.type
      var namesake = false
      var twin = false
      for (other, candidate) in entries.enumerated() where other != index && same(entry, candidate) {
        namesake = true
        if stringEquals(voiceNames(entry), voiceNames(candidate)) { twin = true }
      }
      guard namesake else {
        out.append([type])
        continue
      }
      var segments = [type, voiceNames(entry)]
      if twin && entry.homograph > 0 { segments.append("\(entry.homograph)") }
      out.append(segments)
    }
    return out
  }

  public init(
    kind: String = "", context: String, text: String, meta: [String], url: String = "", class: String = "",
    edgeFade: Bool = false, titleLanguageTag: String = "", titleDir: String = "", titleWritingMode: String = ""
  ) {
    self.kind = kind
    self.context = context
    self.text = text
    self.meta = meta
    self.url = url
    self.`class` = `class`
    self.edgeFade = edgeFade
    self.titleLanguageTag = titleLanguageTag
    self.titleDir = titleDir
    self.titleWritingMode = titleWritingMode
  }

  /// One record alone (a gloss's title): its class, a meta row of one.
  public init(
    kind: String = "", context: String, text: String, meta: String, url: String = "", class: String = "",
    edgeFade: Bool = false, titleLanguageTag: String = "", titleDir: String = "", titleWritingMode: String = ""
  ) {
    self.init(
      kind: kind, context: context, text: text, meta: [meta], url: url, class: `class`, edgeFade: edgeFade,
      titleLanguageTag: titleLanguageTag, titleDir: titleDir, titleWritingMode: titleWritingMode)
  }

  private func isolatedTitleNode(withClass titleClass: String = "") -> DOM.Node {
    let dirValue = stringIsEmpty(titleDir) ? "auto" : titleDir
    let isVertical = !stringIsEmpty(titleWritingMode) && !stringEquals(titleWritingMode, "horizontal-tb")
    let combinedClass: String
    if isVertical {
      combinedClass = stringIsEmpty(titleClass) ? "record-label-vertical" : stringJoin([titleClass, " record-label-vertical"], separator: "")
    } else {
      combinedClass = titleClass
    }
    let node = bdi { text }.dir(dirValue)
    let withLang = stringIsEmpty(titleLanguageTag) ? node : node.lang(titleLanguageTag)
    let withClass = stringIsEmpty(combinedClass) ? withLang : withLang.class(combinedClass)
    if isVertical {
      return withClass
        .data("writing-mode", titleWritingMode)
        .addingAttribute("style", stringJoin(["writing-mode:", titleWritingMode], separator: ""))
        .build()
    }
    return withClass.build()
  }

  private func titleContent() -> DOM.Node {
    let hasOverrides = !stringIsEmpty(titleLanguageTag) || !stringIsEmpty(titleDir) || !stringIsEmpty(titleWritingMode)
    if stringIsEmpty(context) {
      return isolatedTitleNode()
    }
    if !hasOverrides {
      return BreadcrumbLabelView(context: context, text: text).build()
    }
    return span {
      bdi { context }.dir("auto").class("breadcrumb-label-context")
      "\u{00A0}"
      BreadcrumbSeparatorView()
      " "
      isolatedTitleNode(withClass: "breadcrumb-label-text")
    }
    .class("breadcrumb-label-view")
    .build()
  }

  public func build() -> DOM.Node {
    span {
      if stringIsEmpty(url) {
        let titleNode = span {
          titleContent()
        }
        .class("record-label-title")
        if edgeFade { titleNode.data("edge-fade-view", "expand").data("edge-fade-own", true) } else { titleNode }
      } else {
        let link = LinkView(url: url, class: edgeFade ? "" : "record-label-title") {
          titleContent()
        }
        if edgeFade {
          span { link }.class("record-label-title").data("edge-fade-view", "expand").data("edge-fade-own", true)
        } else {
          link
        }
      }
      // A path as the first row is: class › voice names › homograph number,
      // the same small chevron between them. None: no row (a quote's
      // gloss is headed by its words alone).
      // Optional kind prefix (`Biblio-record · Play`, `Lexico-record · Noun › Voice`),
      // keeping line 1 as pure `Language › Title` with zero extra height.
      if !stringIsEmpty(kind) || !meta.isEmpty {
        let metaNode = span {
          if !stringIsEmpty(kind) {
            span { kind }
              .class("record-label-kind")
            if !meta.isEmpty {
              "\u{00A0}\u{00B7}\u{00A0}"
            }
          }
          for (index, segment) in meta.enumerated() {
            if index > 0 {
              "\u{00A0}"
              BreadcrumbSeparatorView()
              " "
            }
            bdi { segment }.dir("auto")
          }
        }
        .class("record-label-meta")
        if edgeFade { metaNode.data("edge-fade-view", "expand").data("edge-fade-own", true) } else { metaNode }
      }
    }
    .class(stringIsEmpty(`class`) ? "record-label-view" : "record-label-view \(`class`)")
    .style {
      selector("&") {
        display(.flex)
        flexDirection(.column)
        minWidth(px(0))
        fontFamily(typographyFontSans)
        lineHeight(lineHeightSmall22)
      }
      descendant(".record-label-title") {
        fontSize(fontSizeMedium16)
        fontWeight(fontWeightNormal)
        overflowWrap(.breakWord)
      }
      descendant(".record-label-vertical") {
        display(.inlineBlock)
        CSS.Property("vertical-align", "top")
        CSS.Property("unicode-bidi", "isolate")
      }
      descendant(".breadcrumb-label-view") {
        display(.inline)
        overflowWrap(.breakWord)
      }
      // The language and its chevron are subordinate to the title: the
      // language at the meta line's size, the chevron at that size (the
      // icon rule). Here only: every other breadcrumb keeps its own.
      descendant(".breadcrumb-label-context") {
        fontSize(fontSizeMedium16)
        fontWeight(fontWeightNormal)
        color(colorSubtle)
      }
      // The meta row's chevrons as its first row's: quiet, centered on
      // their line (the separator's own).
      descendant(".record-label-meta .breadcrumb-separator-view") {
        color(colorSubtle)
      }
      // Punctuation between the words: the meta line's 16px font size,
      // never its line height (user, 2026-10-21).
      descendant(".breadcrumb-separator-view .chevron-right-icon-view") {
        height(fontSizeMedium16).important()
      }
      descendant(".record-label-meta") {
        fontSize(fontSizeMedium16)
        fontWeight(fontWeightNormal)
        color(colorSubtle)
      }
    }
  }
}
