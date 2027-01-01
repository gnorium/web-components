import EmbeddedSwiftUtilities

enum PassageDiffAlignment {
  static func gutter(codeLeft: Double, boxLeft: Double, borderStart: Double) -> Double {
    gutter(codeStart: codeLeft, boxStart: boxLeft, borderStart: borderStart, rightToLeft: false)
  }

  /// Distance between the box's inner start edge and the code text's start edge,
  /// using physical left edges in LTR and physical right edges in RTL.
  static func gutter(
    codeStart: Double, boxStart: Double, borderStart: Double, rightToLeft: Bool
  ) -> Double {
    let offset = rightToLeft ? (boxStart - borderStart - codeStart) : (codeStart - boxStart - borderStart)
    return max(0, offset)
  }

  /// Signed inline-start delta moving `.diff-content` toward the source code's
  /// inline-start edge (positive shifts inward from the start edge in both LTR and RTL).
  static func startDelta(codeStart: Double, textStart: Double, rightToLeft: Bool) -> Double {
    rightToLeft ? (textStart - codeStart) : (codeStart - textStart)
  }

  /// The row's 8px gap can shrink only to zero.
  static func shift(current: Double, delta: Double) -> Double {
    max(-8.0, current + delta)
  }
}

#if CLIENT
import DOMBuilder
import HTMLBuilder
import WebAPIs
import WebTypes

/// Corresponding source lines, including wrapped portions, move together.
/// Listen on actual scrollports; only the latest user scroll drives matching.
/// The diff's side is always its box: under a reader's pane too, where the
/// box fills its zone and scrolls both ways as the pane does (user,
/// 2026-11-05), its sideways scroll the pane's.
public enum PassageDiffSyncViewHydration {
  public static func hydrate(in root: DOM.Element) {
    pruneDisconnected()
    for field in root.querySelectorAll(".field-diff-view") {
      if let source = field.querySelector(".diff-field-input .code-code, .diff-field-input textarea, textarea") {
        // A plain text field (a Note's TextAreaView), no code pane in it:
        // its diff keeps the field's own inset, its words under the
        // field's words (user, 2026-11-05).
        bind(field, source: source, box: field.querySelector(".diff-box"), plain: field.querySelector(".code-code") == nil)
      } else {
        unbind(scope: field)
      }
    }
    for comparison in root.querySelectorAll(".prompt-text-comparison") {
      if let source = comparison.querySelector("pre.prompt-text-source") {
        bind(comparison, source: source, box: comparison.querySelector(".diff-box"), plain: true)
      } else {
        unbind(scope: comparison)
      }
    }
    for reader in root.querySelectorAll(".testament-view") {
      let translated = stringEquals(reader.querySelector(".artifact-view")?.getAttribute("data-translated") ?? "false", "true")
      let layer = translated ? "translated-markup" : "markup"
      let selector = stringJoin(
        [".artifact-markup .tei-page[data-active='true'] [data-layer='", layer, "'] .code-code"], separator: "")
      if let source = reader.querySelector(selector),
        let slot = reader.querySelector(".testament-diff[data-active='true']") {
        let box = translated ? slot.querySelector(".testament-translation-diff .diff-box") : slot.querySelector(".frame-diff-view .diff-box")
        bind(reader, source: source, box: box)
      } else {
        unbind(scope: reader)
      }
      // The document's header and its diff in the right compare pane,
      // paired on the viewer, as the page's are on the reader.
      if let viewer = reader.querySelector(".artifact-view") {
        if let source = viewer.querySelector(".artifact-document-header .code-code"),
          let box = viewer.querySelector(".artifact-compare-header .diff-box") {
          bind(viewer, source: source, box: box)
        } else {
          unbind(scope: viewer)
        }
      }
    }
  }

