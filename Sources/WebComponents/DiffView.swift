import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DiffEngine
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

#if SERVER
  import Foundation
  import XMLUtilities
#endif

/// What changed, under the thing that changed: a field's old value against
/// its new one, a text's or a page's old lines against its new ones.
///
/// The thing edited shows its new value, clean, framed in yellow. This says
/// how it changed, under the label "Diff:", in the subtle text color with
/// the characters that changed colored—red where they were, green where
/// they are—and nothing given a background. No mark is drawn on the text:
/// real text is itself underlined and struck through, so a mark of that kind
/// could not be told from the text.
///
/// Two shapes, by how much there is to show:
///
/// - **A line**—`text`, `outline`, `choice`, `check`—sits where a field's diff
///   line has always sat, under the field: "Diff: old → new". A text's is one
///   line of running text, wrapped where it is long (user, 2026-11-10); the
///   others stay on one line and fade at its edge. Each kind of
///   value is compared by its own unit, which the caller names: a text word
///   by word, then letter by letter inside a changed word; an outline number
///   level by level, by position; a choice—a dropdown's, a date part's—whole; a checkbox's as one tick, green ticked, red unticked. A value
///   put where there was none is the new one alone, green; one cleared is
///   the old one alone, red.
/// - **A box**—`passage`, `code`, `rendered`—holds the whole text, every
///   line, never a summary of snippets (user, 2026-10-08), the changed lines
///   marked by their gutter as a unified diff marks them—"−"
///   for a line taken out, "+" for one put in—in a field's own frame,
///   scrolled once it is taller than a reader's pane. A long line wraps under
///   its own text, the gutter beside it. The gutter and the pairing of the
///   lines carry the meaning, and the color only says exactly where.
///
/// `text`, `outline`, `choice` and `passage` are built in the browser too, as
/// a field is edited; `code` and `rendered` are drawn by the server.
public struct DiffView: HTMLContent {
  public enum Mode: Sendable {
    /// A one-line text's old value against its new one: word by word, then
    /// letter by letter inside a word that changed.
    case text(old: String, new: String)
    /// An outline number's old value against its new one—1.2 → 2.3—level
    /// by level, by position: a level is kept or changed whole.
    case outline(old: String, new: String)
    /// A choice's old value against its new one, whole: a dropdown's, a
    /// date's—a character diff of two option names says nothing their
    /// names do not.
    case choice(old: String, new: String)
    /// A checkbox's change: one ticked box, ☑︎, green where the box was
    /// ticked, red where it was unticked. "Checked → Not checked" says in four words
    /// what the color of one mark says.
    case check(ticked: Bool)
    /// A multi-line text's old value against its new one, line by line.
    case passage(old: String, new: String)
    /// Source text, monospaced and uncolored: it is the past, and syntax
    /// color would compete with the live source above it. `markup` for
    /// XML (TEI): its tags diffed whole, each change where it is balanced
    /// XML (`DiffEngine.refine`).
    case code(old: String, new: String, markup: Bool = false)
    #if SERVER
      /// Rendered text as it reads, each line drawn with its formatting, so a
      /// line that changed only how it is set shows the difference itself.
      /// `new` is nil when the new text cannot be rendered—its markup broken
      /// mid-edit.
      case rendered(old: [DiffEngine.RenderedLine], new: [DiffEngine.RenderedLine]?)
    #endif
  }

  let mode: Mode
  /// What stands before it: "Diff:" unless a page says otherwise. Empty
  /// draws none.
  let label: String
  let `class`: String
  /// Optional vertical CSS writing mode (`"vertical-rl"` or `"vertical-lr"`)
  /// applied strictly to `.diff-box > .diff-lines` so labels stay horizontal.
  let writingMode: String?

  /// The one label every diff is given, a line's and a box's alike.
  public static let defaultLabel = "Diff:"

  public init(
    _ mode: Mode,
    label: String = DiffView.defaultLabel,
    class: String = "",
    writingMode: String? = nil
  ) {
    self.mode = mode
    self.label = label
    self.`class` = `class`
    self.writingMode = writingMode
  }

  private var normalizedVerticalWritingMode: String? {
    guard let writingMode else { return nil }
    if stringEquals(writingMode, "vertical-rl") { return "vertical-rl" }
    if stringEquals(writingMode, "vertical-lr") { return "vertical-lr" }
    return nil
  }

  /// A page that builds one in the browser links its sheet here, while the
  /// server renders it.
  public static func preloadStyleSheet() {
    _ = DiffView(.text(old: "", new: "")).build()
  }

