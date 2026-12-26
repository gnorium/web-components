import EmbeddedSwiftUtilities

/// The editable states in HTML include an empty attribute and
/// `plaintext-only`. Invalid or missing states inherit from the parent;
/// `false` explicitly ends that inheritance.
enum KeyboardShortcuts {
  static let storageKey = "gnorium:search-shortcut"
  static let shortcutChangeEvent = "search-shortcut-change"

  /// User preference for global search keyboard shortcuts (WCAG 2.1 SC 2.1.4).
  /// Avoids `String` raw values so Embedded Swift WASM never synthesizes
  /// `String.==` (`_swift_stdlib_getNormData`).
  enum SearchShortcutMode: Sendable, Equatable {
    case slash
    case modK
    case off

    static func == (lhs: SearchShortcutMode, rhs: SearchShortcutMode) -> Bool {
      switch (lhs, rhs) {
      case (.slash, .slash), (.modK, .modK), (.off, .off):
        return true
      default:
        return false
      }
    }

    var storageValue: String {
      switch self {
      case .slash: return "slash"
      case .modK: return "mod-k"
      case .off: return "off"
      }
    }

    var next: SearchShortcutMode {
      switch self {
      case .slash: return .modK
      case .modK: return .off
      case .off: return .slash
      }
    }

    var buttonText: String {
      switch self {
      case .slash: return "Shortcut: / or ⌘K"
      case .modK: return "Shortcut: ⌘K only"
      case .off: return "Shortcut: Off"
      }
    }

    var ariaLabel: String {
      switch self {
      case .slash:
        return "Search shortcut: Slash or Command/Control+K. Switch to Command/Control+K only."
      case .modK:
        return "Search shortcut: Command/Control+K only. Disable global search shortcuts."
      case .off:
        return "Search shortcut: Off. Enable Slash and Command/Control+K."
      }
    }
  }

  static func parseSearchShortcutMode(_ raw: String?) -> SearchShortcutMode {
    guard let raw else { return .slash }
    let trimmed = stringLowercased(stringTrim(raw))
    if stringEquals(trimmed, "mod-k") { return .modK }
    if stringEquals(trimmed, "off") { return .off }
    return .slash
  }

  static func shouldOpenSearch(
    key: String,
    metaKey: Bool,
    ctrlKey: Bool,
    altKey: Bool,
    mode: SearchShortcutMode,
    isEditable: Bool
  ) -> Bool {
    guard !isEditable else { return false }
    let isSlash = !metaKey && !ctrlKey && !altKey && stringEquals(key, "/")
    let isModK = (metaKey || ctrlKey) && !altKey && (stringEquals(key, "k") || stringEquals(key, "K"))
    switch mode {
    case .slash:
      return isSlash || isModK
    case .modK:
      return isModK
    case .off:
      return false
    }
  }

  static func isEditable(tag: String, contentEditableAncestors: [String]) -> Bool {
    if stringEquals(tag, "INPUT") || stringEquals(tag, "TEXTAREA") || stringEquals(tag, "SELECT") {
      return true
    }
    for attribute in contentEditableAncestors {
      let value = stringLowercased(attribute)
      if stringIsEmpty(value) || stringEquals(value, "true") || stringEquals(value, "plaintext-only") {
        return true
      }
      if stringEquals(value, "false") { return false }
    }
    return false
  }

  /// These keys edit code or move its caret. Keep the browser's default
  /// action, but do not let ancestor search/viewer shortcuts consume them.
  static func editorOwns(_ key: String) -> Bool {
    stringEquals(key, "/") || stringEquals(key, "ArrowLeft") || stringEquals(key, "ArrowRight")
      || stringEquals(key, "ArrowUp") || stringEquals(key, "ArrowDown")
      || stringEquals(key, "Home") || stringEquals(key, "End")
      || stringEquals(key, "PageUp") || stringEquals(key, "PageDown")
  }
}

#if CLIENT
  import DOMBuilder
  import WebAPIs
  import WebTypes

  extension KeyboardShortcuts {
    static func isEditable(_ target: DOM.Element?) -> Bool {
      guard let target else { return false }
      var attributes: [String] = []
      var element: DOM.Element? = target
      while let current = element {
        if case .some(let value) = current.getAttribute("contenteditable") {
          attributes.append(value)
        }
        element = current.parentElement
      }
      return isEditable(tag: target.tagName, contentEditableAncestors: attributes)
    }
  }
#endif
