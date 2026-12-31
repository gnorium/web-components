#if SERVER
  import CSSBuilder
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import WebTypes

  /// A button group for selecting contrast level (Standard / Increased).
  /// Renders two option buttons with icons. Hydrated by ContrastButtonGroupHydration.
  public struct ContrastButtonGroupView: HTMLContent {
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
            value: "standard", label: "Standard",
            icon: IconView(icon: { s in ContrastIconView(size: s) }, size: size.iconSize).build(),
            weight: .static,
            size: size,
            class: "", fullWidth: true,
            labelFontWeight: fontWeightNormal, contentJustifyContent: .flexStart,
            ariaPressed: false),
          .init(
            value: "increased", label: "Increased",
            icon: IconView(icon: { s in ContrastIconView(size: s, filled: true) }, size: size.iconSize).build(),
            weight: .static,
            size: size,
            class: "", fullWidth: true,
            labelFontWeight: fontWeightNormal, contentJustifyContent: .flexStart,
            ariaPressed: false),
        ],
        shape: .apart,
        direction: .column,
        class: `class`.isEmpty
          ? "contrast-button-group-view" : "contrast-button-group-view \(`class`)",
        ariaLabel: "Contrast"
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

  /// Hydrates all ContrastButtonGroupView instances on the page.
  /// Initializes from localStorage / system preference, binds click events,
  /// and applies contrast changes to the document.
  public class ContrastButtonGroupHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: ContrastButtonGroupHydration?
    private static nonisolated(unsafe) var listening = false
    private var groups: [DOM.Element] { document.querySelectorAll(".contrast-button-group-view") }

    public static func hydrateIfPresent() {
      if let instance {
        instance.bindButtons()
      } else {
        instance = ContrastButtonGroupHydration()
      }
    }

    public init?() {
      guard !groups.isEmpty else { return nil }
      bindButtons()
      guard !Self.listening else { return }
      Self.listening = true
      _ = window.onMediaQueryChange(prefersContrast(.more)) { [self] prefersMore in
        if let _ = self.savedContrast() { return }
        self.applyContrast(prefersMore ? .more : .less, persist: false)
      }
    }

    private nonisolated func savedContrast() -> CSS.PrefersContrast? {
      guard let saved = localStorage.getItem("contrast") else { return nil }
      if stringEquals(saved, "more") { return .more }
      if stringEquals(saved, "less") { return .less }
      return nil
    }

    private nonisolated func initialize() {
      let contrast: CSS.PrefersContrast
      if let saved = savedContrast() {
        contrast = saved
      } else {
        let prefersMore = window.matchMedia(prefersContrast(.more))
        contrast = prefersMore ? .more : .less
      }
      applyContrast(contrast, persist: false)
    }

    private nonisolated func bindButtons() {
      var added = false
      for group in groups {
        let buttons = group.querySelectorAll(".button-group-button")
        for button in buttons {
          guard !button.hasAttribute("data-contrast-button-bound") else { continue }
          button.setAttribute("data-contrast-button-bound", "true")
          added = true
          _ = button.addEventListener("button-group-click") { [self] (event: Event) in
            let isIncreased = stringEquals(event.detail, "increased")
            self.applyContrast(isIncreased ? .more : .less, persist: true)
          }
        }
      }

      if added { initialize() }
    }

    private nonisolated func applyContrast(_ contrast: CSS.PrefersContrast, persist: Bool) {
      let htmlElement = document.querySelector("html")
      switch contrast {
      case .more:
        htmlElement?.dataset.contrast("more")
        if persist { localStorage.setItem("contrast", "more") }
      case .less:
        htmlElement?.dataset.contrast("less")
        if persist { localStorage.setItem("contrast", "less") }
      default:
        break
      }

      let selectedValue: String
      switch contrast {
      case .more: selectedValue = "increased"
      case .less: selectedValue = "standard"
      default: selectedValue = "standard"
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