  public func build() -> DOM.Node {
    // A line's text as the pair it belongs to split it: the changed stretches
    // colored by the row they sit in. Changed white space is its own blank,
    // filled—never a glyph standing in for it, which a copy would carry.
    func segmentNodes(_ segments: [DiffSegment]) -> [DOM.Node] {
      segments.map { segment -> DOM.Node in
        switch segment {
        case .unchanged(let text):
          return DOM.Text(text)
        case .changed(let text):
          return Self.changed(text)
        }
      }
    }

    // A diff's lines, context and changes, in runs with a gap between.
    func rows<C: Sendable>(
      _ hunks: [[DiffEngine.Line<C>]],
      @HTMLBuilder content: (DiffEngine.Line<C>) -> [DOM.Node]
    ) -> DOM.Node {
      div {
        if hunks.isEmpty {
          p { "No diff." }
            .class("diff-note")
        }
        for (index, hunk) in hunks.enumerated() {
          if index > 0 {
            div { "⋯" }
              .class("diff-gap")
              .ariaHidden(true)
          }
          let positions = Self.linePositions(in: hunk)
          for (position, line) in hunk.enumerated() {
            div {
              span {
                switch line.kind {
                case .unchanged: " "
                case .removed: "−"
                case .inserted: "+"
                }
              }
              .class("diff-sign")
              .ariaHidden(true)
              span {
                content(line)
                // The line break it gained or lost: a blank at its end,
                // filled as a changed space is.
                if line.breakChanged {
                  span {}
                    .class("diff-changed diff-changed-break")
                    .data("blank", "true")
                    .title("Line break")
                }
              }
              .class("diff-content")
              .dir("auto")
            }
            .class("diff-row")
            .data(
              "diff-line",
              {
                switch line.kind {
                case .unchanged: return "unchanged"
                case .removed: return "removed"
                case .inserted: return "inserted"
                }
              }())
            .data("diff-at", positions[position])
          }
        }
      }
      .class("diff-lines")
      .build()
    }

    let isLine: Bool
    let modeName: String
    let body: DOM.Node
    switch mode {
    case .text(let old, let new):
      // "old → new", always (user, 2026-11-10: "X -> Y as 1 line wrapped", never the old text, the
      // arrow and the new text each on a line of its own, never the two woven into one text): one
      // line of running text, wrapped where it is long, the words that changed red in the old and
      // green in the new. The continuous text of 2026-11-09 misread "where is arrow".
      isLine = true
      modeName = "text"
      let hasOld = !stringIsEmpty(old)
      let hasNew = !stringIsEmpty(new)
      let pair: (old: [DiffSegment], new: [DiffSegment]) =
        (hasOld && hasNew) ? DiffEngine.refine(old: old, new: new) : ([], [])
      body = span {
        if hasOld {
          span { segmentNodes(hasNew ? pair.old : [.changed(old)]) }
            .class("diff-old")
            .dir("auto")
        }
        if hasOld && hasNew {
          span { "→" }
            .class("diff-arrow")
            .ariaHidden(true)
        }
        if hasNew {
          span { segmentNodes(hasOld ? pair.new : [.changed(new)]) }
            .class("diff-new")
            .dir("auto")
        }
      }
      .class("diff-content")
      .build()
    case .outline(let old, let new):
      isLine = true
      modeName = "outline"
      let hasOld = !stringIsEmpty(old)
      let hasNew = !stringIsEmpty(new)
      let pair: (old: [DiffSegment], new: [DiffSegment]) =
        (hasOld && hasNew) ? DiffEngine.outline(old: old, new: new) : ([], [])
      body = span {
        if hasOld {
          span { segmentNodes(hasNew ? pair.old : [.changed(old)]) }
            .class("diff-old")
            .dir("auto")
        }
        if hasOld && hasNew {
          span { "→" }
            .class("diff-arrow")
            .ariaHidden(true)
        }
        if hasNew {
          span { segmentNodes(hasOld ? pair.new : [.changed(new)]) }
            .class("diff-new")
            .dir("auto")
        }
      }
      .class("diff-content")
      .data("edge-fade-view", "expand")
      .build()
    case .choice(let old, let new):
      isLine = true
      modeName = "choice"
      body = span {
        if !stringIsEmpty(old) {
          span { span { old }.class("diff-changed") }
            .class("diff-old")
            .dir("auto")
        }
        if !stringIsEmpty(old) && !stringIsEmpty(new) {
          span { "→" }
            .class("diff-arrow")
            .ariaHidden(true)
        }
        if !stringIsEmpty(new) {
          span { span { new }.class("diff-changed") }
            .class("diff-new")
            .dir("auto")
        }
      }
      .class("diff-content")
      .data("edge-fade-view", "expand")
      .build()
    case .check(let ticked):
      isLine = true
      modeName = "check"
      body = span {
        span {
          // The ballot box with check, held to its text form by U+FE0E: a
          // color emoji would ignore the green and the red.
          span { "\u{2611}\u{FE0E}" }
            .class("diff-changed")
            .ariaHidden(true)
          span { ticked ? "Ticked" : "Unticked" }
            .class("diff-visually-hidden")
        }
        .class(ticked ? "diff-new" : "diff-old")
        .title(ticked ? "Ticked" : "Unticked")
      }
      .class("diff-content")
      .build()
    case .passage(let old, let new):
      isLine = false
      modeName = "passage"
      body = rows([DiffEngine.lines(old: old, new: new)]) { line in
        segmentNodes(line.segments)
      }
    case .code(let old, let new, let markup):
      isLine = false
      modeName = "code"
      let lines = DiffEngine.lines(old: old, new: new, markup: markup)
      body = rows([lines]) { line in
        if markup {
          Self.syntaxSegmentNodes(line.segments, language: .xml)
        } else {
          segmentNodes(line.segments)
        }
      }
    #if SERVER
      case .rendered(let old, let new):
        isLine = false
        modeName = "rendered"
        if let new {
          body = rows([DiffEngine.lines(old: old, new: new)]) { line in
            // Which characters of the line changed, one flag a character, so
            // each run can be split where the change starts and ends and keep
            // its own setting either side.
            let flags: [Bool] = line.segments.flatMap { segment -> [Bool] in
              switch segment {
              case .unchanged(let text): return [Bool](repeating: false, count: text.unicodeScalars.count)
              case .changed(let text): return [Bool](repeating: true, count: text.unicodeScalars.count)
              }
            }
            let starts = line.content.tokens.reduce(into: [0]) { $0.append($0.last! + $1.text.unicodeScalars.count) }
            let regionChanged = line.hasNote(.region)
            // One parted from its pair by the kind of break before it shows
            // the break; a look-alike says which characters on hover.
            if line.hasNote(.breakKind) {
              span { line.content.opensBlock ? "¶ " : "↵ " }
                .class("diff-break")
                .title(line.content.opensBlock ? "Paragraph break" : "Line break")
            }
            span {
              for (index, token) in line.content.tokens.enumerated() {
                let own = Array(flags[min(starts[index], flags.count)..<min(starts[index + 1], flags.count)])
                switch token.kind {
                case .text:
                  for run in Self.runs(token.text, own) {
                    if run.changed {
                      span { run.text }
                        .class("diff-changed")
                        .data("blank", DiffEngine.isSpace(run.text))
                        .data("style", token.style.joined(separator: " "))
                        .title(Self.title(of: line, run.text))
                    } else {
                      span { run.text }
                        .data("style", token.style.joined(separator: " "))
                    }
                  }
                case .formula:
                  // A formula is compared whole (its MathML, `TEIMath.markup`),
                  // drawn as the page draws it, and colored whole.
                  if let formula = TEIRenderer.math(markup: token.text) {
                    if own.contains(true) {
                      span { TEIMathView(formula) }
                        .class("diff-changed")
                    } else {
                      TEIMathView(formula)
                    }
                  }
                case .figure:
                  let figureTitle = (own.contains(true) || regionChanged) ? Self.title(of: line, token.text) : ""
                  let figureSpan = span {
                    if regionChanged {
                      token.text.isEmpty ? "[Figure—region changed]" : "[Figure: \(token.text)—region changed]"
                    } else {
                      token.text.isEmpty ? "[Figure]" : "[Figure: \(token.text)]"
                    }
                  }
                  .class(own.contains(true) || regionChanged ? "diff-figure diff-changed" : "diff-figure")
                  if !figureTitle.isEmpty {
                    figureSpan.title(figureTitle)
                  } else {
                    figureSpan
                  }
                }
              }
            }
            .data("role", line.content.role)
          }
        } else {
          body = p { "Fix the markup to see the rendered diff." }
            .class("diff-note")
            .build()
        }
    #endif
    }

    let verticalWritingMode = normalizedVerticalWritingMode
    let rootClass = stringIsEmpty(`class`) ? "diff-view" : stringJoin(["diff-view", `class`], separator: " ")
    return div {
      if !stringIsEmpty(label) {
        // Every label wears the diff mark, a line's and a box's alike.
        DiffLabelView(label)
      }
      if isLine {
        body
      } else {
        if let verticalWritingMode {
          div { body }
            .class("diff-box")
            .data("writing-mode", verticalWritingMode)
        } else {
          div { body }
            .class("diff-box")
        }
      }
    }
    .class(rootClass)
    .data("shape", isLine ? "line" : "box")
    .data("diff-mode", modeName)
    .style {
      selector("&") {
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightSmall22)
        color(colorSubtle)
        minWidth(0)
      }
      // Under the field, at its edge, where a box diff's label stands too
      // (user, 2026-11-05: the two labels align). Spaced by gaps alone: the
      // label from its values here, the line from what stands above it by
      // the column that holds it.
      selector("&[data-shape='line']") {
        display(.flex)
        flexWrap(.nowrap)
        // The label's mark and the values each stand on a 22px line, so
        // the tops meet: a baseline sat the label's boxed mark off the
        // values' text.
        alignItems(.flexStart)
        columnGap(spacing4)
        overflowWrap(.anywhere)
      }
      // The values beside the label, old → new on one line (user,
      // 2026-10-22): a long one fades out at its edge, scrolls sideways and
      // opens on a tap (EdgeFadeView.swift), wrapped inside this column
      // alone: the label's column stays as it is, so the two are not mixed.
      // A diff of several lines is the box's.
      selector("&[data-shape='line']:not([data-diff-mode='text']) > .diff-content") {
        display(.flex)
        flexWrap(.nowrap)
        flex(1, 1, px(0))
      }
      edgeFadeView("&[data-shape='line']:not([data-diff-mode='text']) > .diff-content")
      // A text's old → new is running text in this column (user, 2026-11-10): its two values and the
      // arrow are words of one line, wrapped where it is long, never three columns or three lines.
      selector("&[data-shape='line'][data-diff-mode='text'] > .diff-content") {
        display(.block)
        flex(1, 1, px(0))
        minWidth(0)
      }
      selector("&[data-shape='box']") {
        display(.flex)
        flexDirection(.column)
        alignItems(.stretch)
        gap(spacing4)
      }
      // A field's own frame, as tall as a reader's pane at most, then
      // scrolled; inset 16 on every side, as every box is.
      descendant(".diff-box") {
        border(borderWidthBase, .solid, borderColorSubtle)
        borderRadius(borderRadiusBase)
        padding(spacing16)
        maxHeight(size256)
        overflow(.auto)
        minWidth(0)
      }
      descendant(".diff-lines") {
        display(.flex)
        flexDirection(.column)
        minWidth(0)
      }
      selector("& .diff-box[data-writing-mode='vertical-rl'] > .diff-lines") {
        CSS.Property("writing-mode", "vertical-rl")
      }
      selector("& .diff-box[data-writing-mode='vertical-lr'] > .diff-lines") {
        CSS.Property("writing-mode", "vertical-lr")
      }
      selector(
        "& .diff-box[data-writing-mode='vertical-rl'] > .diff-lines",
        "& .diff-box[data-writing-mode='vertical-lr'] > .diff-lines"
      ) {
        CSS.Property("block-size", "max-content")
        CSS.Property("min-block-size", "100%")
        CSS.Property("max-inline-size", size256.value)
        boxSizing(.borderBox)
      }
      selector(
        "& .diff-box[data-writing-mode='vertical-rl'] > .diff-lines > .diff-row > .diff-sign",
        "& .diff-box[data-writing-mode='vertical-lr'] > .diff-lines > .diff-row > .diff-sign"
      ) {
        CSS.Property("inline-size", "1em")
        textAlign(.center)
      }
      descendant(".diff-row") {
        display(.flex)
        alignItems(.baseline)
        gap(spacing8)
        CSS.Property("min-block-size", lineHeightSmall22.value)
      }
      // A box of lines gives its sides' inset to each line, so a changed
      // line's tint runs from edge to edge, and has none above or below
      // its lines (user, 2026-10-10): the first and last line meet the
      // border, as a code view's do.
      selector("& .diff-box:has(> .diff-lines)") {
        padding(0)
      }
      selector("& .diff-box > .diff-lines > .diff-row") {
        paddingInlineStart(spacing8)
      }
      // A field's text stands where the field's own words do (user,
      // 2026-11-05): a text or passage box not paired with a code pane
      // (unpaired, or paired with a plain text field, `data-passage-source`
      // "field") is inset 12 on every side, as TextAreaView's, each line's
      // sign in that inset, so a word sits under the same word above. A box
      // paired with a code pane lines up with the code's lines instead.
      selector("&:is([data-diff-mode='text'], [data-diff-mode='passage']) .diff-box:not([data-passage-source='code']) > .diff-lines") {
        paddingBlock(spacing12)
      }
      selector("&:is([data-diff-mode='text'], [data-diff-mode='passage']) .diff-box:not([data-passage-source='code']) > .diff-lines > .diff-row") {
        position(.relative)
        paddingInlineStart(spacing12)
        paddingInlineEnd(spacing12)
      }
      selector("&:is([data-diff-mode='text'], [data-diff-mode='passage']) .diff-box:not([data-passage-source='code']) > .diff-lines > .diff-row > .diff-sign") {
        position(.absolute)
        CSS.Property("inset-inline-start", "calc((\(spacing12.value) - 1ch) / 2)")
      }
      descendant(".diff-sign") {
        flexShrink(0)
        CSS.Property("inline-size", "1ch")
        whiteSpace(.pre)
        userSelect(.none)
      }
      descendant(".diff-content") {
        minWidth(0)
        whiteSpace(.preWrap)
        overflowWrap(.anywhere)
      }
      selector("& .diff-box[data-passage-linked='true'] .diff-row") {
        CSS.Property("min-block-size", "var(--passage-line-height, 0px)")
      }
      // Wrapped beside a source, its text the source line's width (the
      // sync's `--passage-column`): the same breaks, line for line.
      selector("& .diff-box[data-passage-wrap='true'][style*='--passage-column'] .diff-content") {
        CSS.Property("flex", "0 0 var(--passage-column)")
        CSS.Property("inline-size", "var(--passage-column)")
      }
      selector("& .diff-box[data-passage-wrap='true'][style*='--passage-column'] .diff-lines") {
        CSS.Property("inline-size", "max-content")
        CSS.Property("min-inline-size", "100%")
      }
      // The shift in each row, so the row's own color runs under it.
      selector("& .diff-box[style*='--passage-shift']:not([style*='--code-start']) > .diff-lines > .diff-row") {
        // The sign kept where every diff's is, under its "± Diff" (user,
        // 2026-11-17); the gap after it takes the shift, so the text still
        // meets its code's.
        CSS.Property("column-gap", "max(0px, calc(\(spacing8.value) + var(--passage-shift, 0px)))")
      }
      // A reader's page diff: its text at its code's edge (`--code-start`,
      // PassageDiffSyncView), each sign centered in the room before it.
      selector("& .diff-box[style*='--code-start'] > .diff-lines > .diff-row") {
        paddingInlineStart(0).important()
        CSS.Property("column-gap", "0").important()
      }
      selector("& .diff-box[style*='--code-start'] > .diff-lines > .diff-row > .diff-sign") {
        CSS.Property("inline-size", "var(--code-start)")
        textAlign(.center)
      }
      selector("& .diff-box[data-passage-wrap='false'] .diff-lines") {
        CSS.Property("inline-size", "max-content")
        CSS.Property("min-inline-size", "100%")
      }
      selector("& .diff-box[data-passage-wrap='false'] .diff-content") {
        whiteSpace(.pre)
        overflowWrap(.normal)
        flexShrink(0)
      }
      descendant(".diff-gap") {
        paddingInlineStart(calc(ch(1) + spacing8))
        userSelect(.none)
      }
      // What the tick says, for a reader who does not see its color.
      descendant(".diff-visually-hidden") {
        position(.absolute)
        width(px(1))
        height(px(1))
        overflow(.hidden)
        clip(rect(px(0), px(0), px(0), px(0)))
        whiteSpace(.nowrap)
      }
      descendant(".diff-note") {
        fontStyle(.italic)
        margin(0)
      }
      // A line's diff—"old → new" under a field—has no line to tint: its
      // changed characters are colored, red where they were, green where
      // they are, on nothing (user, 2026-10-08). The fill is a box's, over
      // its line's tint.
      selector("& .diff-old .diff-changed") {
        color(colorRed)
      }
      selector("& .diff-new .diff-changed") {
        color(colorGreen)
      }
      // A changed blank has no color to show: it is filled, as Xcode fills
      // one, in the subtle red or green a box's changed line is tinted.
      selector("& .diff-old .diff-changed[data-blank='true']") {
        backgroundColor(backgroundColorRedSubtle)
      }
      selector("& .diff-new .diff-changed[data-blank='true']") {
        backgroundColor(backgroundColorGreenSubtle)
      }
      // A line break gained or lost: a blank one character wide at the
      // line's end.
      descendant(".diff-changed-break") {
        display(.inlineBlock)
        width(ch(1))
        height(em(1))
        verticalAlign(.textBottom)
      }
      #if SERVER
        // Syntax roles inside code diff panes (both unchanged context lines and
        // unchanged runs on modified lines); `.diff-changed` rules below keep
        // changed spans white (`colorOnSolid`) on solid red/green.
        CodeSyntax.highlightCSS("&[data-diff-mode='code'] .diff-content")
      #endif
      // A changed line reads in the base color on its subtle tint, red
      // where it was, green where it is; the characters that changed in it
      // stand out on the solid red or green, in white in both themes, as
      // every solid fill's text is (user, 2026-10-12): the palette's
      // solids are 3:1 against white by design.
      // The same tokens as everywhere: no colors of the diff's own.
      selector("& .diff-row[data-diff-line='removed']") {
        backgroundColor(backgroundColorRedSubtle)
        color(colorBase)
      }
      selector("& .diff-row[data-diff-line='inserted']") {
        backgroundColor(backgroundColorGreenSubtle)
        color(colorBase)
      }
      selector("& .diff-row[data-diff-line='removed'] .diff-changed") {
        backgroundColor(backgroundColorRed)
        color(colorOnSolid)
        borderRadius(borderRadiusMinimal)
        webkitBoxDecorationBreak(.clone)
        boxDecorationBreak(.clone)
      }
      selector("& .diff-row[data-diff-line='inserted'] .diff-changed") {
        backgroundColor(backgroundColorGreen)
        color(colorOnSolid)
        borderRadius(borderRadiusMinimal)
        webkitBoxDecorationBreak(.clone)
        boxDecorationBreak(.clone)
      }
      // From the old to the new, in the direction the line reads: the
      // arrow's own box holds the space either side of it, so it wraps
      // with the text it sits in.
      descendant(".diff-arrow") {
        display(.inlineBlock)
        paddingInline(spacing4)
      }
      descendant(".diff-arrow:dir(rtl)") {
        transform(scaleX(-1))
      }

      // Code: as it is written, monospaced, its indentation kept.
      // At CodeEditorView's size, so a page's diff and its editor run line
      // for line.
      selector("&[data-diff-mode='code'] .diff-box") {
        fontFamily(typographyFontMono)
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightSmall22)
      }
      selector("&[data-diff-mode='code'] .diff-row") {
        CSS.Property("min-block-size", lineHeightSmall22.value)
      }

