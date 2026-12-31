#if SERVER
  import CSSBuilder
  import DesignTokens
  import DOMBuilder
  import Foundation
  import HTMLBuilder
  import WebTypes

  /// A button group for selecting color scheme (Light / Dark).
  /// Renders two option buttons with icons. Hydrated by ColorSchemeButtonGroupHydration.
  public struct ColorSchemeButtonGroupView: HTMLContent {
    let size: ButtonView.ButtonSize
    let `class`: String

    /// `size` is the buttons' (large in the navbar's menu); their icons
    /// follow it.
    public init(size: ButtonView.ButtonSize = .medium, class: String = "") {
      self.size = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      ButtonGroupView(
        buttons: [
          .init(
            value: "light", label: "Light",
            icon: IconView(icon: { s in SunIconView(size: s) }, size: size.iconSize).build(),
            weight: .static,
            size: size,
            class: "", fullWidth: true,
            labelFontWeight: fontWeightNormal, contentJustifyContent: .flexStart,
            ariaPressed: false),
          .init(
            value: "dark", label: "Dark",
            icon: IconView(icon: { s in MoonIconView(size: s) }, size: size.iconSize).build(),
            weight: .static,
            size: size,
            class: "", fullWidth: true,
            labelFontWeight: fontWeightNormal, contentJustifyContent: .flexStart,
            ariaPressed: false),
        ],
        shape: .apart,
        direction: .column,
        class: `class`.isEmpty
          ? "color-scheme-button-group-view" : "color-scheme-button-group-view \(`class`)",
        ariaLabel: "Color scheme"
      )
    }
  }
#endif

#if CLIENT
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  /// Hydrates all ColorSchemeButtonGroupView instances on the page.
  /// Initializes from localStorage / system preference, binds click events,
  /// and applies color scheme changes to the document.
  public class ColorSchemeButtonGroupHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: ColorSchemeButtonGroupHydration?
    private static nonisolated(unsafe) var listening = false
    private var groups: [DOM.Element] { document.querySelectorAll(".color-scheme-button-group-view") }

    public static func hydrateIfPresent() {
      if let instance {
        instance.bindButtons()
      } else {
        instance = ColorSchemeButtonGroupHydration()
      }
    }

    public init?() {
      guard !groups.isEmpty else { return nil }
      bindButtons()
      guard !Self.listening else { return }
      Self.listening = true
      _ = window.onMediaQueryChange(prefersColorScheme(.dark)) { [self] prefersDark in
        if let _ = self.savedColorScheme() { return }
        self.applyScheme(prefersDark ? .dark : .light, persist: false)
      }
    }

    private nonisolated func savedColorScheme() -> CSS.PrefersColorScheme? {
      guard let saved = localStorage.getItem("color-scheme") else { return nil }
      if stringEquals(saved, "dark") { return .dark }
      if stringEquals(saved, "light") { return .light }
      return nil
    }

    private nonisolated func initialize() {
      let scheme: CSS.PrefersColorScheme
      if let saved = savedColorScheme() {
        scheme = saved
      } else {
        let prefersDark = window.matchMedia(prefersColorScheme(.dark))
        scheme = prefersDark ? .dark : .light
      }
      applyScheme(scheme, persist: false)
    }

    private nonisolated func bindButtons() {
      var added = false
      for group in groups {
        let buttons = group.querySelectorAll(".button-group-button")
        for button in buttons {
          guard !button.hasAttribute("data-color-scheme-button-bound") else { continue }
          button.setAttribute("data-color-scheme-button-bound", "true")
          added = true
          _ = button.addEventListener("button-group-click") { [self] (event: Event) in
            let isDark = stringEquals(event.detail, "dark")
            self.applyScheme(isDark ? .dark : .light, persist: true)
          }
        }
      }

      if added { initialize() }
    }

    private nonisolated func applyScheme(_ scheme: CSS.PrefersColorScheme, persist: Bool) {
      let htmlElement = document.querySelector("html")
      switch scheme {
      case .dark:
        htmlElement?.dataset.colorScheme("dark")
        if persist { localStorage.setItem("color-scheme", "dark") }
      case .light:
        htmlElement?.dataset.colorScheme("light")
        if persist { localStorage.setItem("color-scheme", "light") }
      }

      let selectedValue: String
      switch scheme {
      case .dark: selectedValue = "dark"
      case .light: selectedValue = "light"
      }

      for group in groups {
        updateSelection(group, selectedValue: selectedValue)
      }
    }

    private nonisolated func updateSelection(_ group: DOM.Element, selectedValue: String) {
      selectButtonGroupValue(group, selectedValue: selectedValue)
    }
  }
#endif
