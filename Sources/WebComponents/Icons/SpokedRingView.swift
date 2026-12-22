import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Twelve equal radial spokes around the house ring (`r = 256 → 512`, matching
/// `RingedDiscIconView`'s inner disc to outer edge, `iconStrokeWidth`, sharp
/// butt caps). Static mark for pending, settled, and (in red) failed global
/// arbitration on a `Tribunal`. Its turning twin is
/// `RotatingSpokedRingSectorView`.
public struct SpokedRingView: HTMLContent {
  let iconSize: CSS.Length
  let `class`: String

  public init(
    size: CSS.Length,
    class: String = ""
  ) {
    self.iconSize = size
    self.class = `class`
  }

  /// Inner radius matches `RingedDiscIconView`'s core disc; outer radius is
  /// tight to the 1024 box (spoke length = 256).
  static let innerRadius: Double = 256
  static let outerRadius: Double = 512
  private static let halfIn: Double = 128
  private static let halfOut: Double = 256
  private static let root3In: Double = 256 * 0.8660254037844386
  private static let root3Out: Double = 512 * 0.8660254037844386

  /// Five spokes across the clockwise 120° sector from 12 o'clock (0°, 30°,
  /// 60°, 90°, 120°), paralleling `RotatingDottedRingSectorView`'s 5 dots.
  static let sectorCommands: [SVG.Path.Definition.Command] = [
    // 0°
    M(512, 512 - innerRadius), L(512, 512 - outerRadius),
    // 30°
    M(512 + halfIn, 512 - root3In), L(512 + halfOut, 512 - root3Out),
    // 60°
    M(512 + root3In, 512 - halfIn), L(512 + root3Out, 512 - halfOut),
    // 90°
    M(512 + innerRadius, 512), L(512 + outerRadius, 512),
    // 120°
    M(512 + root3In, 512 + halfIn), L(512 + root3Out, 512 + halfOut),
  ]

  /// All twelve spokes every 30° around the full 360° ring.
  static let commands: [SVG.Path.Definition.Command] = sectorCommands + [
    // 150°
    M(512 + halfIn, 512 + root3In), L(512 + halfOut, 512 + root3Out),
    // 180°
    M(512, 512 + innerRadius), L(512, 512 + outerRadius),
    // 210°
    M(512 - halfIn, 512 + root3In), L(512 - halfOut, 512 + root3Out),
    // 240°
    M(512 - root3In, 512 + halfIn), L(512 - root3Out, 512 + halfOut),
    // 270°
    M(512 - innerRadius, 512), L(512 - outerRadius, 512),
    // 300°
    M(512 - root3In, 512 - halfIn), L(512 - root3Out, 512 - halfOut),
    // 330°
    M(512 - halfIn, 512 - root3In), L(512 - halfOut, 512 - root3Out),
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
      stringIsEmpty(`class`) ? "spoked-ring-view" : "spoked-ring-view \(`class`)"
    )
    .style { height(iconSize) }
    .viewBox(0, 0, 1024, 1024)
    .xmlns("http://www.w3.org/2000/svg")
  }
}

#if CLIENT
  import WebAPIs

  public enum SpokedRingFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = SpokedRingView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
