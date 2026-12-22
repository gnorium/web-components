import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Turning twin of `SpokedRingView`: neutral global loading spinner and running
/// global arbitration on a `Tribunal`. Draws the 120° sector (5 spokes at 0°,
/// 30°, 60°, 90°, 120°, `r = 256 → 512`, `iconStrokeWidth`, sharp butt caps) in
/// uniform blue, matching every other process sector in the family.
public struct RotatingSpokedRingSectorView: HTMLContent {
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
        .d(SpokedRingView.sectorCommands)
        .class("rotating-spoked-ring-sector-shape")
        .fill(.none)
        .stroke(.currentColor)
        .strokeWidth(iconStrokeWidth)
        .strokeLinecap(.butt)
    }
    .class(
      stringIsEmpty(`class`)
        ? "rotating-spoked-ring-sector-view" : "rotating-spoked-ring-sector-view \(`class`)"
    )
    // 3-unit margin around the 1024 box keeps the exact center (512, 512)
    // while preventing 514.11-radius butt-cap corners from clipping mid-spin.
    .viewBox(-3, -3, 1030, 1030)
    .xmlns("http://www.w3.org/2000/svg")
    .role("progressbar")
    .ariaHidden(ariaHidden)
    .ariaLabel(ariaHidden ? nil : ariaLabel)
    .style {
      width(size)
      height(size)
      selector("&") { display(.inlineBlock); flexShrink(0); color(colorBlue) }
      child(".rotating-spoked-ring-sector-shape") {
        transformOrigin(perc(50), perc(50))
        animation("rotating-spoked-ring-sector-spin", animationDurationFast, animationTimingFunctionBase, .infinite)
        media(prefersReducedMotion(.reduce)) { animation("none") }
      }
      selector("[data-replay-paused='true'] & > .rotating-spoked-ring-sector-shape") { animationPlayState(.paused) }
      keyframes("rotating-spoked-ring-sector-spin") {
        from { transform(rotate(deg(0))) }
        to { transform(rotate(deg(360))) }
      }
    }
  }
}

#if CLIENT
  import WebAPIs

  public enum RotatingSpokedRingSectorFactory {
    public static func createElement(
      size: CSS.Length = sizeIconSmall,
      ariaHidden: Bool = true,
      class: String = ""
    ) -> DOM.Element {
      StyleSheetLoader.ensure("rotating-spoked-ring-sector-view")
      return renderDetachedElement(RotatingSpokedRingSectorView(
        size: size, ariaHidden: ariaHidden, class: `class`
      ).render(), in: .span)
    }
  }
#endif
