import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

public enum HeaderDirection: Sendable {
  case column
  case row
}

public enum Separation: Sendable {
  case none
  case minimal
  case divider
  case outline
  /// Accordions set one after another as one group: one frame round them
  /// all, a divider where two meet, the base radius on the group's outer
  /// corners only—the first's top ones, the last's bottom ones, all four
  /// for one alone. The accordions must be siblings in their container, with
  /// no gap between them. A grouped accordion has no colored states of its
  /// own; its header's keyboard focus is ringed on its border line, rounded at
  /// all four corners wherever it sits, and raised over its neighbors.
  case grouped

  public var value: String {
    switch self {
    case .none: return "none"
    case .minimal: return "minimal"
    case .divider: return "divider"
    case .outline: return "outline"
    case .grouped: return "grouped"
    }
  }
}

public enum HeadingLevel: Sendable {
  case h1
  case h2
  case h3
  case h4
  case h5
  case h6

  public var value: String {
    switch self {
    case .h1: return "h1"
    case .h2: return "h2"
    case .h3: return "h3"
    case .h4: return "h4"
    case .h5: return "h5"
    case .h6: return "h6"
    }
  }
}

public struct AccordionView: HTMLContent {
  let id: String
  let isOpen: Bool
  let actionIcon: String?
  let actionAlwaysVisible: Bool
  let actionButtonLabel: String
  let separation: Separation
  /// Standard boxes have 16 around a 26-point line, like alerts and
  /// notices. Compact and minimal headers use the shorter line.
  let size: Size

  public enum Size: String, Sendable {
    case medium
    case small
  }
  let headingLevel: HeadingLevel
  let headerDirection: HeaderDirection
  let titleFontSize: CSS.Length
  let titleFontWeight: CSS.FontWeight
  let titleContent: [DOM.Node]
  let descriptionContent: [DOM.Node]
  let contentSlot: [DOM.Node]
  /// Whether it is disabled (user, 2026-11-03): it neither opens nor closes,
  /// its header and chevron in the disabled color, its frame the disabled
  /// border and ground; a page may set and clear `data-disabled` live. An
  /// accordion in a part drawn disabled (`DisabledRegion`) is not: it still
  /// opens and closes, so what it holds is read.
  let disabled: Bool
  let `class`: String

  public init(
    id: String,
    isOpen: Bool = false,
    actionIcon: String? = nil,
    actionAlwaysVisible: Bool = false,
    actionButtonLabel: String = "",
    separation: Separation = .divider,
    size: Size = .medium,
    headingLevel: HeadingLevel = .h3,
    headerDirection: HeaderDirection = .column,
    titleFontSize: CSS.Length = fontSizeMedium16,
    titleFontWeight: CSS.FontWeight = fontWeightSemiBold,
    disabled: Bool = false,
    class: String = "",
    @HTMLBuilder title: () -> [DOM.Node],
    @HTMLBuilder description: () -> [DOM.Node] = { [] },
    @HTMLBuilder content: () -> [DOM.Node]
  ) {
    self.id = id
    self.actionIcon = actionIcon
    self.actionAlwaysVisible = actionAlwaysVisible
    self.actionButtonLabel = actionButtonLabel
    self.separation = separation
    self.size = size
    self.headingLevel = headingLevel
    self.headerDirection = headerDirection
    self.titleFontSize = titleFontSize
    self.titleFontWeight = titleFontWeight
    self.disabled = disabled
    self.`class` = `class`
    self.titleContent = title()
    self.descriptionContent = description()
    let content = content()
    self.contentSlot = content
    // An accordion holding a field an edit changed opens on it: a diff is
    // read, not hunted for.
    #if SERVER
      self.isOpen = isOpen || Self.holdsFieldDiff(content)
    #else
      self.isOpen = isOpen
    #endif
  }

  #if SERVER
    /// Whether any of `nodes` draws a saved field diff (`FieldDiffView`'s
    /// `.diff-wrap-added`, `-removed` or `-changed`).
    static func holdsFieldDiff(_ nodes: [DOM.Node]) -> Bool {
      for node in nodes {
        if let element = node as? DOM.Element {
          for (name, value) in element.attributes where name == "class" {
            if value.contains("diff-wrap-added") || value.contains("diff-wrap-removed")
              || value.contains("diff-wrap-changed")
            {
              return true
            }
          }
          if holdsFieldDiff(element.children) { return true }
        } else if let fragment = node as? DOM.DocumentFragment, holdsFieldDiff(fragment.children) {
          return true
        }
      }
      return false
    }
  #endif

