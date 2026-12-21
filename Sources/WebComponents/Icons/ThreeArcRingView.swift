import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Three equal rounded arcs around the house ring, split at the three vertices
/// of an upright equilateral triangle (0°, 120°, 240°)—the negative-space
/// twin of `ThereforeIconView`, with each visible gap equal to one regular
/// dot diameter (`2 × iconStrokeWidth`, 186.18 in the 1024 box). Static mark
/// for pending (and, in red, failed) global arbitration on a `Tribunal`. Its
/// turning twin is `RotatingThreeArcRingView`.
public struct ThreeArcRingView: HTMLContent {
  let iconSize: CSS.Length
  let `class`: String

  public init(
    size: CSS.Length,
    class: String = ""
  ) {
    self.iconSize = size
    self.class = `class`
  }

  /// Outer edge on the 1024 box, matching `DottedRingView` and `RingIconView`.
  static let radius: Double = 512 - iconStrokeWidth / 2

  /// Three clockwise arcs with round caps; each path gap is `3 × iconStrokeWidth`
  /// (`2 × iconStrokeWidth` visible gap + `2 × iconStrokeWidth / 2` cap extension).
  static let commands: [SVG.Path.Definition.Command] = [
    M(649.55, 67.33),
    A(radius, radius, 0, false, true, 965.87, 615.21),
    M(828.32, 853.46),
    A(radius, radius, 0, false, true, 195.68, 853.46),
    M(58.13, 615.21),
    A(radius, radius, 0, false, true, 374.45, 67.33),
  ]

  public func build() -> DOM.Node {
    svg {
      path()
        .d(Self.commands)
        .fill(.none)
        .stroke(.currentColor)
        .strokeWidth(iconStrokeWidth)
        .strokeLinecap(.round)
    }
    .class(
      stringIsEmpty(`class`) ? "three-arc-ring-view" : "three-arc-ring-view \(`class`)"
    )
    .style { height(iconSize) }
    .viewBox(0, 0, 1024, 1024)
    .xmlns("http://www.w3.org/2000/svg")
  }
}

#if CLIENT
  import WebAPIs

  public enum ThreeArcRingFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = ThreeArcRingView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