  /// `element` scrolled by code to `top`, and across to `left` where given:
  /// marked with where it stands (`data-passage-scroll`, "left top"), so
  /// the scroll event its move sets off is known as an echo and moves
  /// nothing back (`Pair.schedule`), whichever way it moved. Where it did
  /// not move, no event comes, and no mark is left to swallow the reader's
  /// next scroll (user, 2026-11-05: a sideways scroll of the code pane once
  /// left its diff where it was).
  public static func scroll(_ element: DOM.Element, left: Double? = nil, top: Double) {
    let before = (element.scrollLeft, element.scrollTop)
    if let left { element.scrollLeft = left }
    element.scrollTop = top
    if element.scrollLeft == before.0 && element.scrollTop == before.1 {
      element.removeAttribute("data-passage-scroll")
    } else {
      element.setAttribute(
        "data-passage-scroll",
        stringJoin([doubleToString(element.scrollLeft), doubleToString(element.scrollTop)], separator: " "))
    }
  }

  public static func bindBox(_ field: DOM.Element, area: HTML.HTMLTextAreaElement) {
    let code = field.querySelector(".code-code")
    bind(field, source: code ?? area, box: field.querySelector(".diff-box"), plain: code == nil)
  }

  private static func scrollport(_ source: DOM.Element, within scope: DOM.Element) -> DOM.Element {
    if let pane = source.closest(".artifact-markup, .artifact-document-header, .sense-editor-raw") { return pane }
    var node: DOM.Element? = source
    while let current = node {
      let overflow = window.getComputedStyle(current).getPropertyValue("overflow-y")
      if stringEquals(overflow, "auto") || stringEquals(overflow, "scroll") {
        // An unconstrained inner code block can have overflow:auto without
        // owning vertical scrolling. Continue to its constrained parent.
        if current.id == source.id || current.clientHeight == 0 || current.scrollHeight > current.clientHeight + 1 { return current }
      }
      if current.id == scope.id { break }
      node = current.parentElement
    }
    return source
  }

  /// Active bindings keyed by `scope.id` so rebinding a scope (page turns,
  /// translation toggles, fragment swaps) disconnects its previous observers
  /// and scroll listeners rather than accumulating duplicates.
  private static nonisolated(unsafe) var bindings: [Int32: Pair] = [:]

  /// Tears down observers, scroll listeners, queued frames, and the binding
  /// marker for `scope`, and prunes disconnected bindings.
  public static func unbind(scope: DOM.Element) {
    pruneDisconnected()
    if let existing = bindings[scope.id] {
      existing.teardown()
      bindings[scope.id] = nil
    }
    scope.removeAttribute("data-passage-pair")
  }

  private static func pruneDisconnected() {
    var stale: [Int32] = []
    for (id, pair) in bindings where !pair.scope.isConnected
      || !pair.source.isConnected
      || !pair.box.isConnected
      || !pair.port.isConnected
    {
      pair.teardown()
      if stringEquals(pair.scope.getAttribute("data-passage-pair") ?? "", pair.key) {
        pair.scope.removeAttribute("data-passage-pair")
      }
      stale.append(id)
    }
    for id in stale { bindings[id] = nil }
  }

  /// `plain`: the source is a plain text field, not a code pane. Its box
  /// says so (`data-passage-source`), and DiffView gives it the field's
  /// inset; a code pane's diff lines up with the code's own lines instead.
  private static func bind(_ scope: DOM.Element, source: DOM.Element, box: DOM.Element?, plain: Bool = false) {
    pruneDisconnected()
    guard let box else {
      unbind(scope: scope)
      return
    }
    box.setAttribute("data-passage-source", plain ? "field" : "code")
    let port = scrollport(source, within: scope)
    let key = stringJoin([intToString(Int(source.id)), intToString(Int(box.id))], separator: ":")
    if let existing = bindings[scope.id] {
      if stringEquals(existing.key, key) && existing.port.id == port.id {
        existing.schedulePresentation()
        return
      }
      existing.teardown()
      bindings[scope.id] = nil
    }
    scope.setAttribute("data-passage-pair", key)
    let pair = Pair(scope: scope, source: source, port: port, box: box, key: key)
    pair.resizeHandle = source.observeResize { _, _ in
      pair.cachedAnchors = []
      pair.schedulePresentation()
    }
    pair.mutationHandle = scope.observeMutations(subtree: true, attributeFilter: ["data-reflow", "data-header", "style", "class"]) {
      pair.cachedAnchors = []
      pair.schedulePresentation()
    }
    pair.portScrollListener = port.addEventListener(.scroll) { _ in pair.schedule(fromSource: true) }
    pair.boxScrollListener = box.addEventListener(.scroll) { _ in pair.schedule(fromSource: false) }
    bindings[scope.id] = pair
    pair.presentation()
  }