      // Rendered: the reading's own type, each line set as it reads.
      selector("&[data-diff-mode='rendered'] .diff-box") {
        fontFamily(typographyFontSerif)
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightMedium26)
        // Ligatures only where the print has them (user, 2026-10-31): automatic
        // Latin ligatures off while keeping OpenType `calt` (contextual alternates)
        // active for Mongolian/Manchu, Hebrew, Ethiopic, etc.; a marked one
        // (`ligature`) joined.
        CSS.Property("font-variant-ligatures", "no-common-ligatures no-discretionary-ligatures no-historical-ligatures")
      }
      selector(
        "&[data-diff-mode='rendered'] .diff-box:is(:lang(ar), :lang(ara), :lang(arb), :lang(fa), :lang(fas), :lang(ur), :lang(urd), :lang(hy), :lang(hye))",
        "&[data-diff-mode='rendered'] .diff-box :is(:lang(ar), :lang(ara), :lang(arb), :lang(fa), :lang(fas), :lang(ur), :lang(urd), :lang(hy), :lang(hye))"
      ) {
        CSS.Property("font-variant-ligatures", "common-ligatures no-discretionary-ligatures no-historical-ligatures")
      }
      selector("&[data-diff-mode='rendered'] .diff-row") {
        CSS.Property("min-block-size", lineHeightMedium26.value)
      }
      // A reading's lines come spaced as XML text is displayed
      // (`TEIRenderer`): what white space is left is the page's own—one
      // space between words, a `<space/>`'s width, preserved white space—
      // and is drawn as it is, a changed blank with its fill.
      selector("& [data-role='heading']", "& [data-role='speaker']") {
        fontWeight(fontWeightSemiBold)
      }
      descendant("[data-role='stage']") {
        fontStyle(.italic)
      }
      selector("& [data-role^='forme']", "& [data-role='page']", "& .diff-figure", "& .diff-break") {
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
      }
      descendant(".diff-figure") {
        fontStyle(.italic)
      }
      descendant("[data-style~='italic']") { fontStyle(.italic) }
      // A source's bold run, as transcribed: content, so it stays bold.
      descendant("[data-style~='bold']") { fontWeight(fontWeightBold) }
      descendant("[data-style~='underline']") { textDecoration(.underline) }
      descendant("[data-style~='smallcaps']") { CSS.Property("font-variant-caps", "small-caps") }
      selector("& [data-style~='ligature']", "&[data-diff-mode='rendered'] .diff-box [data-style~='ligature']") {
        CSS.Property("font-variant-ligatures", "common-ligatures discretionary-ligatures")
      }
      descendant("[data-style~='sub']") {
        verticalAlign(.sub)
        fontSize(em(0.75))
        lineHeight(0)
      }
      descendant("[data-style~='sup']") {
        verticalAlign(.super)
        fontSize(em(0.75))
        lineHeight(0)
      }
    }
    .build()
  }
}

