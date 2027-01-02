import EmbeddedSwiftUtilities

/// Shared WASI-safe error and retry markup contract for `FragmentHostView`.
public enum FragmentHostErrorMarkup {
  public static let containerClass = "fragment-host-error"
  public static let messageClass = "fragment-host-error-message"
  public static let retryClass = "fragment-host-retry"
  public static let retryAttribute = "data-fragment-retry-url"
  public static let defaultMessage = "Couldn’t load this content."
  public static let retryLabel = "Retry"

  /// Escapes HTML text and attribute delimiters using pure ASCII byte scanning.
  public static func escapeHTML(_ raw: String) -> String {
    var out: [UInt8] = []
    out.reserveCapacity(raw.utf8.count)
    for byte in raw.utf8 {
      switch byte {
      case 38: out.append(contentsOf: [38, 97, 109, 112, 59])        // &amp;
      case 60: out.append(contentsOf: [38, 108, 116, 59])             // &lt;
      case 62: out.append(contentsOf: [38, 103, 116, 59])             // &gt;
      case 34: out.append(contentsOf: [38, 113, 117, 111, 116, 59])   // &quot;
      case 39: out.append(contentsOf: [38, 35, 51, 57, 59])           // &#39;
      default: out.append(byte)
      }
    }
    return String(decoding: out, as: UTF8.self)
  }

  /// Renders the accessible `role="alert"` retry banner carrying `retryURL`.
  public static func html(
    message: String = defaultMessage,
    retryURL: String
  ) -> String {
    stringJoin([
      "<div class=\"", containerClass, "\" role=\"alert\">",
      "<span class=\"", messageClass, "\">", escapeHTML(message), "</span>",
      "<button type=\"button\" class=\"", retryClass, "\" ",
      retryAttribute, "=\"", escapeHTML(retryURL), "\">",
      escapeHTML(retryLabel),
      "</button>",
      "</div>",
    ], separator: "")
  }
}

/// Shared WASM-safe form submission resolution for `FragmentHostView`,
/// honoring submitter `formmethod`, `formaction`, and `formtarget` overrides.
public enum FragmentHostFormResolution {
  /// Effective lowercase submission method, honoring `submitterFormMethod`
  /// when present on the initiating submit button.
  public static func effectiveMethod(
    submitterFormMethod: String?,
    formMethod: String?
  ) -> String {
    let raw: String
    if let override = submitterFormMethod {
      raw = override
    } else {
      raw = formMethod ?? ""
    }
    return stringTrim(stringLowercased(raw))
  }

  /// Whether a fragment-hosted form submission should be intercepted as an
  /// in-place GET fragment load.
  public static func shouldInterceptGET(
    submitterFormMethod: String?,
    formMethod: String?,
    submitterFormTarget: String?,
    formTarget: String?
  ) -> Bool {
    let method = effectiveMethod(
      submitterFormMethod: submitterFormMethod,
      formMethod: formMethod
    )
    guard stringIsEmpty(method) || stringEquals(method, "get") else { return false }
    let rawTarget: String
    if let override = submitterFormTarget {
      rawTarget = override
    } else {
      rawTarget = formTarget ?? ""
    }
    let target = stringTrim(stringLowercased(rawTarget))
    return stringIsEmpty(target) || stringEquals(target, "_self")
  }

  /// Effective submission action URL, honoring `submitterFormAction` when
  /// present on the initiating submit button, then `formAction`, then `hostBase`.
  public static func effectiveAction(
    submitterFormAction: String?,
    formAction: String?,
    hostBase: String
  ) -> String {
    if let override = submitterFormAction {
      let trimmed = stringTrim(override)
      return stringIsEmpty(trimmed) ? hostBase : trimmed
    }
    let trimmed = stringTrim(formAction ?? "")
    return stringIsEmpty(trimmed) ? hostBase : trimmed
  }

  /// Combines `action` and a serialized `application/x-www-form-urlencoded`
  /// `query`, preserving any fragment identifier verbatim.
  public static func targetURL(action: String, query: String) -> String {
    if stringIsEmpty(query) { return action }
    let hashIndex = stringIndexOf(action, "#") ?? action.utf8.count
    let actionNoHash = stringSubstring(action, from: 0, to: hashIndex)
    let hashPart = stringSubstring(action, from: hashIndex)
    let sep = stringContains(actionNoHash, "?") ? "&" : "?"
    return stringJoin([actionNoHash, sep, query, hashPart], separator: "")
  }
}