  private final class Pair: @unchecked Sendable {
    /// `box` is the diff's side: it scrolls its lines both ways.
    let scope: DOM.Element, source: DOM.Element, port: DOM.Element, box: DOM.Element
    let key: String
    var active = true
    var resizeHandle: Int32 = -1
    var mutationHandle: Int32 = -1
    var portScrollListener: Int32 = -1
    var boxScrollListener: Int32 = -1
    var scrollFrame: Int32 = 0
    var presentationFrame: Int32 = 0
    var queued = false
    var presentationQueued = false
    var fromSource = true
    var cachedText = ""
    var cachedStyle = ""
    var cachedWidth = 0.0
    var cachedHeight = 0.0
    var cachedPositions: [Double] = []
    var presentationKey = ""
    var cachedAnchors: [(source: Double, diff: Double)] = []
    var cachedAnchorSourceHeight = -1.0
    var cachedAnchorDiffHeight = -1.0
    var cachedAnchorSourceWidth = -1.0

    init(scope: DOM.Element, source: DOM.Element, port: DOM.Element, box: DOM.Element, key: String) {
      self.scope = scope; self.source = source; self.port = port; self.box = box; self.key = key
    }

    func teardown() {
      active = false
      if presentationFrame != 0 { window.cancelAnimationFrame(presentationFrame); presentationFrame = 0 }
      if scrollFrame != 0 { window.cancelAnimationFrame(scrollFrame); scrollFrame = 0 }
      presentationQueued = false
      queued = false
      if resizeHandle >= 0 { source.unobserveResize(resizeHandle); resizeHandle = -1 }
      if mutationHandle >= 0 { scope.unobserveMutations(mutationHandle); mutationHandle = -1 }
      if portScrollListener >= 0 { port.removeEventListener(.scroll, portScrollListener); portScrollListener = -1 }
      if boxScrollListener >= 0 { box.removeEventListener(.scroll, boxScrollListener); boxScrollListener = -1 }
      box.removeAttribute("data-passage-linked")
    }

    // The scope observes its own style mutations. A settled frame must write nothing.
    private func setStyle(_ element: DOM.Element, _ property: String, _ value: String) {
      let current = element.style.getPropertyValue(property)
      guard !stringEquals(current, value) else { return }
      element.style.setProperty(property, value)
    }

    private func setGutter(_ gutter: Double) {
      if !stringIsEmpty(box.style.getPropertyValue("--passage-shift")) {
        _ = box.style.removeProperty("--passage-shift")
      }
      setStyle(box, "--code-start", pxString(gutter))
    }

