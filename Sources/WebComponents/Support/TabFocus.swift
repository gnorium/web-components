import EmbeddedSwiftUtilities

/// A programmatically focusable control need not be a stop in the Tab order.
enum TabFocus {
  static func isTabStop(tabIndex: String?, visibility: String) -> Bool {
    if let tabIndex, let index = parseInt(stringTrim(tabIndex)), index < 0 { return false }
    return stringEquals(visibility, "visible")
  }
}

#if CLIENT
  import DOMBuilder
  import WebAPIs
  import WebTypes

  extension TabFocus {
    static func stops(in root: DOM.Element) -> [DOM.Element] {
      root.querySelectorAll(
        ":is(button, a[href], area[href], summary, input, select, textarea, [contenteditable]:not([contenteditable='false']), [tabindex]):not(:disabled):not([disabled]):not(input[type='hidden'])"
      ).filter { element in
        guard element.closest("[hidden], [inert]") == nil,
          let rect = element.getBoundingClientRect(), rect.width > 0 || rect.height > 0
        else { return false }
        return isTabStop(
          tabIndex: element.getAttribute("tabindex"),
          visibility: window.getComputedStyle(element).getPropertyValue("visibility"))
      }
    }
  }
#endif