extension DiffView {
  /// The line of the new text a row stands at, from 1: a kept or inserted
  /// line's own; a removed line's, the line it stands before—what came
  /// after it in the old text, now—or, at the end, after the last. So a
  /// client finds the row for a line of the text being edited, gaps between
  /// runs included (`ReviseHydration` scrolls the box to the caret's).
  /// Every row's `data-diff-at` line number in one O(N) pass, matching `at`:
  /// a kept or inserted line's own `newNumber`; a removed line's next
  /// non-nil `newNumber` in the hunk, else the previous non-nil `newNumber + 1`,
  /// else `1`.
  static func linePositions<C: Sendable>(in hunk: [DiffEngine.Line<C>]) -> [Int] {
    var out = [Int](repeating: 1, count: hunk.count)
    var prevPlusOne: Int? = nil
    for i in 0..<hunk.count {
      if let number = hunk[i].newNumber {
        out[i] = number
        prevPlusOne = number + 1
      } else if let fallback = prevPlusOne {
        out[i] = fallback
      }
    }
    var nextNumber: Int? = nil
    var i = hunk.count - 1
    while i >= 0 {
      if let number = hunk[i].newNumber {
        nextNumber = number
      } else if let next = nextNumber {
        out[i] = next
      }
      i -= 1
    }
    return out
  }

