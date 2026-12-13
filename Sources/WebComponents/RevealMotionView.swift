#if CLIENT
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import WebAPIs
  import WebTypes

  /// The height motion an alert opens and closes with (`AlertAPI`), for any
  /// box that comes and goes under what it belongs to (user, 2026-10-09): a
  /// field's validation message, a form's reader. It grows from nothing, top
  /// to bottom, to its measured height, and shrinks back, its overflow
  /// clipped meanwhile, on the alert's duration and easing; with reduced
  /// motion asked for, it is instant.
  public enum RevealMotionView {
    /// The alert's: 400ms, ease-in-out.
    public static let duration = 400
    public static let easing = "ease-in-out"
    private static nonisolated(unsafe) var generation = 0

    static var reduced: Bool { window.matchMedia("(prefers-reduced-motion: reduce)") }

    private static func nextToken(for element: DOM.Element) -> String {
      generation += 1
      let token = intToString(generation)
      element.dataset["revealGen"] = token
      return token
    }

    private static func isCurrent(_ element: DOM.Element, token: String) -> Bool {
      stringEquals(element.dataset["revealGen"] ?? "", token)
    }

    private static func clearInline(_ element: DOM.Element) {
      _ = element.style.removeProperty("height")
      _ = element.style.removeProperty("overflow")
      _ = element.style.removeProperty("transition")
    }

    /// `element`, already in the page and shown, grown from no height to
    /// its own.
    public static func reveal(_ element: DOM.Element) {
      let token = nextToken(for: element)
      clearInline(element)
      if reduced { return }
      let finished = element.offsetHeight
      element.style.setProperty("height", "0px")
      element.style.setProperty("overflow", "clip")
      element.style.setProperty("transition", "height \(duration)ms \(easing)")
      _ = element.offsetHeight
      // A committed closed frame first, as the alert waits for one.
      _ = window.requestAnimationFrame {
        guard isCurrent(element, token: token) else { return }
        _ = window.requestAnimationFrame {
          guard isCurrent(element, token: token) else { return }
          element.style.setProperty("height", "\(finished)px")
          _ = setTimeout(duration + 50) {
            guard isCurrent(element, token: token) else { return }
            clearInline(element)
          }
        }
      }
    }

    /// `element` shrunk to no height, then `then` (which takes it away).
    public static func conceal(_ element: DOM.Element, then: @escaping @Sendable () -> Void) {
      let token = nextToken(for: element)
      if reduced {
        clearInline(element)
        then()
        return
      }
      element.style.setProperty("height", "\(element.offsetHeight)px")
      element.style.setProperty("overflow", "clip")
      _ = element.offsetHeight
      element.style.setProperty("transition", "height \(duration)ms \(easing)")
      _ = window.requestAnimationFrame {
        guard isCurrent(element, token: token) else { return }
        element.style.setProperty("height", "0px")
        _ = setTimeout(duration) {
          guard isCurrent(element, token: token) else { return }
          clearInline(element)
          then()
        }
      }
    }
  }
#endif