    /// The diff follows the source's wrapping mode and effective code size.
    /// Its different viewport width is handled by logical-line geometry.
    func presentation() {
      guard active, stringEquals(scope.getAttribute("data-passage-pair") ?? "", key),
        source.clientWidth > 0, let rect = source.getBoundingClientRect(),
        let lines = box.querySelector(".diff-lines") else { return }
      let style = window.getComputedStyle(source)
      let scale = source.offsetWidth > 0 ? rect.width / source.offsetWidth : 1
      let wrap = style.getPropertyValue("white-space")
      let family = style.getPropertyValue("font-family")
      let size = pixels(style.getPropertyValue("font-size")) * scale
      let leading = pixels(style.getPropertyValue("line-height")) * scale
      let wraps = !(stringEquals(wrap, "pre") || stringEquals(wrap, "nowrap"))
      // Wrapped, each line's text as wide as the source's code line, so a
      // diff line breaks where its source line does (user, 2026-10-26:
      // Reflow's diff wraps with its pane, line for line).
      // The text's own box: a line that holds its gutter as its padding
      // (a reader's code pane) counts from its text, not its edge. Its
      // width as drawn, to the fraction (`clientWidth` is rounded to a
      // pixel: a word that just fits the code line would wrap in the diff).
      let first = source.querySelector(".code-line")
      let lineStyle = first.map { window.getComputedStyle($0) }
      let padStart = pixels(lineStyle?.getPropertyValue("padding-inline-start") ?? "0")
      let padEnd = pixels(lineStyle?.getPropertyValue("padding-inline-end") ?? "0")
      let drawn = first?.getBoundingClientRect()?.width ?? 0
      let column = wraps ? max(0, drawn - (padStart + padEnd) * scale) : 0
      let signature = stringJoin(
        [wrap, family, doubleToString(size), doubleToString(leading), doubleToString(column)], separator: "|")
      // Its text column under the source's, wrapped or not, each time it is
      // shown (it is measured only while both are drawn, neither scrolled
      // across): the first line's text moved by what still parts it from
      // the code's (user, 2026-10-26).
      // Side-by-side compare pane (`.artifact-compare`): align the diff's
      // gutter width to the source's padding-inline-start without applying a
      // horizontal `--passage-shift` across separate columns.
      let linesStyle = window.getComputedStyle(lines)
      let sourceMode = stringLowercased(stringTrim(style.getPropertyValue("writing-mode")))
      let linesMode = stringLowercased(stringTrim(linesStyle.getPropertyValue("writing-mode")))
      let isVertical =
        stringStartsWith(sourceMode, "vertical-") || stringStartsWith(sourceMode, "sideways-")
        || stringStartsWith(linesMode, "vertical-") || stringStartsWith(linesMode, "sideways-")
      let isRTL = stringEquals(style.getPropertyValue("direction"), "rtl")
        || stringEquals(linesStyle.getPropertyValue("direction"), "rtl")
      if box.closest(".artifact-compare") != nil {
        setGutter(max(0, padStart * scale))
      } else if !isVertical, box.clientWidth > 0, source.scrollLeft == 0, port.scrollLeft == 0, box.scrollLeft == 0,
        let line = first?.getBoundingClientRect()
      {
        let codeStart = isRTL ? (line.right - padStart * scale) : (line.left + padStart * scale)
        // A reader's page diff (user, 2026-11-17): one edge for all of it,
        // its code's: its lines' text there, each sign centered in the
        // gutter before it as the code's numbers are, and its "± Diff" the
        // same—the icon centered in it, its word at the edge.
        if box.closest(".frame-diff-view, .testament-translation-diff") != nil {
          guard let boxRect = box.getBoundingClientRect() else { return }
          let boxStyle = window.getComputedStyle(box)
          let border = pixels(boxStyle.getPropertyValue(isRTL ? "border-right-width" : "border-left-width"))
          let boxStart = isRTL ? boxRect.right : boxRect.left
          let gutter = PassageDiffAlignment.gutter(
            codeStart: codeStart, boxStart: boxStart, borderStart: border, rightToLeft: isRTL)
          setGutter(gutter)
          if let label = box.parentElement?.querySelector(".diff-label"),
            let icon = label.querySelector("svg")?.getBoundingClientRect()
          {
            let side = pxString(max(0, (gutter - icon.width) / 2))
            setStyle(label, "padding-inline-start", side)
            setStyle(label.querySelector(".icon-label-view") ?? label, "gap", side)
          }
        } else if !stringIsEmpty(box.style.getPropertyValue("--code-start")) {
          // A box moved out of the reader. Measure its ordinary gap next frame.
          _ = box.style.removeProperty("--code-start")
        } else if let text = box.querySelector(".diff-content")?.getBoundingClientRect() {
          let textStart = isRTL ? text.right : text.left
          let delta = PassageDiffAlignment.startDelta(codeStart: codeStart, textStart: textStart, rightToLeft: isRTL)
          if abs(delta) >= 0.5 {
            let current = pixels(box.style.getPropertyValue("--passage-shift"))
            let shift = PassageDiffAlignment.shift(current: current, delta: delta)
            setStyle(box, "--passage-shift", pxString(shift))
          }
        }
      }
      if stringEquals(signature, presentationKey) { return }
      presentationKey = signature
      cachedAnchors = []
      box.setAttribute("data-passage-linked", "true")
      box.setAttribute("data-passage-wrap", wraps ? "true" : "false")
      if column > 0 {
        setStyle(box, "--passage-column", pxString(column))
      } else {
        _ = box.style.removeProperty("--passage-column")
      }
      setStyle(lines, "font-family", family)
      setStyle(lines, "font-size", pxString(size))
      if leading > 0 {
        setStyle(lines, "line-height", pxString(leading))
        setStyle(box, "--passage-line-height", pxString(leading))
      }
    }