  public func build() -> DOM.Node {
    let hasDescription = !descriptionContent.isEmpty
    // Render heading with appropriate level
    let titleElement: DOM.Node
    switch headingLevel {
    case .h1:
      titleElement = h1 { titleContent }
        .class("accordion-title")

    case .h2:
      titleElement = h2 { titleContent }
        .class("accordion-title")

    case .h3:
      titleElement = h3 { titleContent }
        .class("accordion-title")

    case .h4:
      titleElement = h4 { titleContent }
        .class("accordion-title")

    case .h5:
      titleElement = h5 { titleContent }
        .class("accordion-title")

    case .h6:
      titleElement = h6 { titleContent }
        .class("accordion-title")
    }

    let detailsElement: HTML.HTMLDetailsElement = details {
      summary {
        div {
          titleElement

          if hasDescription {
            div { descriptionContent }
              .class("accordion-description")
          }
        }
        .class("accordion-header-wrapper")
        .data("header-direction", headerDirection == .row ? "row" : "column")
        .data("title-font-size", titleFontSize.value)
        .data("title-font-weight", titleFontWeight.value)
        .style {
          customProperty("--accordion-title-font-size", titleFontSize.value)
          customProperty("--accordion-title-font-weight", titleFontWeight.value)
        }
        .styleSheet {
          selector("&") {
            display(.flex)
            flex(1)
            minWidth(0)
          }
          selector("&[data-header-direction='row']") {
            flexDirection(.row)
            alignItems(.center)
            gap(spacing8)
          }
          selector("&[data-header-direction='column']") {
            flexDirection(.column)
            gap(spacing4)
          }
          descendant(".accordion-title") {
            fontFamily(typographyFontSans)
            fontSize(`var`("--accordion-title-font-size") as CSS.Length)
            fontWeight(`var`("--accordion-title-font-weight") as CSS.FontWeight)
            lineHeight(lineHeightSmall22)
            color(colorBase)
            margin(0)
            wordWrap(.breakWord)
            // The header is a button, whose text browsers refuse to select;
            // a title such as `read_file current_tei.xml L1–80` is worth copying.
            userSelect(.text)
          }
          descendant(".accordion-description") {
            fontSize(fontSizeMedium16)
            lineHeight(lineHeightSmall22)
            color(colorSubtle)
            fontWeight(fontWeightNormal)
            // The header refuses selection so a click toggles cleanly; the
            // description is prose worth copying, like the title above it.
            userSelect(.text)
          }
        }

        // Its controls as one group on the title's FIRST line, as a
        // record node's number and info icon stand: one line high, however
        // many lines the title wraps to.
        span {
          if let icon = actionIcon {
            button {
              span { icon }
                .ariaHidden(true)
            }
            .type(.button)
            .class("accordion-action-button")
            .ariaLabel(actionButtonLabel)
            .data("always-visible", actionAlwaysVisible)
            .data("visible", actionAlwaysVisible || isOpen)
            .styleSheet {
              selector("&") {
                alignItems(.center)
                justifyContent(.center)
                flexShrink(0)
                width(minSizeInteractivePointer)
                height(minSizeInteractivePointer)
                padding(0)
                backgroundColor(.transparent)
                border(.none)
                borderRadius(borderRadiusBase)
                color(colorSubtle)
                cursor(cursorBase)
                transition(transitionPropertyBase, transitionDurationBase, transitionTimingFunctionSystem)
              }
              selector("&[data-always-visible='true']") { display(.inlineFlex) }
              selector("&[data-always-visible='false'][data-visible='true']") { display(.inlineFlex) }
              selector("&[data-always-visible='false'][data-visible='false']") { display(.none) }
              pseudoClass(.hover) {
                backgroundColor(backgroundColorInteractiveSubtleHover).important()
                color(colorBase).important()
              }
              pseudoClass(.active) { backgroundColor(backgroundColorInteractiveSubtleActive).important() }
              pseudoClass(.focus) {
                outline(px(2), .solid, borderColorBlueFocus).important()
                outlineOffset(px(-2)).important()
              }
            }
          }

          // Animated chevron—right (collapsed) to down (open)
          span {
            AnimatedRightDownChevronView(
              id: "accordion-\(id)",
              expanded: isOpen,
              // Center the 22px mark on the title's first line.
              size: lineHeightSmall22
            )
          }
          .class("accordion-expand-icon")
          .styleSheet {
            selector("&") {
              display(.inlineFlex)
              alignItems(.center)
              justifyContent(.center)
              color(colorSubtle)
            }
          }
        }
        .class("accordion-controls")
        .styleSheet {
          selector("&") {
            display(.flex)
            alignItems(.center)
            gap(spacing8)
            height(lineHeightSmall22)
            flexShrink(0)
          }
        }
      }
      .class("accordion-summary")
      .data("separation", separation.value)
      .data("size", size.rawValue)
      .styleSheet {
        selector("&") {
          display(.flex)
          alignItems(.flexStart)
          gap(spacing8)
          cursor(cursorBaseHover)
          listStyle(.none)
          userSelect(.none)
          position(.relative)
          zIndex(1)
          outline(.none).important()
          boxShadow(.none).important()
        }
        // Its controls stand on the title's first line, however many lines
        // it wraps to; 4px above and below it (user, 2026-11-02: the
        // centering's 5px moved it a pixel). One line stays centered in the
        // pointer's target: title and controls are one flex line (wrap),
        // which `align-content` centers whole.
        selector("&[data-separation='minimal']") {
          minHeight(minSizeInteractivePointer)
          padding(spacing4, spacing0)
          flexWrap(.wrap)
          alignContent(.center)
        }
        selector("&:not([data-separation='minimal'])") { padding(spacing16) }
        // Only the immediate header. A nested minimal summary keeps its own line.
        selector("&[data-size='medium']:not([data-separation='minimal']) > .accordion-header-wrapper > .accordion-title") {
          lineHeight(lineHeightMedium26)
        }
        selector("&[data-size='medium']:not([data-separation='minimal']) > .accordion-controls") {
          height(lineHeightMedium26)
        }
        selector("&[data-size='small']:not([data-separation='minimal'])") { padding(spacing12) }
        // Nested one border-width inside the card's radius, so the hover
        // wash follows the corner exactly now that no inset separates them.
        selector("&[data-separation='outline']") {
          borderRadius(borderRadiusBase - borderWidthBase)
        }
        pseudoElement(.marker) { display(.none).important() }
        pseudoElement(.webkitDetailsMarker) { display(.none).important() }
        selector("&:not([data-separation='grouped']):focus-visible") {
          outline(borderWidthThick, .solid, borderColorBlueFocus).important()
          outlineOffset(px(-2)).important()
          boxShadow(.none).important()
        }
        selector("&[data-separation='grouped']:focus-visible") {
          outline(.none).important()
          boxShadow(.none).important()
        }
        selector("&:focus:not(:focus-visible)") {
          outline(.none).important()
          boxShadow(.none).important()
        }
      }

      // The clip receives explicit pixel heights from AccordionInstance.
      // Direct height interpolation is stable in Safari for nested content.
      div {
        div { contentSlot }
          .class("accordion-content")
          .data("separation", separation.value)
      .data("size", size.rawValue)
          .styleSheet {
            selector("&") {
              fontFamily(typographyFontSans)
              fontSize(fontSizeMedium16)
              lineHeight(lineHeightSmall22)
              color(colorBase)
              // Its blocks a step apart (user, 2026-10-10): a section's
              // datums keep their own 8 inside their one container.
              display(.flex)
              flexDirection(.column)
              gap(spacing16)
              minWidth(0)
              minHeight(0)
              // Clipped for the height animation, never a scroller: hidden,
              // a focus or a scrollIntoView inside it scrolled it sideways
              // and left it cut off at its start (user, 2026-11-05).
              overflow(.clip)
              opacity(1)
              // Fade leads the height so glyphs are gone before the last pixels clip.
              transition(
                "opacity \(transitionDurationBase.value) \(transitionTimingFunctionSystem.value)"
              )
            }
            selector("&[data-separation='minimal']") { padding(spacing12, spacing0) }
            // No top padding: the header's bottom padding already separates
            // title from body, and doubling it read as a gap.
            selector("&:not([data-separation='minimal'])") { padding(spacing0, spacing16, spacing16) }
            selector("&[data-size='small']:not([data-separation='minimal'])") {
              padding(spacing0, spacing12, spacing12)
            }
            // A body with nothing in it opens to nothing: no padding under
            // the header.
            selector("&:empty") { padding(spacing0).important() }
          }
      }
      .class("accordion-content-clip")
      .styleSheet {
        selector("&") {
          display(.block)
          minWidth(0)
          height(px(0))
          // Clipped, never a scroller (as its content, above).
          overflow(.clip)
          transition(
            "height \(transitionDurationMedium.value) \(transitionTimingFunctionSystem.value)"
          )
        }
        selector("& > *") {
          minWidth(0)
          minHeight(0)
        }
        selector(".accordion-details[data-motion='enter-from'] > &") {
          transition(.none)
          height(px(0))
        }
        selector(".accordion-details[data-motion='closing'] > &") {
          height(px(0))
        }
        selector(".accordion-details[data-open-finished='true'][data-motion='idle'] > &") {
          height(.auto)
        }
        // Clipping is for the height animation only. Once open and still, a
        // dropdown menu opened near the bottom of the content must be free to
        // hang past it—clipped, it was a list cut off at the accordion's
        // edge with a scrollbar where the rest should be.
        // Match this panel's own details element. An open ancestor must not
        // release the clipping of a nested accordion that is still animating.
        selector(".accordion-details[data-open-finished='true'][data-motion='idle'] > &") {
          overflow(.visible)
        }
        selector(".accordion-details[data-open-finished='true'][data-motion='idle'] > & > .accordion-content") {
          overflow(.visible)
        }
      }
    }
    .open(isOpen)
    .data("expanded", isOpen ? "true" : "false")
    .data("open-finished", isOpen ? "true" : "false")
    .data("motion", "idle")
    .class("accordion-details")
    .id(id)
    .styleSheet {
      selector("&[data-motion='closing'] > .accordion-content-clip > .accordion-content", "&[data-motion='enter-from'] > .accordion-content-clip > .accordion-content") {
        opacity(0)
        pointerEvents(.none)
      }
    }
    var root = div {
      // Its edge, all four sides, as a thread's spine is (user, 2026-11-16):
      // a band along its border that folds it, or opens it, wherever in its
      // body the reader is. Pointer-only, as a rail: the keyboard folds it
      // by its header. Drawn before its body, so an accordion inside it,
      // flush with its border (a tree node's Metadata), keeps its own edge
      // on top.
      if separation == .outline && !disabled {
        for side in ["top", "end", "bottom", "start"] {
          div {}.class("accordion-edge").data("edge", side).ariaHidden(true)
        }
      }
      detailsElement
      if separation == .divider {
        hr()
          .class("accordion-divider")
          .ariaHidden(true)
          .styleSheet {
            selector("&") {
              height(borderWidthBase)
              backgroundColor(borderColorSubtle)
              margin(spacing0)
              border(.none)
            }
          }
      }
    }
    .class(stringIsEmpty(`class`) ? "accordion-view" : "accordion-view \(`class`)")
    .data("separation", separation.value)
      .data("size", size.rawValue)
    if disabled { root = root.data("disabled", true) }
    return root.styleSheet {
      selector("&") {
        display(.block)
        position(.relative)
      }
      // No inset of its own: the header and the body carry the padding, so
      // the header's hover wash and focus ring run edge to edge inside the
      // border, as in any accordion—the header's own radius keeps that
      // wash off the rounded corners.
      selector("&[data-separation='outline']") {
        border(borderWidthBase, .solid, borderColorSubtle)
        borderRadius(borderRadiusBase)
        padding(0)
      }
      // Its border subtle at rest (user, 2026-11-16: a fold edge, not a
      // button, like the thread spine and the sets' inner borders),
      // base under the pointer, as the thread spine's (user, 2026-11-16).
      // Its edge band: 8 wide, strictly inside the border on every side so
      // clicking outside the card never folds it by mistake. Under the pointer
      // the whole border, round its corners, takes the base color, the pointer
      // a hand.
      selector("& > .accordion-edge") {
        position(.absolute)
        zIndex(1)
        cursor(.pointer)
      }
      selector("& > .accordion-edge[data-edge='top']", "& > .accordion-edge[data-edge='bottom']") {
        insetInlineStart(0)
        insetInlineEnd(0)
        height(spacing8)
      }
      selector("& > .accordion-edge[data-edge='start']", "& > .accordion-edge[data-edge='end']") {
        insetBlockStart(0)
        insetBlockEnd(0)
        width(spacing8)
      }
      selector("& > .accordion-edge[data-edge='top']") { insetBlockStart(0) }
      selector("& > .accordion-edge[data-edge='bottom']") { insetBlockEnd(0) }
      selector("& > .accordion-edge[data-edge='start']") { insetInlineStart(0) }
      selector("& > .accordion-edge[data-edge='end']") { insetInlineEnd(0) }
      selector("&[data-separation='outline']:has(> .accordion-edge:hover)") {
        borderColor(borderColorBase)
      }
      // Grouped: one frame round the siblings, square where they meet, the
      // line between two drawn once, by the one below.
      selector("&[data-separation='grouped']") {
        border(borderWidthBase, .solid, borderColorSubtle)
        borderRadius(0)
        padding(0)
      }
      selector("&[data-separation='grouped']:not(:first-child)") {
        borderBlockStart(.none)
      }
      selector("&[data-separation='grouped']:first-child") {
        borderStartStartRadius(borderRadiusBase)
        borderStartEndRadius(borderRadiusBase)
      }
      selector("&[data-separation='grouped']:last-child") {
        borderEndStartRadius(borderRadiusBase)
        borderEndEndRadius(borderRadiusBase)
      }
      // The header's hover wash follows the corners it sits in.
      selector("&[data-separation='grouped']:first-child > .accordion-details > .accordion-summary") {
        borderStartStartRadius(borderRadiusBase - borderWidthBase)
        borderStartEndRadius(borderRadiusBase - borderWidthBase)
      }
      selector("&[data-separation='grouped']:last-child > .accordion-details:not([open]) > .accordion-summary") {
        borderEndStartRadius(borderRadiusBase - borderWidthBase)
        borderEndEndRadius(borderRadiusBase - borderWidthBase)
      }
      // Keyboard focus, on the border line: the focus ring every field
      // wears, rounded at all four corners whatever the item's place in the
      // group, and drawn over its neighbors—focus already raises it.
      selector("&[data-separation='grouped']:has(> .accordion-details > .accordion-summary:focus-visible)::after") {
        content("\"\"")
        position(.absolute)
        inset(-borderWidthBase)
        border(borderWidthBase, .solid, borderColorBlueFocus)
        borderRadius(borderRadiusBase)
        outline(borderWidthBase, .solid, borderColorBlueFocus)
        outlineOffset(px(0))
        pointerEvents(.none)
      }
      // A header that folds nothing (`data-header-folds`, set where
      // something else folds it—a tree node's own chevron and its rail): no
      // chevron, and no pointer that promises a fold.
      selector("&[data-header-folds='false'] > .accordion-details > .accordion-summary") {
        cursor(cursorBase)
      }
      selector("&[data-header-folds='false'] > .accordion-details > .accordion-summary > .accordion-controls") {
        display(.none)
      }
      // Disabled: no fold under the pointer, its title, description and
      // chevron in the disabled color, its frame the disabled border on the
      // disabled ground, over whatever ground its page gave it.
      selector("&[data-disabled='true'] > .accordion-details > .accordion-summary") {
        cursor(cursorNotAllowed)
      }
      selector(
        "&[data-disabled='true'] > .accordion-details > .accordion-summary .accordion-title",
        "&[data-disabled='true'] > .accordion-details > .accordion-summary .accordion-description",
        "&[data-disabled='true'] > .accordion-details > .accordion-summary .accordion-expand-icon"
      ) {
        color(colorDisabled).important()
      }
      selector("&[data-disabled='true']:not([data-separation='minimal']):not([data-separation='divider'])") {
        borderColor(borderColorDisabled).important()
        backgroundColor(backgroundColorDisabledSubtle).important()
      }
      pseudoClass(.hover) { zIndex(zIndexToolbar).important() }
      // One holding the focus or an open menu over one only hovered (user,
      // 2026-11-18: a sibling under the pointer covered an open dropdown).
      selector("&:focus-within", "&:has(.dropdown-menu[data-open='true'])") {
        zIndex("calc(var(--z-index-toolbar) + 1)").important()
      }
    }
  }
}

