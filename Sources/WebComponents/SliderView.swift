/// Overflow-safe arithmetic shared by `SliderView` (server) and `Slider`
/// (client, where `Int` is 32-bit on wasm32).
enum SliderArithmetic {
  static func saturatingAdd(_ lhs: Int, _ rhs: Int) -> Int {
    let (result, overflow) = lhs.addingReportingOverflow(rhs)
    if overflow { return rhs >= 0 ? Int.max : Int.min }
    return result
  }

  static func saturatingSubtract(_ lhs: Int, _ rhs: Int) -> Int {
    let (result, overflow) = lhs.subtractingReportingOverflow(rhs)
    if overflow { return rhs >= 0 ? Int.min : Int.max }
    return result
  }

  static func saturatingMultiply(_ lhs: Int, _ rhs: Int) -> Int {
    let (result, overflow) = lhs.multipliedReportingOverflow(by: rhs)
    if overflow { return (lhs < 0) == (rhs < 0) ? Int.max : Int.min }
    return result
  }

  /// Where `value` stands between `low` and `high`, 0 to 1, converting
  /// endpoints to `Double` before subtracting so wide signed spans never
  /// overflow `Int`.
  static func fraction(_ value: Int, min low: Int, max high: Int) -> Double {
    guard high > low else { return 0 }
    let held = Swift.min(Swift.max(value, low), high)
    let span = Double(high) - Double(low)
    guard span > 0 else { return 0 }
    return Swift.min(Swift.max((Double(held) - Double(low)) / span, 0), 1)
  }

  /// The integer value at `fraction` (0...1) between `low` and `high`,
  /// without overflowing `Int` subtraction or float-to-Int conversion.
  static func value(atFraction fraction: Double, min low: Int, max high: Int) -> Int {
    let upper = Swift.max(low, high)
    guard upper > low, !fraction.isNaN else { return low }
    let clamped = Swift.min(Swift.max(fraction, 0), 1)
    if clamped <= 0 { return low }
    if clamped >= 1 { return upper }
    let span = Double(upper) - Double(low)
    let raw = (Double(low) + span * clamped).rounded()
    if raw <= Double(low) { return low }
    if raw >= Double(upper) { return upper }
    return Int(raw)
  }
}