    /// `presentation` in the next frame, once however often it is asked
    /// for: read from the change's own callback, it laid the page out in the
    /// middle of a frame the browser then laid out again (a Hamlet header
    /// shown: 39 ms forced, then 56 ms, dev 2026-10-26).
    func schedulePresentation() {
      guard active, !presentationQueued else { return }
      presentationQueued = true
      presentationFrame = window.requestAnimationFrame { [self] in
        presentationFrame = 0
        presentationQueued = false
        guard active else { return }
        presentation()
      }
    }

    func schedule(fromSource: Bool) {
      guard active, stringEquals(scope.getAttribute("data-passage-pair") ?? "", key), source.clientWidth > 0,
        port.clientHeight > 0, box.clientHeight > 0 else { return }
      let origin = fromSource ? port : box
      // The echo of a move this pair made (`scroll`), either way: where it
      // stands as marked, both across and down, it moves nothing back.
      if let mark = origin.getAttribute("data-passage-scroll") {
        origin.removeAttribute("data-passage-scroll")
        let at = stringSplit(mark, separator: " ")
        if at.count == 2, let left = parseDouble(at[0]), let top = parseDouble(at[1]),
          abs(origin.scrollLeft - left) < 1, abs(origin.scrollTop - top) < 1
        {
          return
        }
      }
      self.fromSource = fromSource
      if queued { return }
      queued = true
      scrollFrame = window.requestAnimationFrame { [self] in
        scrollFrame = 0
        queued = false
        guard active, stringEquals(scope.getAttribute("data-passage-pair") ?? "", key) else { return }
        synchronize()
      }
    }