  static func at<C: Sendable>(_ position: Int, in hunk: [DiffEngine.Line<C>]) -> Int {
    if let number = hunk[position].newNumber { return number }
    var index = position + 1
    while index < hunk.count {
      if let number = hunk[index].newNumber { return number }
      index += 1
    }
    index = position - 1
    while index >= 0 {
      if let number = hunk[index].newNumber { return number + 1 }
      index -= 1
    }
    return 1
  }

  /// A changed stretch, exactly its characters. White space alone is
  /// marked as such (`data-blank`): on a line of a box the fill shows it,
  /// and a line's diff, which colors only, fills it too.
  static func changed(_ text: String) -> DOM.Node {
    span { text }
      .class("diff-changed")
      .data("blank", DiffEngine.isSpace(text))
      .build()
  }

  /// Renders a code diff line's segments with `CodeSyntax` spans on
  /// unchanged runs while leaving `.diff-changed` spans uncolored so solid
  /// red/green highlights always carry crisp `colorOnSolid` foregrounds.
  static func syntaxSegmentNodes(_ segments: [DiffSegment], language: CodeSyntax.Language) -> [DOM.Node] {
    var totalBytes = 0
    var hasUnchanged = false
    for segment in segments {
      switch segment {
      case .unchanged(let text):
        hasUnchanged = true
        totalBytes += text.utf8.count
      case .changed(let text):
        totalBytes += text.utf8.count
      }
    }
    // Skip syntax tokenization and UTF-16 copies when no unchanged segment
    // exists (including coarse-fallback oversized lines) or when the line
    // exceeds `DiffEngine.maxRefinementLineBytes`.
    if !hasUnchanged || totalBytes > DiffEngine.maxRefinementLineBytes {
      var direct: [DOM.Node] = []
      direct.reserveCapacity(segments.count)
      for segment in segments {
        switch segment {
        case .unchanged(let text):
          direct.append(DOM.Text(text))
        case .changed(let text):
          direct.append(Self.changed(text))
        }
      }
      return direct
    }
    var byteBuffer: [UInt8] = []
    byteBuffer.reserveCapacity(totalBytes)
    for segment in segments {
      switch segment {
      case .unchanged(let text), .changed(let text):
        byteBuffer.append(contentsOf: text.utf8)
      }
    }
    let tokens = CodeSyntax.tokens(byteBuffer, language: language)
    var out: [DOM.Node] = []
    var cursor = 0
    var tokenIndex = 0
    for segment in segments {
      switch segment {
      case .changed(let text):
        let length = Array(text.utf16).count
        out.append(Self.changed(text))
        cursor += length
      case .unchanged(let text):
        let units = Array(text.utf16)
        let segStart = cursor
        let segEnd = cursor + units.count
        while tokenIndex < tokens.count && tokens[tokenIndex].end <= segStart {
          tokenIndex += 1
        }
        var local = segStart
        var scan = tokenIndex
        while scan < tokens.count && tokens[scan].start < segEnd {
          let token = tokens[scan]
          if token.end > segStart {
            let s = max(local, token.start)
            let e = min(segEnd, token.end)
            if local < s {
              out.append(DOM.Text(String(decoding: units[(local - segStart)..<(s - segStart)], as: UTF16.self)))
            }
            if s < e {
              out.append(
                span { String(decoding: units[(s - segStart)..<(e - segStart)], as: UTF16.self) }
                  .data("code-kind", token.kind.highlightName)
                  .build())
              local = e
            }
          }
          if token.end <= segEnd { tokenIndex = scan + 1 }
          scan += 1
        }
        if local < segEnd {
          out.append(DOM.Text(String(decoding: units[(local - segStart)..<(segEnd - segStart)], as: UTF16.self)))
        }
        cursor = segEnd
      }
    }
    return out
  }
}