#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebTypes

  /// A slider: one value on a horizontal track, chosen by dragging its
  /// handle, by a click or a tap anywhere on the track, or from the
  /// keyboard—the arrows a `step`, Page Up and Page Down a `pageStep`, Home
  /// and End the ends. The WAI-ARIA slider pattern: the root is the focusable
  /// `role="slider"`, its value in `aria-valuenow` and, when the number alone
  /// says too little (a time, a size), in words in `aria-valuetext`.
  ///
  /// A medium control's height (40px) on every side of its thin track, so
  /// the whole box is the touch target. The fill runs from the track's start
  /// to the handle, both placed by `--slider-fraction` (0 to 1) on the root,
  /// logical edges throughout, so right-to-left mirrors it. Optional `ticks`
  /// mark values along the track—small gaps cut into it, as a video's
  /// chapters are.
  ///
  /// The client (`Slider`) moves it and tells its host: `slider-start` as a
  /// press begins a drag, `slider-input` as the value changes (a drag, at
  /// most once a frame), `slider-change` once it is chosen (a drag let go, a
  /// click, a key), each carrying the value in its detail. A
  /// drag holds `data-dragging="true"` on the root, so a host updating the
  /// value itself (a playing position) leaves the reader's hand alone.
  public struct SliderView: HTMLContent {
    let value: Int
    let min: Int
    let max: Int
    let step: Int
    let pageStep: Int
    let valueText: String?
    let ticks: [Int]
    let disabled: Bool
    let ariaLabel: String?
    let `class`: String

    public init(
      value: Int = 0,
      min: Int = 0,
      max: Int = 100,
      step: Int = 1,
      pageStep: Int? = nil,
      valueText: String? = nil,
      ticks: [Int] = [],
      disabled: Bool = false,
      ariaLabel: String? = nil,
      class: String = ""
    ) {
      let safeMax = Swift.max(min, max)
      let safeStep = Swift.max(1, step)
      self.min = min
      self.max = safeMax
      self.value = Swift.min(Swift.max(value, min), safeMax)
      self.step = safeStep
      if let pageStep {
        self.pageStep = Swift.max(1, pageStep)
      } else {
        self.pageStep = Swift.max(1, SliderArithmetic.saturatingMultiply(safeStep, 10))
      }
      self.valueText = valueText
      self.ticks = ticks
      self.disabled = disabled
      self.ariaLabel = ariaLabel
      self.`class` = `class`
    }

    /// Where `value` stands between the ends, 0 to 1.
    static func fraction(_ value: Int, min: Int, max: Int) -> Double {
      SliderArithmetic.fraction(value, min: min, max: max)
    }

    public func build() -> DOM.Node {
      var slider = div {
        div {
          div {}
            .class("slider-fill")
          div {
            for tick in ticks.filter({ $0 > min && $0 < max }) {
              span {}
                .class("slider-tick")
                .setAttribute("style", "--slider-tick: \(Self.fraction(tick, min: min, max: max))")
            }
          }
          .class("slider-ticks")
        }
        .class("slider-track")
        div {}
          .class("slider-handle")
      }
      .class(`class`.isEmpty ? "slider-view" : "slider-view \(`class`)")
      .role(.slider)
      .tabindex(disabled ? -1 : 0)
      .setAttribute("aria-orientation", "horizontal")
      .ariaValueMin(min)
      .ariaValueMax(max)
      .ariaValueNow(value)
      .ariaDisabled(disabled)
      .data("step", step)
      .data("page-step", pageStep)
      .data("disabled", disabled)
      .data("dragging", false)
      .setAttribute("style", "--slider-fraction: \(Self.fraction(value, min: min, max: max))")
      if let valueText, !stringIsEmpty(valueText) { slider = slider.setAttribute("aria-valuetext", valueText) }
      if let ariaLabel { slider = slider.ariaLabel(ariaLabel) }

      return slider.style {
        selector("&") {
          position(.relative)
          display(.flex)
          alignItems(.center)
          flexGrow(1)
          minWidth(spacing48)
          // As tall as the large buttons it sits among (user, 2026-10-22),
          // and one size down on a phone as they are.
          height(ButtonView.ButtonSize.large.minSize)
          cursor(.pointer)
          // The track is the slider's own: a touch drag moves the handle, it
          // never scrolls the page.
          CSS.Property("touch-action", "none")
          CSS.Property("user-select", "none")
          CSS.Property("-webkit-user-select", "none")
          outline(borderWidthBase, .solid, borderColorTransparent)
          // Its width is the length the handle travels (`cqi`): the handle
          // and the fill move by transform, so a value drawn every frame
          // lays nothing out.
          CSS.Property("container-type", "inline-size")
        }
        media(maxWidth(maxWidthBreakpointPhoneNarrow)) {
          selector("&") { height(ButtonView.ButtonSize.medium.minSize).important() }
        }
        descendant(".slider-track") {
          position(.relative)
          flexGrow(1)
          height(spacing4)
          borderRadius(borderRadiusPill)
          backgroundColor(backgroundColorBlueSubtle)
          overflow(.hidden)
        }
        descendant(".slider-fill") {
          position(.absolute)
          insetBlockStart(0)
          insetBlockEnd(0)
          insetInlineStart(0)
          insetInlineEnd(0)
          CSS.Property("transform", "scaleX(var(--slider-fraction, 0))")
          CSS.Property("transform-origin", "left center")
          backgroundColor(backgroundColorBlue)
        }
        // Right to left, the fill grows from the right.
        descendant(".slider-fill:dir(rtl)") {
          CSS.Property("transform-origin", "right center")
        }
        descendant(".slider-ticks") {
          position(.absolute)
          inset(0)
          pointerEvents(.none)
        }
        // A tick is a gap cut into the track, the page's surface showing
        // through: one look on the fill and off it.
        descendant(".slider-tick") {
          position(.absolute)
          insetBlockStart(0)
          insetBlockEnd(0)
          CSS.Property("inset-inline-start", "calc(var(--slider-tick, 0) * 100%)")
          width(borderWidthThick)
          marginInlineStart(calc("-1 * \(borderWidthBase.value)"))
          backgroundColor(backgroundColorBase)
        }
        descendant(".slider-handle") {
          position(.absolute)
          insetBlockStart(calc("50% - \(spacing8.value)"))
          insetInlineStart(0)
          CSS.Property("transform", "translateX(calc(var(--slider-fraction, 0) * 100cqi))")
          marginInlineStart(calc("-1 * \(spacing8.value)"))
          width(spacing16)
          height(spacing16)
          boxSizing(.borderBox)
          borderRadius(borderRadiusCircle)
          backgroundColor(backgroundColorBlue)
          border(borderWidthBase, .solid, backgroundColorBlue)
          pointerEvents(.none)
        }
        // Right to left, the handle travels leftward from the right edge.
        descendant(".slider-handle:dir(rtl)") {
          CSS.Property("transform", "translateX(calc(var(--slider-fraction, 0) * -100cqi))")
        }
        // Keyboard focus rings the handle, as every control is ringed.
        selector("&:focus-visible .slider-handle") {
          outline(borderWidthThick, .solid, borderColorBlueFocus)
          outlineOffset(borderWidthBase)
        }
        selector("&[data-disabled='true']") {
          cursor(cursorNotAllowed).important()
        }
        selector("&[data-disabled='true'] .slider-track") {
          backgroundColor(backgroundColorDisabled)
        }
        selector("&[data-disabled='true'] .slider-fill", "&[data-disabled='true'] .slider-handle") {
          backgroundColor(colorDisabled)
          borderColor(colorDisabled)
        }
      }
      .build()
    }
  }
