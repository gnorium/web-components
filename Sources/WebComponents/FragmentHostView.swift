#if CLIENT
  import DOMBuilder
  import EmbeddedSwiftUtilities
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
    public static func load(_ host: DOM.Element, url: String) {
      bind(host)
      let first = stringIsEmpty(Self.url(of: host))
      requestSeq += 1
      let seq = intToString(requestSeq)
      host.dataset["fragmentSeq"] = seq
      host.setAttribute("aria-busy", "true")
      host.loadFragment(url) { ok in
        // A superseded request was aborted when a newer load began: ignore its
        // callback so `aria-busy` and `fragmentFailed` reflect only the latest.
        guard stringEquals(host.dataset["fragmentSeq"] ?? "", seq) else { return }
        host.setAttribute("aria-busy", "false")
        guard ok else {
          host.dataset["fragmentFailed"] = "true"
          return
        }
        host.dataset["fragmentFailed"] = "false"
        host.dataset["fragmentUrl"] = url
        Self.hydrate(host)
        if !first { host.focus() }
      }
    }

    /// The components a list is built of, bound once each.
    private static func hydrate(_ host: DOM.Element) {
      DropdownHydration.hydrate(in: host)
      ComboboxHydration.hydrate(in: host)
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
      TooltipHydration.releaseDisconnected()
      TooltipHydration.hydrate(in: host)
    }

    /// Its filter bar's GET form and its own links, into the host.
    private static func bind(_ host: DOM.Element) {
      guard !stringEquals(host.dataset["fragmentBound"] ?? "", "true") else { return }
      host.dataset["fragmentBound"] = "true"
      _ = host.addEventListener(.submit) { (event: Event) in
        guard let form = event.target?.closest("form") else { return }
        let method = stringTrim(stringLowercased(form.getAttribute("method") ?? ""))
        if !stringIsEmpty(method) && !stringEquals(method, "get") { return }
        event.preventDefault()
        let attrAction = form.getAttribute("action") ?? ""
        let rawAction = stringIsEmpty(attrAction) ? Self.base(of: host) : attrAction
        let hashSplit = stringSplit(rawAction, separator: "#")
        let actionNoHash = hashSplit.isEmpty ? rawAction : hashSplit[0]
        let hashPart = hashSplit.count > 1 ? stringJoin(["#", hashSplit[1]], separator: "") : ""
        let query = FormData(form).toString()
        let sep = stringContains(actionNoHash, "?") ? "&" : "?"
        let targetURL = stringIsEmpty(query)
          ? rawAction
          : stringJoin([actionNoHash, sep, query, hashPart], separator: "")
        Self.load(host, url: targetURL)
      }
      _ = host.addEventListener(.click) { (event: Event) in
        if event.defaultPrevented || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || event.button != 0 {
          return
        }
        guard let link = event.target?.closest("a"), let href = link.getAttribute("href") else { return }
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