    func positions() -> [Double] {
      let text: String
      if let area = source as? HTML.HTMLTextAreaElement { text = area.value }
      else {
        // No ?? here: HTMLContent's optional textContent is a separate,
        // non-live overload. DOM.Element's String getter reads the real DOM.
        text = source.textContent
      }
      // Numbered code lines already have exact geometry, including their
      // gutter, wrapping, and inherited CSS zoom. Use it without a mirror.
      let live = source.querySelectorAll(".code-line")
      if live.count == stringSplit(text, separator: "\n").count, !live.isEmpty,
        let rect = source.getBoundingClientRect() {
        let scale = source.offsetWidth > 0 ? rect.width / source.offsetWidth : 1
        let inset = pixels(window.getComputedStyle(source).getPropertyValue("padding-top"))
        var offsets = live.map { (($0.getBoundingClientRect()?.top ?? rect.top) - rect.top) / max(0.01, scale) - inset }
        if let last = live.last?.getBoundingClientRect() { offsets.append((last.bottom - rect.top) / max(0.01, scale) - inset) }
        return offsets
      }
      let style = window.getComputedStyle(source)
      let names = ["font-family", "font-size", "font-weight", "line-height", "letter-spacing", "word-spacing", "white-space", "overflow-wrap", "word-break", "tab-size"]
      let values = names.map { style.getPropertyValue($0) }
      let signature = stringJoin(values, separator: ";")
      if source.clientWidth == cachedWidth && source.scrollHeight == cachedHeight && stringEquals(text, cachedText)
        && stringEquals(signature, cachedStyle) { return cachedPositions }
      let mirror = document.createElement(.div)
      for (index, name) in names.enumerated() { mirror.style.setProperty(name, values[index]) }
      let padding = pixels(style.getPropertyValue("padding-left")) + pixels(style.getPropertyValue("padding-right"))
      mirror.style.setProperty("width", pxString(max(1, source.clientWidth - padding)))
      mirror.style.setProperty("position", "fixed")
      mirror.style.setProperty("visibility", "hidden")
      mirror.style.setProperty("pointer-events", "none")
      mirror.style.setProperty("inset", "0 auto auto 0")
      for line in stringSplit(text, separator: "\n") {
        let row = document.createElement(.div)
        row.textContent = stringIsEmpty(line) ? "\u{00a0}" : line
        mirror.appendChild(row)
      }
      document.body.appendChild(mirror)
      let top = mirror.getBoundingClientRect()?.top ?? 0
      var result = mirror.querySelectorAll("div").map { ($0.getBoundingClientRect()?.top ?? top) - top }
      result.append((mirror.getBoundingClientRect()?.height ?? 0))
      mirror.remove()
      mirror.forgetIfDetached()
      cachedText = text; cachedStyle = signature; cachedWidth = source.clientWidth; cachedHeight = source.scrollHeight
      cachedPositions = result
      return result
    }

    /// The pair's correspondence, as points of the two scrolled contents
    /// (source, diff) that stand for the same place: both tops, each source
    /// line's top with its own row's (an unchanged or inserted row, by
    /// `data-diff-at`), the last line's end with the last row's, and both
    /// ends. Between two points either side moves in proportion, so a
    /// stretch only one side has—removed rows, lines outside the hunks—is
    /// spread over its neighbors' span instead of leapt. Each point is past
    /// the one before on both sides, so the mapping runs one way, without
    /// steps.
    func anchors(origin: Double, scale: Double, boxRect: DOM.Rect) -> [(source: Double, diff: Double)] {
      let lines = positions()
      // Each line number's row top, -1 where it has none.
      var rowTops = [Double](repeating: -1, count: lines.count + 1)
      var lastBottom = 0.0
      for row in box.querySelectorAll(".diff-row") {
        guard let rect = row.getBoundingClientRect() else { continue }
        lastBottom = box.scrollTop + rect.bottom - boxRect.top
        if stringEquals(row.getAttribute("data-diff-line") ?? "", "removed") { continue }
        let number = parseInt(row.getAttribute("data-diff-at") ?? "") ?? 0
        if number > 0, number < rowTops.count, rowTops[number] < 0 {
          rowTops[number] = box.scrollTop + rect.top - boxRect.top
        }
      }
      let sourceEnd = port.scrollHeight, diffEnd = box.scrollHeight
      var points: [(source: Double, diff: Double)] = [(0, 0)]
      func add(_ source: Double, _ diff: Double) {
        guard let last = points.last, source > last.source, diff > last.diff, source < sourceEnd, diff < diffEnd
        else { return }
        points.append((source, diff))
      }
      if lines.count > 1 {
        for index in 0..<(lines.count - 1) {
          if rowTops[index + 1] >= 0 { add(origin + lines[index] * scale, rowTops[index + 1]) }
        }
        add(origin + lines[lines.count - 1] * scale, lastBottom)
      }
      points.append((sourceEnd, diffEnd))
      return points
    }

