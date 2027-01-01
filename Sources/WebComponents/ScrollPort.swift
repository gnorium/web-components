/// One scroller moved to show what is in it, and no box around it (user,
/// 2026-11-05): `scrollIntoView` and a focus that scrolls move every box
/// around their element that can be scrolled, and a box that only clips
/// (`overflow: hidden`) is one, so a page's column was left scrolled
/// sideways, cut off at its start with nothing to scroll it back. Focus
/// with `preventScroll`, then reveal it in its own scroller here.
public enum ScrollPort {
  /// Computes a constrained `max-height` (in CSS px) for a managed surface's
  /// internal scrollable region when the surface exceeds `viewportHeight - 2 * margin`.
  /// Returns `nil` when the surface already fits within the available viewport
  /// height so CSS-defined heights remain untouched.
  public static func constrainedScrollableMaxHeight(
    surfaceHeight: Double,
    scrollableHeight: Double,
    viewportHeight: Double,
    margin: Double = 8.0,
    minimumHeight: Double = 80.0
  ) -> Double? {
    let available = viewportHeight - 2.0 * margin
    guard available > 0, surfaceHeight > available + 1.0 else { return nil }
    let chromeHeight = Swift.max(0.0, surfaceHeight - scrollableHeight)
    let target = Swift.max(minimumHeight, available - chromeHeight)
    guard target < scrollableHeight - 1.0 else { return nil }
    return target
  }

  /// Computes the minimal vertical scroll delta (`+` down, `-` up) needed to
  /// bring a managed surface (or its active focus target when the surface is
  /// taller than the visible window) inside `[viewTop, viewBottom]`.
  public static func minimalRevealDelta(
    surfaceTop: Double,
    surfaceBottom: Double,
    focusTop: Double?,
    focusBottom: Double?,
    viewTop: Double,
    viewBottom: Double
  ) -> Double {
    let viewHeight = viewBottom - viewTop
    guard viewHeight > 0 else { return 0 }
    let surfaceHeight = surfaceBottom - surfaceTop
    if surfaceHeight <= viewHeight {
      if surfaceBottom > viewBottom {
        return surfaceBottom - viewBottom
      }
      if surfaceTop < viewTop {
        return surfaceTop - viewTop
      }
      return 0
    }
    if let fTop = focusTop, let fBottom = focusBottom, fBottom > fTop {
      let focusHeight = fBottom - fTop
      if focusHeight > viewHeight {
        return fTop - viewTop
      }
      if fBottom > viewBottom {
        return fBottom - viewBottom
      }
      if fTop < viewTop {
        return fTop - viewTop
      }
      return 0
    }
    if surfaceTop < viewTop || surfaceTop > viewBottom {
      return surfaceTop - viewTop
    }
    return 0
  }

  /// Computes the horizontal scroll delta needed to reveal `[left, left + elementWidth]`
  /// inside `[0, viewportWidth]`, aligning to the start edge (right edge when
  /// `startOnRight` is true for RTL or `vertical-rl`, left edge otherwise) when
  /// the element is wider than the viewport.
  public static func horizontalRevealDelta(
    left: Double,
    elementWidth: Double,
    viewportWidth: Double,
    startOnRight: Bool
  ) -> Double {
    guard viewportWidth > 0 else { return 0 }
    if elementWidth > viewportWidth {
      return startOnRight ? (left + elementWidth - viewportWidth) : left
    }
    if left < 0 {
      return left
    }
    if left + elementWidth > viewportWidth {
      return left + elementWidth - viewportWidth
    }
    return 0
  }
}

