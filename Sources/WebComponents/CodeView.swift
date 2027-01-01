#if SERVER
  import CSSBuilder
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import WebTypes

  /// Raw text, shown as code: monospaced, on one quiet code surface, and
  /// colored by the site's syntax tokens rather than by a highlight.js theme.
  ///
  /// The coloring itself happens on the client, and only for a block someone
  /// can actually see—see `CodeHydration`. A document of a few hundred
  /// thousand characters is not worth coloring until it is open.
  public struct CodeView: HTMLContent {
    let text: String
    let language: String
    /// Whether the block is numbered. A file is; a fragment lifted out of one
    /// is not, because its line 1 is not the document's.
    let showLineNumbers: Bool
    /// The text's accessible name when it can be edited in place
    /// (`CodeEditorView`); nil for a block that is only read.
    let editableLabel: String?
    /// Each line its own, numbered (user, 2026-10-12): wide—the lines as
    /// stored, never wrapped, scrolling sideways—unless an ancestor says
    /// Reflow (`[data-reflow='true']`), when a long line wraps as plain
    /// text does, its continuation at column 0 and unnumbered.
    let lined: Bool
    /// A reader's hidden XML still has exact text and numbered lines in
    /// HTML. Its syntax is painted over those lines when they first show.
    let colorLinesOnReveal: Bool

    public init(
      _ text: String, language: String = "xml", showLineNumbers: Bool = true, editableLabel: String? = nil,
      lined: Bool = false, colorLinesOnReveal: Bool = false
    ) {
      self.text = text
      self.language = language
      self.showLineNumbers = showLineNumbers
      self.editableLabel = editableLabel
      self.lined = lined
      self.colorLinesOnReveal = colorLinesOnReveal
    }

    /// Read-only syntax is included in the HTML so it does not depend on
    /// visibility observers or the browser's Custom Highlight support.
    private var syntaxTokens: [CodeSyntax.Token] {
      guard let syntax else { return [] }
      let grammar: CodeSyntax.Language = syntax == "xml" ? .xml : (syntax == "json" ? .json : .markdown)
      return CodeSyntax.tokens(Array(text.utf8), language: grammar)
    }

    private func colored(
      _ range: Range<Int>, units: [UInt16], tokens: [CodeSyntax.Token], tokenCursor: inout Int
    ) -> [DOM.Node] {
      guard syntax != nil else { return [DOM.Node.text(String(decoding: units[range], as: UTF16.self))] }
      while tokenCursor < tokens.count && tokens[tokenCursor].end <= range.lowerBound {
        tokenCursor += 1
      }
      var nodes: [DOM.Node] = []
      var cursor = range.lowerBound
      var index = tokenCursor
      while index < tokens.count && tokens[index].start < range.upperBound {
        let token = tokens[index]
        if token.end > range.lowerBound {
          let start = max(cursor, token.start), end = min(range.upperBound, token.end)
          if cursor < start { nodes.append(DOM.Node.text(String(decoding: units[cursor..<start], as: UTF16.self))) }
          if start < end {
            nodes.append(
              span { String(decoding: units[start..<end], as: UTF16.self) }
                .data("code-kind", token.kind.highlightName).build())
            cursor = end
          }
        }
        if token.end <= range.upperBound {
          tokenCursor = index + 1
        }
        index += 1
      }
      if cursor < range.upperBound { nodes.append(DOM.Node.text(String(decoding: units[cursor..<range.upperBound], as: UTF16.self))) }
      return nodes
    }

    /// Each line its own block (`lined`), its line feed in it, so the text
    /// reads, copies and edits as written; its number its own
    /// (`CodeLines.numberAttribute`), never a counter run across the lines.
    @HTMLBuilder
    private func linedContent(_ all: [(text: String, indent: Int)]) -> [DOM.Node] {
      var offset = 0
      let paintsHere = editableLabel == nil && !colorLinesOnReveal
      let units = paintsHere ? Array(text.utf16) : []
      let tokens = paintsHere ? syntaxTokens : []
      var tokenCursor = 0
      for (index, line) in all.enumerated() {
        let value = line.text + (index < all.count - 1 ? "\n" : "")
        let end = paintsHere ? offset + value.utf16.count : offset
        span {
          if paintsHere {
            colored(offset..<end, units: units, tokens: tokens, tokenCursor: &tokenCursor)
          } else {
            DOM.Node.text(value)
          }
        }
          .class("code-line")
          .addingAttribute(CodeLines.numberAttribute, "\(index + 1)")
        offset = end
      }
    }

    /// "1\n2\n3…"—as many as the text has lines.
    static func lineNumbers(of text: String) -> String {
      var out = ""
      var line = 1
      let count = text.split(separator: "\n", omittingEmptySubsequences: false).count
      while line <= count {
        out += line == 1 ? "1" : "\n\(line)"
        line += 1
      }
      return out
    }

    /// The grammar its highlights read it by (`CodeSyntax`): XML, JSON or
    /// Markdown; another language is left to highlight.js.
    private var syntax: String? {
      switch language {
      case "xml", "tei", "html": return "xml"
      case "json": return "json"
      case "markdown", "md": return "markdown"
      default: return nil
      }
    }

    /// The code element, named its grammar when it has one of them.
    private func syntaxed<Element: HTMLElementBuildable>(_ element: Element) -> Element {
      guard let syntax else { return element }
      return element.data("code-syntax", syntax)
    }

    public func build() -> DOM.Node {
      pre {
        // The numbers are a column of their own rather than a counter on each
        // line: a highlighter needs the code to be one run of text, and a
        // wrapped line would put the gutter out of step with it anyway. So the
        // lines do not wrap—they scroll, as they do in an editor—and the
        // gutter stays put while they do.
        if showLineNumbers && !lined {
          span { Self.lineNumbers(of: text) }
            .class("code-gutter")
            .ariaHidden(true)
        }

        if lined {
          let all = CodeLines.lines(of: text)
          let numbered = syntaxed(code { linedContent(all) }.class("code-code language-\(language)"))
            .data("code-lined", "true")
            .style { customProperty("--gutter", CodeLines.gutter(lines: all.count)) }
          if let editableLabel {
            // Its numbers drawn beside it, never in it: the editable text
            // is the browser's alone, so its undo is never reset
            // (`CodeEditorHydration.number`, measured as CodeMirror does).
            div {}.class("code-gutter-lines").ariaHidden(true)
            numbered
              .addingAttribute("contenteditable", "plaintext-only")
              .spellcheck(false)
              .addingAttribute("autocapitalize", "off")
              .addingAttribute("autocorrect", "off")
              .role("textbox")
              .addingAttribute("aria-multiline", "true")
              .ariaLabel(editableLabel)
              .data("code-editing", "true")
          } else if colorLinesOnReveal && syntax != nil {
            numbered
          } else {
            numbered.data("code-colored", "true")
          }
        } else if let editableLabel {
          // The colored text is the text edited: one layer, so a selection
          // is the browser's own over the colors, and a drag past the edge
          // scrolls the pane as any text's does. It is colored by
          // highlights over its text node (`CodeEditorHydration`), never
          // by rewriting it, which would lose the caret.
          syntaxed(code { text }.class("code-code language-\(language)"))
            .addingAttribute("contenteditable", "plaintext-only")
            .spellcheck(false)
            .addingAttribute("autocapitalize", "off")
            .addingAttribute("autocorrect", "off")
            .role("textbox")
            .addingAttribute("aria-multiline", "true")
            .ariaLabel(editableLabel)
            .data("code-editing", "true")
        } else {
          var tokenCursor = 0
          syntaxed(
            code { colored(0..<text.utf16.count, units: Array(text.utf16), tokens: syntaxTokens, tokenCursor: &tokenCursor) }
              .class("code-code language-\(language)")
          )
            .data("code-colored", "true")
        }
      }
      .class("code-view")
      .dir("ltr")
      .data("lined", lined)
      .style {
        selector("&") {
          display(.flex)
          flexDirection(.row)
          alignItems(.flexStart)
          gap(spacing12)
          direction(.ltr)
          CSS.Property("unicode-bidi", "isolate")
          fontFamily(typographyFontMono)
          // CodeEditorView's own size (user, 2026-10-08): code reads at one
          // size whether it can be edited or not, line for line.
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightSmall22)
          color(syntaxPlainText)
          backgroundColor(backgroundColorNeutralSubtle)
          whiteSpace(.pre)
          // Standalone files own horizontal scrolling and rounded clipping.
          // Reader/editor panes override this when they own the scrollport.
          minWidth(0)
          maxWidth(perc(100))
          boxSizing(.borderBox)
          overflowX(.auto)
          borderRadius(borderRadiusBase)
          margin(0)
          padding(spacing16)
        }
        descendant(".code-gutter") {
          position(.sticky)
          insetInlineStart(px(0))
          flexGrow(0)
          flexShrink(0)
          textAlign(.end)
          color(colorSubtle)
          backgroundColor(backgroundColorNeutralSubtle)
          userSelect(.none)
          paddingInlineEnd(spacing8)
          borderInlineEnd(borderWidthBase, .solid, borderColorSubtle)
        }
        descendant(".code-code") {
          flexGrow(0)
          flexShrink(0)
          fontFamily(typographyFontMono)
          backgroundColor(.transparent)
          color(.inherit)
          padding(0)
        }
        // Lined: each line a block, numbered in a gutter by its own number
        // (`CodeLines.numberAttribute`, never part of the text). Never a
        // counter run across the lines: a line laid out only as it comes
        // into view (`content-visibility: auto`, a reader's pane) is
        // style-contained, and its number read no counter from outside it:
        // every line read 0 (user, 2026-11-05). Wide: the lines as stored,
        // never wrapped, scrolling sideways.
        // The number's column: its digits (`--gutter`, the widest number's
        // in ch) with the same inset either side (user, 2026-10-15), so no
        // number touches the edge or the code; 4px each (user, 2026-10-27:
        // 8 left a wide margin before every line). The code itself is set off
        // by it, not each line's block: text an editor holds outside a
        // line's block (typed into it emptied, pasted) is set off as well.
        selector("&[data-lined='true'] .code-code") {
          CSS.Property("padding-inline-start", "calc(var(--gutter) + 2 * \(spacing4.value))")
          CSS.Property("min-height", "1lh")
          boxSizing(.borderBox)
        }
        selector("&[data-lined='true'] .code-line") {
          display(.block)
          position(.relative)
          CSS.Property("min-height", "1lh")
        }
        // Reflowed (an ancestor's Reflow, user 2026-10-12): wrapped as plain
        // text, no sideways scroll; a continuation starts at column 0, no
        // indent inherited or added, and has no number.
        selector("[data-reflow='true'] &[data-lined='true']") {
          whiteSpace(.preWrap)
          overflowX(.visible)
        }
        selector("[data-reflow='true'] &[data-lined='true'] .code-code") {
          flexShrink(1)
          minWidth(0)
          width(perc(100))
        }
        selector("[data-reflow='true'] &[data-lined='true'] .code-line") {
          overflowWrap(.anywhere)
        }
        // An editor numbers its lines in a gutter of its own, measured: a
        // line typed into a line's block is a line of its own.
        selector("&[data-lined='true']:has(.code-gutter-lines)") { position(.relative) }
        selector("&[data-lined='true'] .code-code[data-code-editing='true'] .code-line::before") {
          CSS.Property("content", "none")
        }
        descendant(".code-gutter-lines") {
          position(.absolute)
          insetBlockStart(px(0))
          insetInlineStart(px(0))
          pointerEvents(.none)
          userSelect(.none)
          color(colorSubtle)
        }
        descendant(".code-gutter-lines > span") {
          position(.absolute)
          insetInlineStart(px(0))
          CSS.Property("width", "calc(var(--gutter) + 2 * \(spacing4.value))")
          paddingInlineStart(spacing4)
          paddingInlineEnd(spacing4)
          boxSizing(.borderBox)
          textAlign(.end)
        }
        selector("&[data-lined='true'] .code-line::before") {
          CSS.Property("content", "attr(\(CodeLines.numberAttribute))")
          position(.absolute)
          CSS.Property("inset-inline-start", "calc(-1 * (var(--gutter) + 2 * \(spacing4.value)))")
          CSS.Property("width", "calc(var(--gutter) + 2 * \(spacing4.value))")
          paddingInlineStart(spacing4)
          paddingInlineEnd(spacing4)
          boxSizing(.borderBox)
          textAlign(.end)
          color(colorSubtle)
          userSelect(.none)
        }
        // Text colored by highlights (`CodeSyntax`): an editor, and every
        // XML, JSON or Markdown block, by its grammar's roles.
        CodeSyntax.highlightCSS("& .code-code")
        // Another language's, by highlight.js's classes, in the same roles:
        // a tag's marks plain, its name a keyword, attribute names and
        // values their own, declarations as preprocessor statements.
        // `descendant(a, b)` nests one selector inside the other, so each of
        // these is its own rule: they are alternatives, not a path.
        descendant(".hljs-tag") { color(syntaxPlainText).important() }
        descendant(".hljs-name") { color(syntaxKeywords).important() }
        descendant(".hljs-attr") { color(syntaxAttributes).important() }
        descendant(".hljs-attribute") { color(syntaxAttributes).important() }
        descendant(".hljs-string") { color(syntaxStrings).important() }
        descendant(".hljs-comment") { color(syntaxComments).important() }
        descendant(".hljs-meta") { color(syntaxPreprocessorStatements).important() }
        descendant(".hljs-symbol") { color(syntaxPlainText).important() }
        descendant(".hljs-punctuation") { color(syntaxPlainText).important() }
      }
      .build()
    }
  }
