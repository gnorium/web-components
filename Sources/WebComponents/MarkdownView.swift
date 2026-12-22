#if SERVER
  import CSSBuilder
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import MarkdownUtilities
  import WebTypes

  /// Markdown, rendered.
  ///
  /// `MarkdownRenderer.render` returns an HTML *string*, and a string in an
  /// `@HTMLBuilder` block is text: the builder escapes it, so a call site passing
  /// the renderer's output straight in would print `<p>` on the page instead of a
  /// paragraph. Wrapping each such call in `raw(_:)` would put an unescaped-HTML
  /// hatch into everyday view code, one copy-paste away from a value that should
  /// have been escaped.
  ///
  /// A view instead: the markup is markup because of its *type*, the trust is
  /// declared once, here, and the call site reads like every other component.
  /// Owns `.markdown-view` and `.markdown-table-scroll` so every rendered
  /// Markdown host (locutions, threads, prompts, sessions) shares one clean
  /// typographic and horizontal-scroll table treatment.
  public struct MarkdownView: HTMLContent {
    let markdown: String

    public init(_ markdown: String) {
      self.markdown = markdown
    }

    public func build() -> DOM.Node {
      // Every fence framed as a code block (user, 2026-10-07); built once
      // so the page carries the frame's sheet even with none.
      _ = CodeBlockView(language: "", codeHTML: "").build()
      return div {
        HTMLText(
          content: MarkdownRenderer.render(markdown) { language, code in
            CodeBlockView(language: language, codeHTML: code).render()
          }, isRaw: true)
      }
      .class("markdown-view")
      .style {
        selector("&") {
          display(.flex)
          flexDirection(.column)
          gap(spacing8)
          width(perc(100))
          maxWidth(perc(100))
          minWidth(0)
          boxSizing(.borderBox)
          fontFamily(typographyFontSans)
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightContent)
          overflowWrap(.breakWord)
          wordBreak(.normal)
        }
        selector("& h1", "& h2", "& h3", "& h4", "& h5", "& h6") {
          fontWeight(fontWeightSemiBold)
          color(colorBase)
          margin(0)
        }
        selector("& h1:not(:first-child)", "& h2:not(:first-child)", "& h3:not(:first-child)") {
          marginTop(spacing8)
        }
        selector("& h1") {
          fontSize(fontSizeXXLarge24)
          lineHeight(lineHeightXXLarge34)
        }
        selector("& h2") {
          fontSize(fontSizeXLarge20)
          lineHeight(lineHeightXLarge30)
        }
        selector("& h3") {
          fontSize(fontSizeLarge18)
          lineHeight(lineHeightLarge28)
        }
        selector("& h4", "& h5", "& h6") {
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightMedium26)
        }
        selector("& p") {
          margin(0)
          maxWidth(perc(100))
          overflowWrap(.breakWord)
        }
        selector("& strong") {
          fontWeight(fontWeightSemiBold)
        }
        selector("& ul", "& ol") {
          margin(0)
          paddingInlineStart(spacing24)
          listStylePosition(.outside)
        }
        selector("& li") {
          margin(spacing4, 0)
          maxWidth(perc(100))
          overflowWrap(.breakWord)
        }
        selector("& li p") {
          margin(0)
        }
        selector("& blockquote") {
          margin(0)
          display(.flex)
          flexDirection(.column)
          gap(spacing8)
          paddingInlineStart(spacing16)
          borderInlineStart(borderWidthBase, .solid, borderColorSubtle)
        }
        selector("& hr") {
          border(.none)
          borderTop(borderWidthBase, .solid, borderColorSubtle)
          margin(spacing8, 0)
          width(perc(100))
        }
        selector("& code") {
          fontFamily(typographyFontMono)
          fontSize(.inherit)
          backgroundColor(backgroundColorNeutralSubtle)
          padding(px(0), spacing4)
          borderRadius(borderRadiusBase)
        }
        selector("& pre code") {
          padding(0)
          backgroundColor(backgroundColorTransparent)
          borderRadius(0)
        }
        descendant(".markdown-table-scroll") {
          width(perc(100))
          maxWidth(perc(100))
          minWidth(0)
          flexShrink(0)
          overflowX(.auto)
          overflowY(.hidden)
          boxSizing(.borderBox)
        }
        selector("& .markdown-table-scroll table") {
          width(.maxContent)
          minWidth(perc(100))
          borderCollapse(.collapse)
          fontSize(fontSizeMedium16)
          lineHeight(lineHeightSmall22)
          color(colorBase)
          textAlign(.start)
          overflowWrap(.normal)
          wordBreak(.normal)
        }
        selector("& .markdown-table-scroll thead") {
          backgroundColor(backgroundColorNeutralSubtle)
        }
        selector("& .markdown-table-scroll th") {
          fontWeight(fontWeightSemiBold)
          color(colorBase)
          textAlign(.start)
          padding(spacing8, spacing12)
          borderBottom(borderWidthBase, .solid, borderColorSubtle)
          verticalAlign(.bottom)
          whiteSpace(.nowrap)
        }
        selector("& .markdown-table-scroll td") {
          padding(spacing8, spacing12)
          borderBottom(borderWidthBase, .solid, borderColorSubtle)
          verticalAlign(.top)
          maxWidth(ch(40))
          overflowWrap(.normal)
          wordBreak(.normal)
        }
        selector("& .markdown-table-scroll th code", "& .markdown-table-scroll td code") {
          whiteSpace(.nowrap)
          overflowWrap(.normal)
          wordBreak(.normal)
        }
        selector("& .markdown-table-scroll tr:last-child td") {
          borderBottom(.none)
        }
      }
      .build()
    }
  }
#endif