#if CLIENT
  import WebAPIs

  private class AccordionInstance: @unchecked Sendable {
    private var accordion: DOM.Element
    private var details: DOM.Element?
    private var summary: DOM.Element?
    private var clip: DOM.Element?
    private var actionButton: DOM.Element?
    private var chevronEl: DOM.Element?
    private var isOpen: Bool
    private var motionGeneration: Int = 0
    private var everConnected: Bool = false

    fileprivate func shouldPrune() -> Bool {
      if accordion.isConnected {
        everConnected = true
        return false
      }
      return everConnected
    }
    /// What it holds watched while it opens: content that arrives mid-way
    /// (a reader fetched as it opens) grows the motion's end, never left
    /// clipped until it ends and then jumping into place.
    private var growWatch: (inner: DOM.Element, handle: Int32)?

    init(accordion: DOM.Element) {
      self.accordion = accordion
      self.everConnected = accordion.isConnected
      // Hydration can run again after a fragment or split view arrives. Mark
      // the live accordion so a second controller cannot bind another click
      // handler and race its chevron, content height, and details state.
      accordion.setAttribute(data("accordion-hydrated"), "true")

      details = accordion.querySelector(":scope > .accordion-details")
      summary = details?.querySelector(":scope > .accordion-summary")
      clip = details?.querySelector(":scope > .accordion-content-clip")
      actionButton = summary?.querySelector(":scope > .accordion-controls > .accordion-action-button")
      chevronEl = summary?.querySelector(":scope > .accordion-controls > .accordion-expand-icon > .animated-right-down-chevron-view")
      if let d = details {
        isOpen = d.hasAttribute(.open)
      } else {
        isOpen = false
      }

      // A native click can arrive before deferred hydration. Adopt its state
      // before binding so the open panel and its controls remain visible.
      let expanded = isOpen ? "true" : "false"
      details?.setAttribute(data("expanded"), expanded)
      details?.setAttribute(data("open-finished"), expanded)
      details?.setAttribute(data("motion"), "idle")
      chevronEl?.setAttribute(data("expanded"), expanded)
      if let actionButton {
        let visible = isOpen || stringEquals(actionButton.dataset["always-visible"] ?? "false", "true")
        actionButton.setAttribute(data("visible"), visible ? "true" : "false")
      }

      bindEvents()
    }

    private func bindEvents() {
      guard let summary = summary, details != nil else { return }

      _ = summary.addEventListener(.click) { [self] event in
        guard let details = self.details else { return }
        // Disabled (`disabled`, `data-disabled`): it stays as it is.
        if stringEquals(self.accordion.dataset["disabled"] ?? "false", "true") {
          event.preventDefault()
          return
        }
        // A link in the header goes where it points and leaves the accordion
        // as it is: a reference mark beside a heading is read, not opened.
        // Not prevented either, so the link's own navigation runs.
        if let target = event.target, let link = target.closest("a"), let _ = link.closest(".accordion-summary") {
          return
        }
        // A tooltip in the header (a node's id at its end) opens its bubble
        // and leaves the accordion as it is: it is read, not opened.
        if let target = event.target, let tip = target.closest(".tooltip-trigger"), let _ = tip.closest(".accordion-summary") {
          event.preventDefault()
          return
        }
        // So does a gloss trigger (a term of a node's value that names a
        // record, `data-gloss-preview`): it opens its gloss, never the row,
        // and never navigates.
        if let target = event.target, let term = target.closest("[data-gloss-preview]"),
          let _ = term.closest(".accordion-summary")
        {
          event.preventDefault()
          return
        }
        // A button in the header (a tool call's JSON switch at its end) is
        // its own control and leaves the accordion as it is. Not prevented:
        // the button's own activation runs, and a native <details> never
        // toggles on a click its button takes.
        if let target = event.target, let button = target.closest("button"), let _ = button.closest(".accordion-summary") {
          return
        }
        // So is a checkbox and its label (a call's tick on a Metadata
        // accordion, user, 2026-10-16), and a field typed into in the
        // header (a new node's value): interactive content, which a
        // native <details> never toggles on either (HTML, the summary
        // element's activation behavior).
        if let target = event.target, let control = target.closest("input, label, textarea"),
          let _ = control.closest(".accordion-summary") {
          return
        }
        // A header that folds nothing (`data-header-folds`: a tree node's,
        // which its own chevron and its rail fold) leaves the accordion as it
        // is under a person's click or key; what folds it clicks it from
        // the page.
        if event.isTrusted, stringEquals(self.accordion.dataset["header-folds"] ?? "true", "false") {
          event.preventDefault()
          return
        }
        // Keep <details> open for the whole motion; native toggle would
        // display:none the panel before the height transition can run.
        event.preventDefault()

        let motion = details.dataset["motion"] ?? "idle"
        // A section can be asked to reverse while it is still traveling—notably
        // when Verbose is pressed twice. Treat the current rendered
        // height as the new starting point instead of dropping the second
        // request. This keeps every nested accordion on the same final state.
        if stringEquals(motion, "enter-to") {
          self.beginClose(details)
          return
        }
        if stringEquals(motion, "closing") {
          self.beginOpen(details)
          return
        }
        if !stringEquals(motion, "idle") { return }

        if self.isOpen {
          self.beginClose(details)
        } else {
          self.beginOpen(details)
        }
      }

      // Its edge folds it as its header does, the header brought back into
      // sight where folding left it above the window.
      for edge in accordion.querySelectorAll(":scope > .accordion-edge") {
        _ = edge.addEventListener(.click) { [self] _ in
          guard let summary = self.summary else { return }
          summary.click()
          if let top = summary.getBoundingClientRect()?.y, top < 0 {
            summary.scrollIntoView(CSSOM.ScrollIntoViewOptions(behavior: .auto, block: .start))
          }
        }
      }

      if let actionButton = actionButton {
        _ = actionButton.addEventListener(.click) { [self] event in
          event.stopPropagation()
          let clickEvent = CustomEvent(type: "accordion-action-click", detail: "")
          self.accordion.dispatchEvent(clickEvent)
        }
      }
    }

    private func pixelHeight(_ height: Double) -> String {
      stringJoin([intToString(Int(height.rounded())), "px"], separator: "")
    }

    private func lockClipHeight(_ value: String, animate: Bool) {
      guard let clip = clip else { return }
      if !animate {
        clip.style.setProperty("transition", "none")
      } else {
        _ = clip.style.removeProperty("transition")
      }
      clip.style.setProperty("height", value)
      _ = clip.offsetHeight
      if !animate {
        _ = clip.style.removeProperty("transition")
      }
    }

    private func clearClipHeight() {
      _ = clip?.style.removeProperty("height")
      _ = clip?.style.removeProperty("transition")
    }

    private func beginClose(_ details: DOM.Element) {
      stopGrowWatch()
      motionGeneration += 1
      let generation = motionGeneration
      self.isOpen = false
      chevronEl?.setAttribute(data("expanded"), "false")
      if let actionButton, !stringEquals(actionButton.dataset["always-visible"] ?? "false", "true") {
        actionButton.setAttribute(data("visible"), "false")
      }

      // Pin current pixel height *before* dropping expanded, or CSS 0px snaps.
      let startHeight = clip?.getBoundingClientRect()?.height ?? 0
      lockClipHeight(pixelHeight(startHeight), animate: false)
      details.setAttribute(data("open-finished"), "false")
      details.setAttribute(data("expanded"), "false")
      details.setAttribute(data("motion"), "closing")
      lockClipHeight("0px", animate: true)

      let closeEvent = CustomEvent(type: "accordion-toggle", detail: "false")
      self.accordion.dispatchEvent(closeEvent)

      // Do not complete from a bubbling transitionend: nested controls and
      // the fading content emit those events before this clip reaches zero.
      window.setTimeout(400) { [self] in
        self.completeClose(details, generation: generation)
      }
    }

    private func completeClose(_ details: DOM.Element, generation: Int) {
      guard motionGeneration == generation else { return }
      let motion = details.dataset["motion"] ?? ""
      guard stringEquals(motion, "closing") else { return }
      clearClipHeight()
      details.removeAttribute(.open)
      details.setAttribute(data("motion"), "idle")
    }

    private func beginOpen(_ details: DOM.Element) {
      motionGeneration += 1
      let generation = motionGeneration
      self.isOpen = true
      details.setAttribute(.open, "open")
      details.setAttribute(data("expanded"), "true")
      details.setAttribute(data("open-finished"), "false")
      chevronEl?.setAttribute(data("expanded"), "true")
      if let actionButton = self.actionButton {
        actionButton.setAttribute(data("visible"), "true")
      }

      let inner = clip?.querySelector(".accordion-content")
      let endHeight = inner?.scrollHeight ?? clip?.scrollHeight ?? 0
      details.setAttribute(data("motion"), "enter-from")
      lockClipHeight("0px", animate: false)
      details.setAttribute(data("motion"), "enter-to")
      lockClipHeight(pixelHeight(endHeight), animate: true)
      if let inner {
        stopGrowWatch()
        let handle = inner.observeResize { [self] _, _ in
          guard self.isOpen, stringEquals(details.dataset["motion"] ?? "", "enter-to"),
            let watched = self.growWatch?.inner
          else { return }
          self.clip?.style.setProperty("height", self.pixelHeight(watched.scrollHeight))
        }
        growWatch = (inner, handle)
      }

      let openEvent = CustomEvent(type: "accordion-toggle", detail: "true")
      self.accordion.dispatchEvent(openEvent)

      // See beginClose: child opacity transitions must not finish this height
      // motion early and release the clipping while it is still growing.
      window.setTimeout(400) { [self] in
        self.completeOpen(details, generation: generation)
      }
    }

    private func stopGrowWatch() {
      if let watch = growWatch { watch.inner.unobserveResize(watch.handle) }
      growWatch = nil
    }

    private func completeOpen(_ details: DOM.Element, generation: Int) {
      guard motionGeneration == generation else { return }
      stopGrowWatch()
      guard self.isOpen else { return }
      let motion = details.dataset["motion"] ?? ""
      guard stringEquals(motion, "enter-to") else { return }
      clearClipHeight()
      details.setAttribute(data("open-finished"), "true")
      details.setAttribute(data("motion"), "idle")
    }
  }

  /// A fragment's target kept at the window's top while the page over it
  /// is still taking its height: looked at four times a second for six
  /// seconds, put back where it drifted, and let go at once when the
  /// reader moves the page themself (a wheel, a touch, a key, a press).
  private final class FragmentHold: @unchecked Sendable {
    private let target: DOM.Element
    private var left = 24
    private var stopped = false
    private var timer: Int32 = 0
    private var wheelListener: Int32 = -1
    private var touchListener: Int32 = -1
    private var keyListener: Int32 = -1
    private var mouseListener: Int32 = -1

    init(_ target: DOM.Element) { self.target = target }

    func start() {
      wheelListener = window.addEventListener("wheel", { [self] _ in self.stop() }, capture: true, passive: true)
      touchListener = window.addEventListener("touchstart", { [self] _ in self.stop() }, capture: true, passive: true)
      keyListener = window.addEventListener("keydown", { [self] _ in self.stop() }, capture: true, passive: true)
      mouseListener = window.addEventListener("mousedown", { [self] _ in self.stop() }, capture: true, passive: true)
      // After a smooth landing has run its course.
      timer = window.setTimeout(700) { [self] in
        self.timer = 0
        self.look()
      }
    }

    func stop() {
      guard !stopped else { return }
      stopped = true
      if timer != 0 { window.clearTimeout(timer); timer = 0 }
      if wheelListener >= 0 { window.removeEventListener("wheel", wheelListener, capture: true); wheelListener = -1 }
      if touchListener >= 0 { window.removeEventListener("touchstart", touchListener, capture: true); touchListener = -1 }
      if keyListener >= 0 { window.removeEventListener("keydown", keyListener, capture: true); keyListener = -1 }
      if mouseListener >= 0 { window.removeEventListener("mousedown", mouseListener, capture: true); mouseListener = -1 }
    }

    private func look() {
      guard !stopped, left > 0, target.isConnected else {
        stop()
        return
      }
      left -= 1
      if let top = target.getBoundingClientRect()?.top, top > 24 || top < -4 {
        target.scrollIntoView(CSSOM.ScrollIntoViewOptions(behavior: .instant, block: .start))
      }
      timer = window.setTimeout(250) { [self] in
        self.timer = 0
        self.look()
      }
    }
  }

  public class AccordionHydration: @unchecked Sendable {
    /// The active instance, set automatically on init. Accessible from any module that imports WebComponents.
    public static nonisolated(unsafe) var current: AccordionHydration?

    private var instances: [AccordionInstance] = []

    public init(followFragment: Bool = true) {
      AccordionHydration.current = self
      if followFragment {
        hydrateAllAccordions()
        Self.followFragment()
      }
    }

    /// Whether the fragment is already followed on every change.
    private static nonisolated(unsafe) var followsFragment = false
    private static nonisolated(unsafe) var activeHold: FragmentHold?
    private static nonisolated(unsafe) var revealGeneration = 0

    /// The URL's fragment, on load and on every change of it, as a native
    /// `<details>` answers `:target` (user, 2026-10-09): a target inside a
    /// closed accordion, at any depth, opens every accordion on the way to
    /// it, then scrolls into view—at once under reduced motion, smoothly
    /// otherwise. A target in the open is left to the browser.
    public static func followFragment() {
      if !followsFragment {
        followsFragment = true
        _ = window.addEventListener("hashchange", { _ in revealFragment() }, capture: false, passive: nil)
      }
      revealFragment()
    }

    private static func revealFragment() {
      revealGeneration += 1
      let generation = revealGeneration
      activeHold?.stop()
      activeHold = nil

      let hash = location.hash
      guard stringStartsWith(hash, "#") else { return }
      let rawID = stringRemovePrefix(hash, "#")
      guard !stringIsEmpty(rawID) else { return }
      let decodedID = decodeURIComponent(rawID)
      guard !stringIsEmpty(decodedID),
        let target = document.getElementById(decodedID)
          ?? (!stringEquals(decodedID, rawID) ? document.getElementById(rawID) : nil)
      else { return }
      let details = target.classList.contains("accordion-details") ? target : target.closest(".accordion-details")
      guard let details else { return }
      var closed = false
      var cursor: DOM.Element? = details
      while let current = cursor, !closed {
        closed = Self.isClosed(current)
        cursor = current.closest(".accordion-view")?.closest(".accordion-details")
      }
      // Its scroll is the page's own from here (user, 2026-11-11): on a
      // reload the browser put the page back where it had been after the
      // target was landed on, and what stands over the target still
      // comes (readers fetched as their accordions open, images taking
      // their height), pushing it out of the window: landed on, the
      // target is held at the window's top until the page stands still
      // (`FragmentHold`). One the browser opened itself is held too.
      window.setScrollRestoration(manual: true)
      let reduced = window.matchMedia("(prefers-reduced-motion: reduce)")
      let smooth = closed && !reduced
      reveal(target) {
        guard generation == Self.revealGeneration, target.isConnected else { return }
        activeHold?.stop()
        target.scrollIntoView(CSSOM.ScrollIntoViewOptions(behavior: smooth ? .smooth : .instant, block: .start))
        let hold = FragmentHold(target)
        activeHold = hold
        hold.start()
      }
    }

    public static func hydrateIfPresent() {
      if let existing = current {
        existing.hydrateAllAccordions()
      } else if document.querySelector(".accordion-view") != nil {
        current = AccordionHydration()
      }
    }

    /// Inserting a card must leave the page's current scroll position alone.
    public static func hydrate(_ element: DOM.Element) {
      let hydration = current ?? AccordionHydration(followFragment: false)
      hydration.hydrate(element)
    }

    public static func hydrate(in root: DOM.Element) {
      let hydration = current ?? AccordionHydration(followFragment: false)
      hydration.instances.removeAll { $0.shouldPrune() }
      if root.classList.contains("accordion-view") { hydration.bind(root) }
      for accordion in root.querySelectorAll(".accordion-view") {
        hydration.bind(accordion)
      }
    }

    private func hydrateAllAccordions() {
      instances.removeAll { $0.shouldPrune() }
      for accordion in document.querySelectorAll(".accordion-view") {
        bind(accordion)
      }
    }

    /// Hydrates a dynamically created accordion element (e.g. from AccordionFactory).
    public func hydrate(_ element: DOM.Element) {
      instances.removeAll { $0.shouldPrune() }
      bind(element)
    }

    private func bind(_ element: DOM.Element) {
      guard !stringEquals(element.getAttribute(data("accordion-hydrated")) ?? "", "true") else { return }
      instances.append(AccordionInstance(accordion: element))
    }

    /// Opens every closed accordion around `element`, and `element` itself
    /// when it is an accordion's `<details>`, outermost first, then calls
    /// `then` once each has finished opening: the way to a link's target
    /// that lands inside closed accordions, as a reference mark in a closed
    /// row's Metadata does.
    ///
    /// `then` waits on `data-open-finished`, which each accordion stamps when
    /// its height transition ends, rather than on a guessed duration:
    /// scrolling into a box that is still growing lands on where it was, and
    /// the rest of the motion pushes the target off the viewport.
    public static func reveal(_ element: DOM.Element, then: @escaping @Sendable () -> Void) {
      var closed: [DOM.Element] = []
      var cursor: DOM.Element? =
        element.classList.contains("accordion-details") ? element : element.closest(".accordion-details")
      while let details = cursor {
        // Closed, or an accordion that says it is collapsed: the browser
        // opens a <details> around a fragment's target itself, which the
        // accordion never hears.
        if Self.isClosed(details) { closed.append(details) }
        // Up past this accordion's own root to the one around it.
        cursor = details.closest(".accordion-view")?.closest(".accordion-details")
      }
      // Outermost first, each once the one around it has settled: clicked
      // together, an outer one left mid-opening never finished (its
      // state "open" but not expanded).
      openInTurn(Array(closed.reversed()), then: then)
    }

    /// Closed: no `open`, or an accordion whose own state is collapsed.
    static func isClosed(_ details: DOM.Element) -> Bool {
      !details.hasAttribute(.open) || stringEquals(details.dataset["expanded"] ?? "", "false")
    }

    private static func openInTurn(_ chain: [DOM.Element], then: @escaping @Sendable () -> Void) {
      guard let first = chain.first else {
        then()
        return
      }
      // Opened by the browser behind the accordion's back: closed again
      // first, so the accordion opens it as it opens any.
      guard let summary = first.querySelector(".accordion-summary") else {
        openInTurn(Array(chain.dropFirst()), then: then)
        return
      }
      if first.hasAttribute(.open) { first.removeAttribute(.open) }
      summary.dispatchEvent(.click)
      settle([first], tries: 0) { openInTurn(Array(chain.dropFirst()), then: then) }
    }

    private static func settle(_ opening: [DOM.Element], tries: Int, then: @escaping @Sendable () -> Void) {
      let settled = opening.allSatisfy { stringEquals($0.dataset["open-finished"] ?? "", "true") }
      if !settled && tries < 16 {
        _ = window.setTimeout(50) { settle(opening, tries: tries + 1, then: then) }
        return
      }
      then()
    }
  }

  /// CLIENT factory for creating AccordionView DOM elements dynamically.
  /// Produces the same structure as the server-rendered AccordionView.
  public enum AccordionFactory {
    /// Creates an AccordionView DOM element matching the server-rendered structure.
    ///
    /// - Parameters:
    ///   - id: Unique ID for the accordion (used on the `<details>` element)
    ///   - open: Whether the accordion starts expanded
    ///   - separation: Visual separation style (.none, .minimal, .divider, .outline, .grouped)
    ///   - title: DOM.Text content for the accordion title
    ///   - titleFontSize: Title type scale. Defaults to the body size the
    ///     server-rendered accordions use, so a client-built card is not quietly
    ///     larger and heavier than the same card from SSR.
    ///   - titleFontWeight: Title weight. Same reasoning as `titleFontSize`.
    ///   - headingLevel: Heading level (e.g. .h3, .h5). Default .h3
    ///   - content: Closure that returns the content element to place inside `.accordion-content`
    /// - Returns: The root `.accordion-view` div element (call AccordionHydration.hydrate to bind animations)
    public static func createElement(
      id: String,
      isOpen: Bool = false,
      separation: Separation = .outline,
      title: String,
      titleFontSize: CSS.Length = fontSizeMedium16,
      titleFontWeight: CSS.FontWeight = fontWeightNormal,
      headingLevel: HeadingLevel = .h3,
      headerDirection: HeaderDirection = .column,
      @HTMLBuilder description: () -> [DOM.Node] = { [] },
      content: () -> DOM.Element
    ) -> DOM.Element {
      createElement(
        id: id,
        isOpen: isOpen,
        separation: separation,
        headingLevel: headingLevel,
        headerDirection: headerDirection,
        titleFontSize: titleFontSize,
        titleFontWeight: titleFontWeight,
        title: { title },
        description: description,
        content: { content() }
      )
    }

    /// The same card, with the title given as content rather than as text, and
    /// with the root class the server's initializer takes.
    ///
    /// A header that carries more than a word—an outcome mark beside a tool
    /// name, a path, a line range—cannot be expressed as `title: String`, and
    /// building it as `description` puts it in a second box with its own type
    /// and color. This mirrors `AccordionView.init`, so a client-built card is
    /// the server-rendered card, node for node. Build the title and content with
    /// the DSL: `render()` serializes `DOM.Element.children`, which only the
    /// builder fills, so a node taken from the live document—a factory's
    /// `firstElementChild`, say—serializes as an empty tag.
    public static func createElement(
      id: String,
      isOpen: Bool = false,
      separation: Separation = .outline,
      headingLevel: HeadingLevel = .h3,
      headerDirection: HeaderDirection = .column,
      titleFontSize: CSS.Length = fontSizeMedium16,
      titleFontWeight: CSS.FontWeight = fontWeightNormal,
      class: String = "",
      @HTMLBuilder title: () -> [DOM.Node],
      @HTMLBuilder description: () -> [DOM.Node] = { [] },
      @HTMLBuilder content: () -> [DOM.Node]
    ) -> DOM.Element {
      let view = AccordionView(
        id: id,
        isOpen: isOpen,
        separation: separation,
        headingLevel: headingLevel,
        headerDirection: headerDirection,
        titleFontSize: titleFontSize,
        titleFontWeight: titleFontWeight,
        class: `class`,
        title: title,
        description: description,
        content: content
      )
      return renderDetachedElement(view.render())
    }
  }
#endif
