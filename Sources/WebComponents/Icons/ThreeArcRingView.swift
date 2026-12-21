import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Three equal sharp arcs around the house ring, centered at 0°, 120°, and
/// 240° (top arc crowning 12 o'clock) with 50% positive / 50% negative balance
/// (60° arc, 60° gap, butt caps). Static mark for pending (and, in red, failed)
/// global arbitration on a `Tribunal`. Its turning twin is
/// `RotatingThreeArcRingView`.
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

  /// Three clockwise 60° arcs separated by 60° gaps, with sharp butt caps.
  static let commands: [SVG.Path.Definition.Command] = [
    M(279.27, 108.9),
    A(radius, radius, 0, false, true, 744.73, 108.9),
    M(977.45, 512),
    A(radius, radius, 0, false, true, 744.73, 915.1),
    M(279.27, 915.1),
    A(radius, radius, 0, false, true, 46.55, 512),
  ]

  public func build() -> DOM.Node {
    svg {
      path()
        .d(Self.commands)
        .fill(.none)
        .stroke(.currentColor)
        .strokeWidth(iconStrokeWidth)
        .strokeLinecap(.butt)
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