#endif

#if CLIENT
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import WebAPIs
  import WebTypes

  /// Colors the code blocks someone can see, when they can see them.
  ///
  /// A page may hold a thousand blocks—one per page of a transcription—behind
  /// switches, accordions and a viewer's pager. Coloring them all at
  /// load would spend a second of the main thread on markup nobody has asked
  /// for, so nothing happens until a block has a box on screen: at load, after
  /// any click that may have opened one, and whenever an object viewer turns to
  /// another canvas. A block already colored is left alone.
  public final class CodeHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: CodeHydration?

    /// On every page, whether it holds code yet or not: a fragment fetched
    /// later (a page's prompts, a session's Raw) brings its own, and the
    /// click that reveals it (an accordion opened, Raw or Markdown source
    /// switched on) is listened to only once this has run—an overture's
    /// prompts, loaded after the page, were never colored.
    public static func hydrateIfPresent() {
      hydrate(in: document.body)
    }

    public init() {}

    /// The code blocks under `root`, which may be a fragment swapped in
    /// after the page's own pass. The page-wide click is listened to once, by
    /// whichever pass comes first; each viewer under `root` is listened to by
    /// this one, because a viewer that arrives later is a new element.
    public static func hydrate(in root: DOM.Element) {
      if instance == nil {
        _ = document.addEventListener(.click) { _ in
          Self.highlightVisibleNextFrame()
        }
        instance = CodeHydration()
      }
      if root.classList.contains("artifact-view") { bindViewer(root) }
      for viewer in root.querySelectorAll(".artifact-view") { bindViewer(viewer) }
      highlightVisible()
    }

    private static func bindViewer(_ viewer: DOM.Element) {
      if !viewer.hasAttribute("data-code-viewer-bound") {
        viewer.setAttribute("data-code-viewer-bound", "true")
        _ = viewer.addEventListener("artifact-canvas-change") { _ in
          Self.highlightVisible()
        }
        // A page fetched into the reader after it turned (a windowed
        // reader's, the Revise page's), and XML switched on however it was
        // pressed: colored once it is laid out (user, 2026-10-14), not at
        // the next click.
        _ = viewer.addEventListener("artifact-markup-added") { _ in
          Self.highlightVisibleNextFrame()
        }
      }
      for toggle in viewer.querySelectorAll(".artifact-xml-toggle") where !toggle.hasAttribute("data-code-toggle-bound") {
        toggle.setAttribute("data-code-toggle-bound", "true")
        _ = toggle.addEventListener("toggle-button-update") { _ in
          Self.highlightVisibleNextFrame()
        }
      }
    }

    nonisolated(unsafe) static var frameAsked = false

    /// `highlightVisible` in the next frame, once however many ask for it
    /// before then (a click heard by the page and by the switch it pressed,
    /// a Raw drawn): the frame's coloring done once, in its share of the
    /// frame (`CodeEditorHydration.frameBudget`).
    public static func highlightVisibleNextFrame() {
      guard !frameAsked else { return }
      frameAsked = true
      _ = window.requestAnimationFrame(timed: { time in
        CodeEditorHydration.frameTime = time
        frameAsked = false
        highlightVisible()
      })
    }

    public static func highlightVisible() {
      // Read-only text keeps its paint; what the screen shows is painted
      // now, as are the fences near it (`CodeBlockHydration`).
      CodeEditorHydration.paintVisible()
      CodeBlockHydration.highlightNear()
      for block in document.querySelectorAll(".code-code, [data-code-syntax]") {
        // An editor's text is colored by highlights, which leave it whole.
        if block.hasAttribute("data-code-editing") {
          CodeEditorHydration.colorIfVisible(block)
          continue
        }
        // So is every XML, JSON or Markdown block, a Raw's among them: by
        // its grammar's roles (`CodeSyntax`), which highlight.js lacks.
        if block.hasAttribute("data-code-syntax") {
          CodeEditorHydration.colorTextIfVisible(block)
          continue
        }
        // highlight.js writes data-highlighted="yes" itself, which overwrote the
        // "true" this used to look for—so every block was highlighted again on
        // every click, and highlight.js warned each time that it had been handed
        // markup it had written. Any value at all means done.
        guard stringIsEmpty(block.dataset["highlighted"] ?? "") else { continue }
        guard let rect = block.getBoundingClientRect(), rect.height > 0 else { continue }
        block.setAttribute(data("highlighted"), "yes")
        // A lined block's lines are elements, and highlight.js warns of
        // markup in a block it is handed: it is given the lines' text as
        // the one run it rewrites.
        if block.hasAttribute("data-code-lined") {
          let oldChildren = block.querySelectorAll(":scope > *")
          let text: String = block.textContent
          block.textContent = text
          for child in oldChildren {
            child.forgetIfDetached()
          }
        }
        HighlightJS.highlightElement(elementID: block.id)
      }
    }
  }