#if SERVER
  extension DiffView {
    /// A run of a token's text and whether it changed.
    struct Run {
      let text: String
      let changed: Bool
    }

    /// A token's text split where its characters' flags change.
    static func runs(_ text: String, _ flags: [Bool]) -> [Run] {
      var out: [Run] = []
      var current = ""
      var state = flags.first ?? false
      for (index, scalar) in text.unicodeScalars.enumerated() {
        let flag = index < flags.count ? flags[index] : false
        if flag != state && !current.isEmpty {
          out.append(Run(text: current, changed: state))
          current = ""
        }
        state = flag
        current.unicodeScalars.append(scalar)
      }
      if !current.isEmpty { out.append(Run(text: current, changed: state)) }
      return out
    }

    /// What a changed run says on hover: all active invisible/structural notes
    /// (look-alike code points, spacing, figure region, and break kind).
    static func title(of line: DiffEngine.Line<DiffEngine.RenderedLine>, _ text: String) -> String {
      var parts: [String] = []
      if line.hasNote(.lookalike) {
        parts.append(
          "Look-alike characters: "
            + text.unicodeScalars.map { String(format: "U+%04X", $0.value) }.joined(separator: " "))
      }
      if line.hasNote(.spacing) {
        parts.append("Spacing changed")
      }
      if line.hasNote(.region) {
        parts.append("Figure region changed")
      }
      if line.hasNote(.breakKind) {
        parts.append(line.content.opensBlock ? "Paragraph break" : "Line break")
      }
      return parts.joined(separator: "; ")
    }
  }
