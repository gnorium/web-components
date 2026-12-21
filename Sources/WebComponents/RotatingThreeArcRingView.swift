import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Turning twin of `ThreeArcRingView`: neutral global loading spinner and
/// running global arbitration on a `Tribunal`. Drawn on the exact same circle
/// and 0°/120°/240° 40°/80° arcs.
public struct RotatingThreeArcRingView: HTMLContent {
  let size: CSS.Length
  let ariaHidden: Bool
  let ariaLabel: String
  let `class`: String

  public init(
    size: CSS.Length = sizeIconSmall,
    ariaHidden: Bool = false,
    ariaLabel: String = "Loading",
    class: String = ""
  ) {
    self.size = size
    self.ariaHidden = ariaHidden
    self.ariaLabel = ariaLabel
    self.class = `class`
  }

  public func build() -> DOM.Node {
    svg {
      path()
        .d(ThreeArcRingView.commands)
        .class("rotating-three-arc-ring-shape")
        .fill(.none)
        .stroke(.currentColor)
        .strokeWidth(iconStrokeWidth)
        .strokeLinecap(.butt)
    }
    .class(
      stringIsEmpty(`class`)
        ? "rotating-three-arc-ring-view" : "rotating-three-arc-ring-view \(`class`)"
    )
    .viewBox(0, 0, 1024, 1024)
    .xmlns("http://www.w3.org/2000/svg")
    .role("progressbar")
    .ariaHidden(ariaHidden)
    .ariaLabel(ariaHidden ? nil : ariaLabel)
    .style {
      width(size)
      height(size)
      selector("&") { display(.inlineBlock); flexShrink(0); color(colorBlue) }
      child(".rotating-three-arc-ring-shape") {
        transformOrigin(perc(50), perc(50))
        animation("rotating-three-arc-ring-spin", animationDurationFast, animationTimingFunctionBase, .infinite)
        media(prefersReducedMotion(.reduce)) { animation("none") }
      }
      selector("[data-replay-paused='true'] & > .rotating-three-arc-ring-shape") { animationPlayState(.paused) }
      keyframes("rotating-three-arc-ring-spin") {
        from { transform(rotate(deg(0))) }
        to { transform(rotate(deg(360))) }
      }
    }
  }
}

#if CLIENT
  import WebAPIs

  public enum RotatingThreeArcRingFactory {
    public static func createElement(
      size: CSS.Length = sizeIconSmall,
      ariaHidden: Bool = true,
      class: String = ""
    ) -> DOM.Element {
      StyleSheetLoader.ensure("rotating-three-arc-ring-view")
      return renderDetachedElement(RotatingThreeArcRingView(
        size: size, ariaHidden: ariaHidden, class: `class`
      ).render(), in: .span)
    }
  }
#endif
