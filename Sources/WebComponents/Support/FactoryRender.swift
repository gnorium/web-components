#if CLIENT
  import DOMBuilder
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  /// Parses component HTML inside a temporary wrapper, detaches its root
  /// element, and releases the empty wrapper handle from the JS bridge so
  /// client factories never leak detached `elements` Map entries.
  func renderDetachedElement(_ html: String, in tag: HTML.TagName = .div) -> DOM.Element {
    let wrapper = document.createElement(tag)
    wrapper.innerHTML = html
    if let element = wrapper.firstElementChild {
      element.remove()
      wrapper.forgetIfDetached()
      return element
    }
    return wrapper
  }
#endif