#endif

#if CLIENT
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import WebAPIs
  import WebTypes

  /// Moves every SliderView (see the view) and lets its host move it.
  public enum Slider {
    /// The drag under way: its slider, the pointer it captured, and the
    /// document's listeners that follow it until it is let go.
    nonisolated(unsafe) static var dragged: DOM.Element? = nil
    nonisolated(unsafe) static var draggedPointer = -1
    nonisolated(unsafe) static var moveListener: Int32 = -1
    nonisolated(unsafe) static var upListener: Int32 = -1
    nonisolated(unsafe) static var cancelListener: Int32 = -1
    nonisolated(unsafe) static var blurListener: Int32 = -1
    /// The track's box and direction, read once as the drag begins: a move
    /// reads no layout.
    nonisolated(unsafe) static var dragTrackLeft: Double = 0
    nonisolated(unsafe) static var dragTrackWidth: Double = 0
    nonisolated(unsafe) static var dragRTL = false
    /// The pointer's latest x, drawn at the next frame: one move a frame,
    /// however many the pointer sent.
    nonisolated(unsafe) static var pendingX: Double = 0
    nonisolated(unsafe) static var moveFrame: Int32 = -1

    public static func hydrateIfPresent() {
      guard document.querySelector(".slider-view") != nil else { return }
      hydrate(in: document.body)
    }

    /// The sliders under `root`—a fragment drawn after the page's own
    /// pass—each bound once.
    public static func hydrate(in root: DOM.Element) {
      if root.classList.contains("slider-view") { bind(root) }
      for slider in root.querySelectorAll(".slider-view") { bind(slider) }
    }

    static func attribute(_ slider: DOM.Element, _ name: String, _ fallback: @autoclosure () -> Int) -> Int {
      Int(slider.getAttribute(name) ?? "") ?? fallback()
    }

    /// The slider's value, its least and its greatest.
    public static func value(of slider: DOM.Element) -> Int { attribute(slider, "aria-valuenow", 0) }
    public static func minimum(of slider: DOM.Element) -> Int { attribute(slider, "aria-valuemin", 0) }
    public static func maximum(of slider: DOM.Element) -> Int { attribute(slider, "aria-valuemax", 0) }

    static func isDisabled(_ slider: DOM.Element) -> Bool {
      stringEquals(slider.getAttribute(data("disabled")) ?? "", "true")
    }

    /// Whether the reader is dragging it.
    public static func isDragging(_ slider: DOM.Element) -> Bool {
      stringEquals(slider.getAttribute(data("dragging")) ?? "", "true")
    }

    /// Its value set to `value` (held between its ends) and said as
    /// `valueText` where given; no event—the host moved it. When the numeric
    /// value changes without a replacement `valueText`, removes any obsolete
    /// `aria-valuetext` so assistive technology announces the updated number.
    public static func set(_ slider: DOM.Element, value: Int, valueText: String? = nil) {
      let previous = Self.value(of: slider)
      let low = minimum(of: slider)
      let high = max(low, maximum(of: slider))
      let held = min(max(value, low), high)
      slider.setAttribute("aria-valuenow", intToString(held))
      if let valueText {
        if stringIsEmpty(valueText) {
          slider.removeAttribute("aria-valuetext")
        } else {
          slider.setAttribute("aria-valuetext", valueText)
        }
      } else if held != previous {
        slider.removeAttribute("aria-valuetext")
      }
      let fraction = SliderArithmetic.fraction(held, min: low, max: high)
      slider.style.setProperty("--slider-fraction", doubleToString(fraction))
    }

    /// Its handle and fill drawn at `value` (held between its ends), its
    /// value as said (`aria-valuenow`) left as it was: for a host moving it
    /// every frame (a playing position), which says the value itself less
    /// often with `set`. A transform only: nothing is laid out.
    public static func place(_ slider: DOM.Element, value: Int) {
      let low = minimum(of: slider)
      let high = max(low, maximum(of: slider))
      let held = min(max(value, low), high)
      let fraction = SliderArithmetic.fraction(held, min: low, max: high)
      slider.style.setProperty("--slider-fraction", doubleToString(fraction))
    }

    /// Its ends set to `min` and `max`, its value held between them.
    public static func setRange(_ slider: DOM.Element, min low: Int, max high: Int) {
      slider.setAttribute("aria-valuemin", intToString(low))
      slider.setAttribute("aria-valuemax", intToString(max(low, high)))
      set(slider, value: value(of: slider))
    }

    /// Its ticks: a mark at each of `values` strictly between its ends.
    public static func setTicks(_ slider: DOM.Element, _ values: [Int]) {
      guard let layer = slider.querySelector(".slider-ticks") else { return }
      for tick in layer.querySelectorAll(".slider-tick") {
        tick.remove()
        tick.forgetIfDetached()
      }
      let low = minimum(of: slider)
      let high = maximum(of: slider)
      guard high > low else { return }
      for value in values where value > low && value < high {
        let tick = document.createElement(.span)
        tick.className = "slider-tick"
        tick.style.setProperty("--slider-tick", doubleToString(SliderArithmetic.fraction(value, min: low, max: high)))
        layer.appendChild(tick)
      }
    }

    static func tell(_ slider: DOM.Element, _ type: String) {
      slider.dispatchEvent(CustomEvent(type: type, detail: intToString(value(of: slider))))
    }

    private static func isRTL(_ slider: DOM.Element) -> Bool {
      stringEquals(window.getComputedStyle(slider).getPropertyValue("direction"), "rtl")
    }

    /// The track's box and direction kept for the drag (`dragTrack*`).
    /// Whether it has a width to measure by.
    static func measureTrack(of slider: DOM.Element) -> Bool {
      guard let track = slider.querySelector(".slider-track"), let box = track.getBoundingClientRect(), box.width > 0
      else { return false }
      dragTrackLeft = box.left
      dragTrackWidth = box.width
      dragRTL = isRTL(slider)
      return true
    }

    /// The value under the pointer at `x`, by the track measured as the drag
    /// began: its start edge the least, its end edge the greatest, mirrored
    /// right to left.
    static func value(of slider: DOM.Element, atX x: Double) -> Int? {
      guard dragTrackWidth > 0 else { return nil }
      var fraction = (x - dragTrackLeft) / dragTrackWidth
      if dragRTL { fraction = 1 - fraction }
      let low = minimum(of: slider)
      let high = maximum(of: slider)
      return SliderArithmetic.value(atFraction: fraction, min: low, max: high)
    }

    /// Moved to `value` by the reader: set, and told as an input.
    static func move(_ slider: DOM.Element, to value: Int) {
      guard value != Self.value(of: slider) else { return }
      set(slider, value: value)
      tell(slider, "slider-input")
    }

    /// Cancels an active drag without flushing or committing: cancels any
    /// pending animation frame, releases pointer capture, removes global
    /// listeners, and clears `dragged`.
    static func cancelDrag() {
      if moveFrame >= 0 {
        window.cancelAnimationFrame(moveFrame)
        moveFrame = -1
      }
      let slider = dragged
      dragged = nil
      if moveListener >= 0 { document.removeEventListener(.pointermove, moveListener) }
      if upListener >= 0 { document.removeEventListener(.pointerup, upListener) }
      if cancelListener >= 0 { document.removeEventListener(.pointercancel, cancelListener) }
      if blurListener >= 0 { window.removeEventListener(.blur, blurListener) }
      moveListener = -1
      upListener = -1
      cancelListener = -1
      blurListener = -1
      let pointer = draggedPointer
      draggedPointer = -1
      if let slider {
        if pointer >= 0 { slider.releasePointerCapture(pointer) }
        if slider.isConnected { slider.setAttribute(data("dragging"), "false") }
      }
    }

    /// The pointer's latest place drawn now, a frame's wait cut short.
    static func flushMove() {
      if moveFrame >= 0 {
        window.cancelAnimationFrame(moveFrame)
        moveFrame = -1
      }
      guard let slider = dragged else { return }
      guard slider.isConnected else {
        cancelDrag()
        return
      }
      guard let picked = value(of: slider, atX: pendingX) else { return }
      move(slider, to: picked)
    }

    static func endDrag(commit: Bool) {
      guard let slider = dragged else { return }
      guard slider.isConnected else {
        cancelDrag()
        return
      }
      flushMove()
      guard dragged != nil else { return }
      let stillConnected = slider.isConnected
      cancelDrag()
      if commit && stillConnected { tell(slider, "slider-change") }
    }

    static func bind(_ slider: DOM.Element) {
      guard !stringEquals(slider.getAttribute(data("hydrated")) ?? "", "true") else { return }
      slider.setAttribute(data("hydrated"), "true")
      // A press anywhere on it: the handle there at once, then following
      // the pointer—captured, so it follows wherever the pointer goes—until
      // it is let go. `slider-start` tells the host first, so it can hold
      // what it moves the slider by (a playing position) for the drag.
      _ = slider.addEventListener(.pointerdown) { (event: Event) in
        guard !isDisabled(slider), event.button == 0 else { return }
        event.preventDefault()
        slider.focus()
        endDrag(commit: false)
        guard measureTrack(of: slider) else { return }
        dragged = slider
        draggedPointer = event.pointerId
        if draggedPointer >= 0 { slider.setPointerCapture(draggedPointer) }
        slider.setAttribute(data("dragging"), "true")
        tell(slider, "slider-start")
        guard slider.isConnected else {
          cancelDrag()
          return
        }
        pendingX = event.clientX
        flushMove()
        guard dragged != nil, slider.isConnected else {
          cancelDrag()
          return
        }
        moveListener = document.addEventListener(.pointermove) { (event: Event) in
          guard let active = dragged else { return }
          guard active.isConnected else {
            cancelDrag()
            return
          }
          guard draggedPointer < 0 || event.pointerId == draggedPointer else { return }
          pendingX = event.clientX
          guard moveFrame < 0 else { return }
          moveFrame = window.requestAnimationFrame {
            moveFrame = -1
            flushMove()
          }
        }
        upListener = document.addEventListener(.pointerup) { (event: Event) in
          guard let active = dragged else { return }
          guard active.isConnected else {
            cancelDrag()
            return
          }
          guard draggedPointer < 0 || event.pointerId == draggedPointer else { return }
          pendingX = event.clientX
          endDrag(commit: true)
        }
        cancelListener = document.addEventListener(.pointercancel) { (event: Event) in
          guard let active = dragged else { return }
          guard active.isConnected else {
            cancelDrag()
            return
          }
          guard draggedPointer < 0 || event.pointerId == draggedPointer else { return }
          endDrag(commit: true)
        }
        blurListener = window.addEventListener(.blur) { (_: Event) in endDrag(commit: true) }
      }
      _ = slider.addEventListener(.keydown) { (event: Event) in
        guard !isDisabled(slider) else { return }
        let key = event.key
        let low = minimum(of: slider)
        let high = max(low, maximum(of: slider))
        let step = max(1, attribute(slider, data("step"), 1))
        let page = max(1, attribute(slider, data("page-step"), SliderArithmetic.saturatingMultiply(step, 10)))
        // Right and Up are forward, mirrored right to left for the arrows
        // along the track.
        let rtl = isRTL(slider)
        let now = value(of: slider)
        let next: Int
        if stringEquals(key, "ArrowRight") {
          next = rtl ? SliderArithmetic.saturatingSubtract(now, step) : SliderArithmetic.saturatingAdd(now, step)
        } else if stringEquals(key, "ArrowLeft") {
          next = rtl ? SliderArithmetic.saturatingAdd(now, step) : SliderArithmetic.saturatingSubtract(now, step)
        } else if stringEquals(key, "ArrowUp") {
          next = SliderArithmetic.saturatingAdd(now, step)
        } else if stringEquals(key, "ArrowDown") {
          next = SliderArithmetic.saturatingSubtract(now, step)
        } else if stringEquals(key, "PageUp") {
          next = SliderArithmetic.saturatingAdd(now, page)
        } else if stringEquals(key, "PageDown") {
          next = SliderArithmetic.saturatingSubtract(now, page)
        } else if stringEquals(key, "Home") {
          next = low
        } else if stringEquals(key, "End") {
          next = high
        } else {
          return
        }
        event.preventDefault()
        let held = min(max(next, low), high)
        guard held != now else { return }
        set(slider, value: held)
        tell(slider, "slider-input")
        tell(slider, "slider-change")
      }
    }
  }
#endif
