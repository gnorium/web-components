#if CLIENT
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  /// Monitors scroll position and highlights the navigation link whose target section
  /// is closest to the viewport top. Discovers links via `.scroll-spy-view` class;
  /// each link must have `href="#section-id"` pointing to an element with a matching `id`.
  public class ScrollSpyHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: ScrollSpyHydration?
    private static nonisolated(unsafe) var scrollListenerID: Int32 = -1
    private static nonisolated(unsafe) var frameID: Int32 = -1
    private var ticking: Bool = false
    private let linkSelector = "a.scroll-spy-view"
    private var cachedLinks: [DOM.Element] = []
    private var lastActiveHref: String? = nil

    public static func hydrateIfPresent() {
      guard document.querySelector("a.scroll-spy-view") != nil else {
        teardown()
        return
      }
      if let existing = instance {
        existing.refresh()
        return
      }
      instance = ScrollSpyHydration()
    }

    public static func teardown() {
      if scrollListenerID >= 0 {
        window.removeEventListener("scroll", scrollListenerID)
        scrollListenerID = -1
      }
      if frameID >= 0 {
        window.cancelAnimationFrame(frameID)
        frameID = -1
      }
      instance?.ticking = false
      instance?.cachedLinks = []
      instance?.lastActiveHref = nil
      instance = nil
    }

    public init?() {
      let links = document.querySelectorAll(linkSelector)
      guard links.count > 0 else { return nil }

      Self.teardown()
      self.cachedLinks = links
      Self.instance = self

      updateActiveLink()

      Self.scrollListenerID = window.addEventListener("scroll", { _ in
        guard let active = ScrollSpyHydration.instance else { return }
        if !active.ticking {
          active.ticking = true
          ScrollSpyHydration.frameID = window.requestAnimationFrame {
            ScrollSpyHydration.frameID = -1
            guard let current = ScrollSpyHydration.instance else { return }
            current.updateActiveLink()
            current.ticking = false
          }
        }
      }, capture: false, passive: true)
    }

    public func refresh() {
      let links = document.querySelectorAll(linkSelector)
      guard links.count > 0 else {
        Self.teardown()
        return
      }
      self.cachedLinks = links
      self.lastActiveHref = nil
      updateActiveLink()
    }

    private func updateActiveLink() {
      var activeHref: String = ""

      for link in cachedLinks {
        guard link.isConnected else { continue }
        let href = link.getAttribute(.href) ?? ""
        if !stringStartsWith(href, "#") { continue }

        let sectionID = stringReplace(href, "#", "")
        if stringIsEmpty(sectionID) { continue }

        guard let section = document.getElementById(sectionID),
          let rect = section.getBoundingClientRect()
        else { continue }

        if rect.top <= 0 {
          activeHref = href
        }
      }

      if let last = lastActiveHref, stringEquals(last, activeHref) { return }
      lastActiveHref = activeHref

      for link in cachedLinks {
        guard link.isConnected else { continue }
        let href = link.getAttribute(.href) ?? ""
        link.setAttribute(data("active"), stringEquals(href, activeHref))
      }
    }
  }
#endif