#endif

/// A text's lines for lined code (`CodeView.lined`), server and client
/// alike: split by bytes, never by `Character`, which Embedded Swift
/// cannot compare.
public enum CodeLines {
  /// The attribute a lined line's number is kept in, from 1, which its
  /// `::before` shows (`CodeView`'s CSS); every place that draws a line
  /// (`CodeView`, `CodeEditorHydration.reline`) writes it.
  public static let numberAttribute = "data-code-number"

  /// The text's lines, each with the spaces (or tabs) it is indented by.
  public static func lines(of text: String) -> [(text: String, indent: Int)] {
    var out: [(text: String, indent: Int)] = []
    var current: [UInt8] = []
    var indent = 0
    var leading = true
    for byte in text.utf8 {
      if byte == 0x0A {
        out.append((String(decoding: current, as: UTF8.self), indent))
        current = []
        indent = 0
        leading = true
        continue
      }
      if leading && (byte == 0x20 || byte == 0x09) { indent += 1 } else { leading = false }
      current.append(byte)
    }
    out.append((String(decoding: current, as: UTF8.self), indent))
    return out
  }

  /// Returns one boolean per newline-delimited logical line indicating
  /// whether that line contains any non-ASCII byte (`>= 0x80`).
  public static func nonASCIILines(in bytes: [UInt8]) -> [Bool] {
    var result: [Bool] = [false]
    for byte in bytes {
      if byte == 0x0A {
        result.append(false)
      } else if byte >= 0x80 {
        result[result.count - 1] = true
      }
    }
    return result
  }

  /// The gutter's width for so many lines: a character a digit.
  public static func gutter(lines count: Int) -> String {
    var digits = 1
    var rest = count
    while rest >= 10 {
      digits += 1
      rest /= 10
    }
    var bytes: [UInt8] = []
    var value = digits
    while value > 0 {
      bytes.append(UInt8(0x30 + (value % 10)))
      value /= 10
    }
    bytes.reverse()
    bytes.append(0x63)  // 'c'
    bytes.append(0x68)  // 'h'
    return String(decoding: bytes, as: UTF8.self)
  }
}
