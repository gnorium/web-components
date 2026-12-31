/// A part of a page drawn disabled at once (user, 2026-11-03): a tree node
/// an open object holds, or one another node's change freezes—its Value
/// box, its accordions and the fields and buttons in them. Its page marks
/// the part (`attribute`, "true", or `set` on the client, which also takes
/// input from it), and it is drawn as a page that reads draws its fields,
/// never greyed out nor faded: every field its disabled field's own look,
/// the disabled ground and border, its value in the base color, an empty
/// one's placeholder its placeholder's; every button and pager a disabled
/// one's. A tree's marker stays as it is, its fold control still. Its labels
/// and info, its accordions' headers and chevrons and its section titles keep
/// their own colors (while `"(optional)"` flags hide), and its accordions still open and
/// close, so what they hold is read. Unmarked, each is drawn as it was.
///
/// It is the part's state, not its controls': nothing in it is `disabled`,
/// so a form still posts what it holds as it stands. A component's rule for
/// it is its own disabled rule's selector within a marked part,
/// `:where([data-disabled-region='true']) &…`, as weightless as the mark,
/// or weighed (`[data-disabled-region='true'] &…`) where its enabled rules
/// weigh more (a button's color by its weight and color).
public enum DisabledRegion {
  /// The attribute that marks a part.
  public static let attribute = "data-disabled-region"
}

#if CLIENT
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import WebAPIs
  import WebTypes

  extension DisabledRegion {
    /// Marks `part` drawn disabled, or not, and takes input from all in it
    /// but its accordions' headers, which still open and close (user,
    /// 2026-11-03): each of its parts that holds no accordion is inert
    /// whole, so what loads into it later (a reader's pages) is too; in an
    /// accordion's header only its own controls (a tick) are. Unmarked, it
    /// gives back only what it took, never what its page made inert.
    public static func set(_ part: DOM.Element, disabled: Bool) {
      // As it stands already: a page checks its parts on every input.
      if stringEquals(part.getAttribute("data-disabled-region") ?? "false", "true") == disabled { return }
      part.setAttribute("data-disabled-region", disabled ? "true" : "false")
      if disabled {
        shut(childrenOf: part)
        return
      }
      for taken in part.querySelectorAll("[data-region-inert]") {
        // A lock covers its children. A nested region can itself have been
        // made inert by this part, while its children remain locked.
        if taken.parentElement?.closest("[data-disabled-region='true']") != nil { continue }
        taken.removeAttribute("inert")
        taken.removeAttribute("data-region-inert")
      }
    }

    private static func shut(_ element: DOM.Element) {
      if element.hasAttribute("inert") { return }
      element.setAttribute("inert", "")
      element.setAttribute("data-region-inert", "")
    }

    /// Every child of `container`, but its accordions' headers and any
    /// inspection controls explicitly marked `data-disabled-region-allow="true"`
    /// (such as read-only DAG triggers, step chips, and modal close buttons).
    private static func shut(childrenOf container: DOM.Element) {
      for child in container.querySelectorAll(":scope > *") {
        if stringEquals(child.getAttribute("data-disabled-region-allow") ?? "", "true") {
          continue
        } else if child.classList.contains("accordion-view") {
          shut(accordion: child)
        } else if child.querySelector(".accordion-view, [data-disabled-region-allow='true']") != nil {
          shut(childrenOf: child)
        } else {
          shut(child)
        }
      }
    }

    /// An accordion's own controls in its header, and all it holds but the
    /// headers of the accordions in it.
    private static func shut(accordion: DOM.Element) {
      for child in accordion.querySelectorAll(":scope > *") where !child.classList.contains("accordion-details") {
        shut(child)
      }
      if let summary = accordion.querySelector(":scope > .accordion-details > .accordion-summary") {
        for control in summary.querySelectorAll("input, button, select, textarea, label") {
          guard control.closest("[data-disabled-region-allow='true']") == nil,
            control.querySelector("[data-disabled-region-allow='true']") == nil
          else { continue }
          shut(control)
        }
      }
      if let content = accordion.querySelector(
        ":scope > .accordion-details > .accordion-content-clip > .accordion-content")
      {
        shut(childrenOf: content)
      }
    }
  }
#endif