#endif

extension DiffView {
  /// The words a text's diff puts in and takes out, as a diffstat counts a
  /// field's size: its words alone—white space and punctuation count for
  /// nothing—compared as `text` compares them, byte for byte.
  public static func wordCount(old: String, new: String) -> (added: Int, removed: Int) {
    func words(_ text: String) -> [[UInt8]] {
      DiffEngine.tokens(text).compactMap { token -> [UInt8]? in
        guard let first = token.utf8.first else { return nil }
        switch first {
        case 0x30...0x39, 0x41...0x5A, 0x61...0x7A, 0x5F, 0x80...0xFF: return Array(token.utf8)
        default: return nil
        }
      }
    }
    return count(DiffEngine.edits(old: words(old), new: words(new)))
  }

  /// The lines a passage's or a source's diff marks "+" and "−", as a
  /// diffstat counts them.
  ///
  /// Counted from the lines' edit script alone: the diff marks exactly
  /// those lines, and refining each changed pair word by word, as the view
  /// draws it, changes no count. A rewrite of every line (a re-derived
  /// page) would otherwise be refined in full just to be counted.
  public static func lineCount(old: String, new: String) -> (added: Int, removed: Int) {
    func countLines(_ text: String) -> Int {
      if text.utf8.isEmpty { return 0 }
      var count = 1
      for b in text.utf8 where b == 0x0A { count += 1 }
      return count
    }
    if old.utf8.isEmpty { return (added: countLines(new), removed: 0) }
    if new.utf8.isEmpty { return (added: 0, removed: countLines(old)) }
    if old.utf8.count == new.utf8.count && old.utf8.elementsEqual(new.utf8) {
      return (added: 0, removed: 0)
    }
    // No text is no lines, as the diff splits it (`DiffEngine.lines`).
    func lines(_ text: String) -> [[UInt8]] {
      if text.utf8.isEmpty { return [] }
      return text.utf8.split(separator: 0x0A, omittingEmptySubsequences: false).map(Array.init)
    }
    return count(DiffEngine.edits(old: lines(old), new: lines(new)))
  }

  static func count(_ script: [DiffEngine.Edit]) -> (added: Int, removed: Int) {
    var added = 0
    var removed = 0
    for edit in script {
      switch edit {
      case .insert: added += 1
      case .delete: removed += 1
      case .keep: break
      }
    }
    return (added, removed)
  }
}