#if CLIENT
  import DOMBuilder
  import WebAPIs
  import WebTypes

  /// An element that holds a list the server renders on its own (a
  /// dialog's table, with its filter bar and pager): what the list asks
  /// again—its filter bar's GET form, its pager, its sort headers, a link to
  /// another page of it—loads into the element, never navigating the page.
  ///
  /// `data-fragment-host-view` marks the element; it holds the list it last
  /// loaded as `data-fragment-url`. The list's root names its own address as
  /// `data-fragment-base`, which every link of its own starts with, and its
  /// stylesheets come with it (the response's `Link` header).
  public enum FragmentHostView {
    private static nonisolated(unsafe) var requestSeq = 0

    /// The list a host holds, or "" before its first load.
    public static func url(of host: DOM.Element) -> String {
      host.dataset["fragmentUrl"] ?? ""
    }

    /// Loads `url` into `host` and binds what it brought. The first load
    /// leaves the focus where it is; a later one, asked from inside the
    /// list, puts it on the host so the keyboard stays in the list.
    /// On failure, an unpopulated host replaces its spinner with an
    /// accessible `role="alert"` Retry banner; a host with valid content
    /// (or `data-fragment-preserve-on-error="true"`) preserves it and shows
    /// the inline Retry alert above it.
    public static func load(_ host: DOM.Element, url: String) {
      bind(host)
      let first = stringIsEmpty(Self.url(of: host))
      let preserveOnError =
        stringEquals(host.dataset["fragmentLoaded"] ?? "", "true")
        || !first
        || stringEquals(host.dataset["fragmentPreserveOnError"] ?? "", "true")
      requestSeq += 1
      let seq = intToString(requestSeq)
      host.dataset["fragmentSeq"] = seq
      host.setAttribute("aria-busy", "true")
      if let pendingRetry = host.querySelector(":scope > .fragment-host-error [data-fragment-retry-url]") {
        pendingRetry.setAttribute("disabled", "")
      }
      host.loadFragment(url) { ok in
        // A superseded request was aborted when a newer load began: ignore its
        // callback so `aria-busy` and `fragmentFailed` reflect only the latest.
        guard stringEquals(host.dataset["fragmentSeq"] ?? "", seq) else { return }
        host.setAttribute("aria-busy", "false")
        guard ok else {
          host.dataset["fragmentFailed"] = "true"
          Self.showError(in: host, retryURL: url, preserveContent: preserveOnError)
          return
        }
        Self.clearError(in: host)
        host.dataset["fragmentFailed"] = "false"
        host.dataset["fragmentLoaded"] = "true"
        host.dataset["fragmentUrl"] = url
        Self.hydrate(host)
        if !first { host.focus() }
      }
    }

    private static func clearError(in host: DOM.Element) {
      for banner in host.querySelectorAll(":scope > .fragment-host-error") {
        banner.remove()
        banner.forgetIfDetached()
      }
    }

    private static func showError(in host: DOM.Element, retryURL: String, preserveContent: Bool) {
      let banner = document.createElement("div")
      banner.className = FragmentHostErrorMarkup.containerClass
      banner.setAttribute("role", "alert")
      banner.style.setProperty("display", "flex")
      banner.style.setProperty("align-items", "center")
      banner.style.setProperty("flex-wrap", "wrap")
      banner.style.setProperty("gap", "var(--spacing-8)")
      banner.style.setProperty("padding", "var(--spacing-12)")
      banner.style.setProperty("border", "var(--border-width-base) solid var(--border-color-red)")
      banner.style.setProperty("border-radius", "var(--border-radius-base)")
      banner.style.setProperty("background-color", "var(--background-color-red-subtle)")
      banner.style.setProperty("color", "var(--color-base)")

      let text = document.createElement("span")
      text.className = FragmentHostErrorMarkup.messageClass
      text.textContent = FragmentHostErrorMarkup.defaultMessage
      banner.appendChild(text)

      let button = document.createElement("button")
      button.className = FragmentHostErrorMarkup.retryClass
      button.setAttribute("type", "button")
      button.setAttribute(FragmentHostErrorMarkup.retryAttribute, retryURL)
      button.textContent = FragmentHostErrorMarkup.retryLabel
      button.style.setProperty("padding", "var(--spacing-4) var(--spacing-12)")
      button.style.setProperty("border", "var(--border-width-base) solid var(--border-color-base)")
      button.style.setProperty("border-radius", "var(--border-radius-base)")
      button.style.setProperty("background-color", "var(--background-color-base)")
      button.style.setProperty("color", "var(--color-base)")
      button.style.setProperty("font", "inherit")
      button.style.setProperty("cursor", "pointer")
      banner.appendChild(button)

      if preserveContent {
        clearError(in: host)
        if let firstChild = host.querySelector(":scope > *") {
          host.insertBefore(banner, firstChild)
        } else {
          host.appendChild(banner)
        }
      } else {
        FilterBarHydration.disposeControls(in: host)
        host.replaceChildren([banner])
        MenuItemHydration.pruneDisconnected()
        MenuHydration.pruneDisconnected()
        SelectHydration.pruneDisconnected()
        TableHydration.pruneDisconnected()
      }
    }

    /// The components a list is built of, bound once each.
    private static func hydrate(_ host: DOM.Element) {
      // loadFragment has already replaced the children. Prune every registry
      // even if the new fragment has no controls of that kind.
      TooltipHydration.releaseDisconnected()
      DropdownHydration.hydrate(in: host)
      ComboboxHydration.hydrate(in: host)
      MenuItemHydration.hydrate(in: host)
      MenuHydration.hydrate(in: host)
      SelectHydration.hydrate(in: host)
      TextInputHydration.hydrate(in: host)
      DatePickerHydration.hydrateIfPresent()
      TimeInputHydration.hydrateIfPresent()
      NumberRangeInputHydration.hydrateIfPresent()
      FilterBarHydration.hydrate(in: host)
      TableHydration.hydrate(in: host)
      PaginationHydration.hydrate(in: host)
      // Its stamps in the reader's clock before its tooltips move their
      // bubbles away; the page's own, already written, are left as they are
      // (the pass is idempotent).
      LocalTimeHydration.hydrateIfPresent()
      TooltipHydration.hydrate(in: host)
    }

    /// Its filter bar's GET form and its own links, into the host.
    private static func bind(_ host: DOM.Element) {
      guard !stringEquals(host.dataset["fragmentBound"] ?? "", "true") else { return }
      host.dataset["fragmentBound"] = "true"
      _ = host.addEventListener(.submit) { (event: Event) in
        guard !event.defaultPrevented,
          let form = event.target?.closest("form"),
          form.closest("[data-fragment-host-view]")?.id == host.id
        else { return }
        let submitter = event.submitter
        guard FragmentHostFormResolution.shouldInterceptGET(
          submitterFormMethod: submitter?.getAttribute("formmethod"),
          formMethod: form.getAttribute("method"),
          submitterFormTarget: submitter?.getAttribute("formtarget"),
          formTarget: form.getAttribute("target")
        ) else { return }
        event.preventDefault()
        let rawAction = FragmentHostFormResolution.effectiveAction(
          submitterFormAction: submitter?.getAttribute("formaction"),
          formAction: form.getAttribute("action"),
          hostBase: Self.base(of: host)
        )
        let query = FormData(form, submitter: submitter).toString()
        let targetURL = FragmentHostFormResolution.targetURL(action: rawAction, query: query)
        Self.load(host, url: targetURL)
      }
      _ = host.addEventListener(.click) { (event: Event) in
        if event.defaultPrevented || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || event.button != 0 {
          return
        }
        if let retryBtn = event.target?.closest("[data-fragment-retry-url]"),
          retryBtn.closest("[data-fragment-host-view]")?.id == host.id
            || retryBtn.parentElement?.parentElement?.id == host.id
        {
          if retryBtn.hasAttribute("disabled") { return }
          guard let retryURL = retryBtn.getAttribute(FragmentHostErrorMarkup.retryAttribute),
            !stringIsEmpty(retryURL)
          else { return }
          event.preventDefault()
          event.stopPropagation()
          guard LinkView.isSafeURL(retryURL) else { return }
          Self.load(host, url: retryURL)
          return
        }
        guard let link = event.target?.closest("a"),
          link.closest("[data-fragment-host-view]")?.id == host.id,
          let href = link.getAttribute("href")
        else { return }
        if link.hasAttribute("download") { return }
        if let target = link.getAttribute("target"), !stringIsEmpty(target), !stringEquals(target, "_self") { return }
        let base = Self.base(of: host)
        guard !stringIsEmpty(base), Self.matchesBase(href: href, base: base) else { return }
        event.preventDefault()
        Self.load(host, url: href)
      }
    }

    private static func matchesBase(href: String, base: String) -> Bool {
      if stringEquals(href, base) { return true }
      if stringEndsWith(base, "/") { return stringStartsWith(href, base) }
      return stringStartsWith(href, stringJoin([base, "/"], separator: ""))
        || stringStartsWith(href, stringJoin([base, "?"], separator: ""))
        || stringStartsWith(href, stringJoin([base, "#"], separator: ""))
    }

    /// The address the list it holds names as its own.
    private static func base(of host: DOM.Element) -> String {
      host.querySelector("[data-fragment-base]")?.getAttribute(data("fragment-base")) ?? ""
    }
  }
#endif
