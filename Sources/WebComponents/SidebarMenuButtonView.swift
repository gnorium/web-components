/// Responsive naming and expansion state for the navbar sidebar control:
/// desktop (`>= 1025px`) toggles the inline sidebar (`"Toggle sidebar"`),
/// while narrower viewports open the slide-over drawer (`"Open menu"`).
enum SidebarMenuButtonControl {
  static let desktopLabel = "Toggle sidebar"
  static let mobileLabel = "Open menu"

  static func ariaLabel(isDesktop: Bool) -> String {
    isDesktop ? desktopLabel : mobileLabel
  }

  static func ariaExpanded(isDesktop: Bool, sidebarCollapsed: Bool, slideMenuOpen: Bool) -> Bool {
    isDesktop ? !sidebarCollapsed : slideMenuOpen
  }
}

#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import WebTypes

  /// A sidebar menu button that toggles the slide-from-left sidebar panel.
  public struct SidebarMenuButtonView: HTMLContent {
    let `class`: String
    let show: Bool
    let weight: ButtonView.ButtonWeight

    public init(class: String = "", show: Bool = false, weight: ButtonView.ButtonWeight = .plain) {
      self.class = `class`
      self.show = show
      self.weight = weight
    }

    public func build() -> DOM.Node {
      div {
        ButtonView(
          icon: IconView(
            icon: { size in
              MenuIconView(size: size)
            }, size: ButtonView.ButtonSize.large.iconSize),
          weight: weight,
          size: .large,
          ariaLabel: SidebarMenuButtonControl.mobileLabel,
          class: "navbar-sidebar-btn sidebar-menu-btn",
          data: [("sidebar-menu", "true")]
        )
        .ariaExpanded(false)
        .ariaControls("navbar-slide-menu")
      }
      .class(`class`.isEmpty ? "sidebar-menu-button-view" : "sidebar-menu-button-view \(`class`)")
      .data("sidebar-menu", true)
      .data("visible", show)
      .style {
        selector("&") { display(.none) }
        selector("&[data-visible='true']") { display(.flex) }
      }
    }
  }
#endif

