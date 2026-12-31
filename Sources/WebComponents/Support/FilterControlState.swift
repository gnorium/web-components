#if CLIENT
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import WebAPIs
  import WebTypes

  /// A fragment can contain both live pickers and controls awaiting hydration.
  /// Live instances also close their popovers and manage their own field state.
  func setUnhydratedFilterControlsDisabled(
    _ disabled: Bool, in root: DOM.Element, viewClass: String, controls: String
  ) {
    let selector = stringJoin([".", viewClass, ":not([data-hydrated])"], separator: "")
    var views = root.querySelectorAll(selector)
    if root.classList.contains(viewClass), !root.hasAttribute("data-hydrated") {
      views.append(root)
    }
    for view in views {
      view.setAttribute(data("disabled"), disabled)
      for control in view.querySelectorAll(controls) {
        if disabled {
          control.setAttribute("disabled", "")
        } else {
          control.removeAttribute("disabled")
        }
      }
    }
  }
#endif
