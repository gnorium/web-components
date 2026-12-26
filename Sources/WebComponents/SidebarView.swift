#if SERVER
  import CSSBuilder
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import WebTypes

  /// Generic sidebar shell used by all layout sidebars.
  ///
  /// Owns all sidebar CSS: mobile-hide, desktop sticky viewport scrollport,
  /// collapse-animation transition, and the `.sidebar-collapsed` override rule
  /// (emitted globally so NavbarHydration's class-toggle works uniformly on any
  /// sidebar).
  public struct SidebarView: HTMLContent {
    let id: String
    let `class`: String
    let sidebarWidth: CSS.Length
    let collapsed: Bool
    let sidebarBody: DOM.Node

    public init(
      id: String = "page-sidebar",
      class: String,
      width: CSS.Length = px(256),
      collapsed: Bool = false,
      @HTMLBuilder content: () -> [DOM.Node]
    ) {
      self.id = id
      self.class = `class`
      self.sidebarWidth = width
      self.collapsed = collapsed
      let nodes = content()
      self.sidebarBody = nodes.count == 1 ? nodes[0] : DOM.DocumentFragment(nodes)
    }

    public func build() -> DOM.Node {
      let baseClass = `class`.isEmpty ? "sidebar-view" : "sidebar-view \(`class`)"
      var element = aside {
        div {
          sidebarBody
        }
        .class("sidebar-content")
      }
      .data("sidebar", "true")
      .class(baseClass)
      .style {
        // This sidebar's width, per instance: the shared rules below read it.
        customProperty("--sidebar-width", sidebarWidth.value)

        selector("&") {
          display(.none)

          // Desktop: stick to the viewport (ChatGPT-style). One scrollport on
          // `.sidebar-content` covers Mission Control → Sessions; nested lists
          // (e.g. sessions) expand fully inside it.
          media(minWidth(minWidthBreakpointDesktop)) {
            display(.block)
            position(.sticky)
            top(0)
            alignSelf(.flexStart)
            width(calc(`var`("--sidebar-width") + spacing4))
            minWidth(calc(`var`("--sidebar-width") + spacing4))
            marginInlineStart(calc(spacing0 - spacing4))
            // Dynamic viewport units follow the usable browser viewport when
            // macOS accessibility text and browser chrome change its height.
            // The content remains the one scrollport for an enlarged sidebar.
            height(dvh(100))
            maxHeight(dvh(100))
            flexShrink(0)
            zIndex(zIndexSticky)
            backgroundColor(backgroundColorBase)
            borderInlineEnd(borderWidthBase, .solid, borderColorSubtle)
            overflow(.hidden)
            transition((.width, transitionDurationMedium, .ease), (.minWidth, transitionDurationMedium, .ease))
          }
        }

        descendant(".sidebar-content") {
          media(minWidth(minWidthBreakpointDesktop)) {
            position(.absolute)
            top(0)
            right(0)
            bottom(0)
            left(0)
            width(perc(100))
            minWidth(0)
            display(.flex)
            flexDirection(.column)
            overflowX(.hidden)
            overflowY(.auto)
            // Keep room for the scrollbar whether or not the sidebar currently
            // overflows, so toggling a roster filter or typing in search never
            // shifts the width of the search field, dividers, or rows.
            scrollbarGutter(.stable)
            paddingBlockStart(spacing16)
            paddingBlockEnd(spacing16)
            paddingInlineStart(spacing4)
            paddingInlineEnd(spacing16)
            boxSizing(.borderBox)
          }
        }

        selector("&.sidebar-collapsed") {
          media(minWidth(minWidthBreakpointDesktop)) {
            width(0).important()
            minWidth(0).important()
            marginInlineStart(0).important()
            overflow(.hidden).important()
            borderInlineEnd(.none).important()
            padding(0).important()
          }

          nextSibling(".layout-content-area") {
            paddingInlineStart(spacing0).important()
          }
        }

        descendant(".sidebar-title") {
          whiteSpace(.nowrap)
        }
        selector("& .sidebar-title .icon-label-mark", "& .sidebar-section-header .icon-label-mark") {
          CSS.Property("flex", "0 0 1rem")
          width(rem(1))
          height(rem(1))
        }

        descendant("li:first-child .sidebar-title") {
          media(minWidth(minWidthBreakpointDesktop)) {
            paddingBlockStart(0).important()
          }
        }

        descendant("ul") {
          gap(spacing16)
        }

        descendant("li[aria-hidden=\"true\"]") {
          marginBlockStart(spacing4)
          marginBlockEnd(spacing4)
          // Bleed into sidebar-content inline-end padding so the rule
          // meets the sidebar’s vertical border.
          marginInlineEnd(calc(spacing0 - spacing16))
          maxWidth(.none)
        }

        // Comma group (not multi-arg `descendant`, which nests selectors).
        descendant(
          ".mission-control-sidebar-separator, .sidebar-section-divider, .admin-sidebar-divider"
        ) {
          marginInlineEnd(calc(spacing0 - spacing16))
          maxWidth(.none)
        }

        media(prefersReducedMotion(.reduce)) {
          selector("&", "&.sidebar-collapsed") {
            transition(.none).important()
            CSS.Property("transition-duration", "0.01ms").important()
            CSS.Property("transition-delay", "0s").important()
          }
        }
      }
      .class(collapsed ? "\(baseClass) sidebar-collapsed" : baseClass)
      if !id.isEmpty {
        element = element.id(id)
      }
      if collapsed {
        element = element.setAttribute("inert", "")
      }
      return element
    }
  }
#endif