#if CLIENT
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import WebAPIs
  import WebTypes

  extension ScrollPort {
    private static let constrainedAttribute = "data-scrollport-max-height"

    /// `port` scrolled the least it takes to show `element` whole, or its
    /// start where it is larger than `port`; nothing where `element` is not
    /// in it or is in view already.
    public static func reveal(_ element: DOM.Element, in port: DOM.Element) {
      guard port.contains(element), let portBox = port.getBoundingClientRect(),
        let box = element.getBoundingClientRect()
      else { return }
      let top = box.top - portBox.top - port.clientTop
      let left = box.left - portBox.left - port.clientLeft
      let height = port.clientHeight
      let width = port.clientWidth
      if top < 0 || top + box.height > height {
        port.scrollTop += top < 0 || box.height > height ? top : top + box.height - height
      }
      let portStyle = window.getComputedStyle(port)
      let mode = stringLowercased(stringTrim(portStyle.getPropertyValue("writing-mode")))
      let startOnRight =
        stringEquals(mode, "vertical-rl") || stringEquals(mode, "sideways-rl")
        || (!(stringEquals(mode, "vertical-lr") || stringEquals(mode, "sideways-lr"))
          && stringEquals(portStyle.getPropertyValue("direction"), "rtl"))
      let deltaX = horizontalRevealDelta(
        left: left, elementWidth: box.width, viewportWidth: width, startOnRight: startOnRight)
      if deltaX != 0 {
        port.scrollLeft += deltaX
      }
    }

    /// Clears any inline `max-height` previously applied by
    /// `revealManagedSurface` so the surface re-measures from its stylesheet
    /// defaults on subsequent opens or viewport resizes.
    public static func resetManagedSurface(scrollable: DOM.Element?) {
      guard let scrollable else { return }
      if let _ = scrollable.getAttribute(constrainedAttribute) {
        scrollable.style.setProperty("max-height", "")
        scrollable.removeAttribute(constrainedAttribute)
      }
    }

    /// Reveals a managed picker or dropdown surface onscreen while keeping its
    /// below-field placement:
    /// 1. Constrains `scrollable` max-height within the visual viewport minus
    ///    margins when the surface would otherwise overflow vertically.
    /// 2. Reveals `focusTarget` inside `scrollable` via `ScrollPort.reveal`.
    /// 3. Applies the minimal vertical scroll to any enclosing vertical
    ///    scrollport (excluding `overflow: hidden`/`clip` boxes) and the
    ///    window so `surface` and `focusTarget` remain visible onscreen.
    public static func revealManagedSurface(
      surface: DOM.Element,
      scrollable: DOM.Element?,
      focusTarget: DOM.Element?,
      margin: Double = 8.0
    ) {
      let viewportHeight = window.innerHeight
      guard viewportHeight > 0 else { return }

      if let scrollable {
        resetManagedSurface(scrollable: scrollable)
        if let surfaceBox = surface.getBoundingClientRect(),
          let scrollableBox = scrollable.getBoundingClientRect(),
          let maxHeight = constrainedScrollableMaxHeight(
            surfaceHeight: surfaceBox.height,
            scrollableHeight: scrollableBox.height,
            viewportHeight: viewportHeight,
            margin: margin
          )
        {
          scrollable.style.setProperty(
            "max-height",
            stringJoin([intToString(Int(maxHeight)), "px"], separator: "")
          )
          scrollable.setAttribute(constrainedAttribute, "true")
        }
      }

      if let scrollable, let focusTarget {
        reveal(focusTarget, in: scrollable)
      }

      // Top-layer and viewport-anchored popovers already flip and clamp inside
      // the viewport; walking ancestor scrollers would jump the page needlessly.
      if surface.hasAttribute("popover")
        || stringEquals(surface.getAttribute("data-popover-anchored") ?? "", "true")
      {
        return
      }

      // Walk vertical scrollport ancestors (`overflow-y: auto | scroll`) without
      // touching `overflow: hidden` / `clip` containers.
      var ancestor = surface.parentElement
      while let candidate = ancestor {
        let tag = stringUppercased(candidate.tagName)
        if stringEquals(tag, "BODY") || stringEquals(tag, "HTML") { break }
        let overflowY = window.getComputedStyle(candidate).getPropertyValue("overflow-y")
        let isVerticalScroller =
          (stringEquals(overflowY, "auto") || stringEquals(overflowY, "scroll"))
          && candidate.scrollHeight > candidate.clientHeight + 1.0
        if isVerticalScroller,
          let portBox = candidate.getBoundingClientRect(),
          let surfaceBox = surface.getBoundingClientRect()
        {
          let focusBox = focusTarget?.getBoundingClientRect()
          let viewTop = portBox.top + candidate.clientTop + margin
          let viewBottom = portBox.top + candidate.clientTop + candidate.clientHeight - margin
          let delta = minimalRevealDelta(
            surfaceTop: surfaceBox.top,
            surfaceBottom: surfaceBox.bottom,
            focusTop: focusBox?.top,
            focusBottom: focusBox?.bottom,
            viewTop: viewTop,
            viewBottom: viewBottom
          )
          if delta > 0.5 || delta < -0.5 {
            candidate.scrollTop += delta
          }
        }
        ancestor = candidate.parentElement
      }

      // Minimal window scroll so `surface` (or `focusTarget` when taller than
      // the viewport) sits within `[margin, viewportHeight - margin]`.
      if let surfaceBox = surface.getBoundingClientRect() {
        let focusBox = focusTarget?.getBoundingClientRect()
        let delta = minimalRevealDelta(
          surfaceTop: surfaceBox.top,
          surfaceBottom: surfaceBox.bottom,
          focusTop: focusBox?.top,
          focusBottom: focusBox?.bottom,
          viewTop: margin,
          viewBottom: viewportHeight - margin
        )
        if delta > 0.5 || delta < -0.5 {
          let targetY = Swift.max(0.0, window.scrollY + delta)
          window.scrollTo(window.scrollX, targetY, behavior: .auto)
        }
      }
    }
  }
#endif