#if CLIENT
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import WebAPIs
  import WebTypes

  /// Owns the sidebar control itself, so desktop collapsing remains available
  /// even when a page has no other navbar interaction to hydrate.
  public final class SidebarMenuButtonHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: SidebarMenuButtonHydration?

    private let button: DOM.Element

    public static func hydrateIfPresent() {
      guard document.querySelector(".sidebar-menu-btn") != nil else { return }
      instance = SidebarMenuButtonHydration()
    }

    private init?() {
      guard let button = document.querySelector(".sidebar-menu-btn") else { return nil }
      self.button = button

      syncDesktopControlState()

      _ = window.addEventListener(
        "resize",
        { [self] (_: Event) in
          self.syncDesktopControlState()
        }, capture: false, passive: true)

      _ = button.addEventListener(.click) { [self] (event: Event) in
        event.preventDefault()
        handleToggle()
      }

      if let pending = document.documentElement.getAttribute("data-early-action"),
        stringEquals(pending, "sidebar")
      {
        document.documentElement.removeAttribute("data-early-action")
        handleToggle()
      }
    }

    private func desktopSidebarID(for sidebar: DOM.Element) -> String {
      let existing = sidebar.getAttribute(.id) ?? ""
      if !stringIsEmpty(existing) { return existing }
      sidebar.setAttribute(.id, "page-sidebar")
      return "page-sidebar"
    }

    private func syncDesktopControlState() {
      // `minWidthBreakpointDesktop`, the width SidebarView shows from.
      // matchMedia takes a StaticString, so the token's value is spelled out.
      if window.matchMedia("(min-width: 1025px)") {
        guard let sidebar = document.querySelector(".sidebar-view") else { return }
        let sidebarID = desktopSidebarID(for: sidebar)
        let collapsed = sidebar.classList.contains("sidebar-collapsed")
        button.setAttribute(.ariaLabel, SidebarMenuButtonControl.ariaLabel(isDesktop: true))
        button.setAttribute("aria-controls", sidebarID)
        button.setAttribute(
          .ariaExpanded,
          SidebarMenuButtonControl.ariaExpanded(
            isDesktop: true, sidebarCollapsed: collapsed, slideMenuOpen: false))
        if collapsed {
          sidebar.setAttribute("inert", "")
          button.classList.add("sidebar-btn-collapsed")
        } else {
          sidebar.removeAttribute("inert")
          button.classList.remove("sidebar-btn-collapsed")
        }
      } else {
        button.setAttribute(.ariaLabel, SidebarMenuButtonControl.ariaLabel(isDesktop: false))
        button.setAttribute("aria-controls", "navbar-slide-menu")
        let isOpen: Bool
        if let slideWrapper = document.querySelector(".navbar-slide-wrapper") {
          isOpen = stringEquals(slideWrapper.dataset["state"] ?? "closed", "open")
        } else {
          isOpen = false
        }
        button.setAttribute(
          .ariaExpanded,
          SidebarMenuButtonControl.ariaExpanded(
            isDesktop: false, sidebarCollapsed: false, slideMenuOpen: isOpen))
      }
    }

    private func handleToggle() {
      // `minWidthBreakpointDesktop`, the width SidebarView shows from.
      // matchMedia takes a StaticString, so the token's value is spelled out.
      if window.matchMedia("(min-width: 1025px)") {
        toggleDesktopSidebar()
      } else {
        toggleSlideMenu()
      }
    }

    private func toggleDesktopSidebar() {
      guard let sidebar = document.querySelector(".sidebar-view") else { return }
      let sidebarID = desktopSidebarID(for: sidebar)
      button.setAttribute(.ariaLabel, SidebarMenuButtonControl.ariaLabel(isDesktop: true))
      button.setAttribute("aria-controls", sidebarID)
      let collapsed = sidebar.classList.contains("sidebar-collapsed")
      if collapsed {
        sidebar.classList.remove("sidebar-collapsed")
        sidebar.removeAttribute("inert")
        button.classList.remove("sidebar-btn-collapsed")
        button.setAttribute(.ariaExpanded, true)
        document.setCookie(name: "gnorium-sidebar-collapsed", value: "false", maxAge: 31_536_000)
      } else {
        sidebar.classList.add("sidebar-collapsed")
        sidebar.setAttribute("inert", "")
        button.classList.add("sidebar-btn-collapsed")
        button.setAttribute(.ariaExpanded, false)
        document.setCookie(name: "gnorium-sidebar-collapsed", value: "true", maxAge: 31_536_000)
      }
    }

    private func toggleSlideMenu() {
      guard let slideWrapper = document.querySelector(".navbar-slide-wrapper") else { return }
      let isOpen = stringEquals(slideWrapper.dataset["state"] ?? "closed", "open")
      let slideMenu = document.querySelector("#navbar-slide-menu")
      button.setAttribute(.ariaLabel, SidebarMenuButtonControl.ariaLabel(isDesktop: false))
      button.setAttribute("aria-controls", "navbar-slide-menu")
      if !isOpen {
        document.dispatchEvent(CustomEvent(type: "slide-menu-opened", detail: "{}"))
        slideMenu?.removeAttribute("inert")
      } else {
        slideMenu?.setAttribute("inert", "")
      }
      button.setAttribute(.ariaExpanded, !isOpen)
      slideMenu?.setAttribute(.ariaHidden, isOpen)
      _ = slideWrapper.dataset["state"] = isOpen ? "closed" : "open"
      _ = document.body.dataset["navbarOverlayOpen"] = isOpen ? "false" : "true"
      if !isOpen {
        (slideMenu?.querySelector(".navbar-slide-close-btn") ?? slideMenu)?.focus()
      } else {
        button.focus()
      }
    }
  }
#endif