    /// `value` carried from one side's points to the other's: in proportion
    /// within the span that holds it.
    static func carry(_ value: Double, _ points: [(source: Double, diff: Double)], fromSource: Bool) -> Double {
      guard let first = points.first, let last = points.last else { return value }
      let from = { (point: (source: Double, diff: Double)) in fromSource ? point.source : point.diff }
      let to = { (point: (source: Double, diff: Double)) in fromSource ? point.diff : point.source }
      if value <= from(first) { return to(first) }
      if value >= from(last) { return to(last) }
      var low = 1
      var high = points.count - 1
      while low < high {
        let mid = (low + high) / 2
        if from(points[mid]) < value { low = mid + 1 } else { high = mid }
      }
      let a = points[low - 1], b = points[low]
      let span = from(b) - from(a)
      return to(a) + (span > 0 ? (value - from(a)) / span : 1) * (to(b) - to(a))
    }

    /// The other side scrolled to the place the moved one shows. A side's
    /// place is the point of its content at the same fraction of its
    /// viewport as it has scrolled of its range (its top at the start, its
    /// end at the end), so both ends meet, and carrying a place back gives
    /// the scroll it came from.
    func synchronize() {
      if stringIsEmpty(presentationKey) { presentation() }
      let sourceHeight = port.scrollHeight
      let diffHeight = box.scrollHeight
      let sourceWidth = source.clientWidth
      guard sourceWidth > 0, port.clientHeight > 0, box.clientHeight > 0 else { return }
      let points: [(source: Double, diff: Double)]
      if !cachedAnchors.isEmpty
        && sourceHeight == cachedAnchorSourceHeight
        && diffHeight == cachedAnchorDiffHeight
        && sourceWidth == cachedAnchorSourceWidth
      {
        points = cachedAnchors
      } else {
        guard let sourceRect = source.getBoundingClientRect(), let portRect = port.getBoundingClientRect(),
          let boxRect = box.getBoundingClientRect(), !box.querySelectorAll(".diff-row").isEmpty
        else { return }
        let scale = source.offsetWidth > 0 ? sourceRect.width / source.offsetWidth : 1
        let padding = pixels(window.getComputedStyle(source).getPropertyValue("padding-top")) * scale
        let origin = source.id == port.id ? padding : port.scrollTop + sourceRect.top - portRect.top + padding
        points = anchors(origin: origin, scale: scale, boxRect: boxRect)
        cachedAnchors = points
        cachedAnchorSourceHeight = sourceHeight
        cachedAnchorDiffHeight = diffHeight
        cachedAnchorSourceWidth = sourceWidth
      }
      let sourceRange = max(0, sourceHeight - port.clientHeight)
      let diffRange = max(0, diffHeight - box.clientHeight)
      if fromSource {
        let place = port.scrollTop + (sourceRange > 0 ? port.scrollTop / sourceRange : 0) * port.clientHeight
        let focus = Self.carry(place, points, fromSource: true)
        PassageDiffSyncViewHydration.scroll(
          box, left: port.scrollLeft, top: focus * diffRange / max(1, diffHeight))
      } else {
        let place = box.scrollTop + (diffRange > 0 ? box.scrollTop / diffRange : 0) * box.clientHeight
        let focus = Self.carry(place, points, fromSource: false)
        PassageDiffSyncViewHydration.scroll(
          port, left: box.scrollLeft, top: focus * sourceRange / max(1, sourceHeight))
      }
    }
  }

  private static func pixels(_ value: String) -> Double { parseDouble(stringRemoveSuffix(value, "px")) ?? 0 }
  private static func pxString(_ value: Double) -> String { stringJoin([doubleToString(value), "px"], separator: "") }
}
#endif
