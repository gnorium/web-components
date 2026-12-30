#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `user-round-pen` (ISC; THIRD_PARTY_NOTICES.md): Edit Profile,
  /// matching `UserRoundIconView`'s profile family. Carried flat into the
  /// 1024-wide tight box with butt caps and miter joins.
  public struct UserRoundPenIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(
      size: CSS.Length,
      class: String = ""
    ) {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        circle().cx(418.91).cy(279.27).r(232.72)
        path().d(M(46.55, 884.36), A(372.36, 372.36, 0, false, true, 550.21, 535.88))
        path().d(
          M(948.48, 680.78), A(46.55, 46.55, 0, false, false, 808.67, 540.95), L(622.03, 727.69),
          A(93.09, 93.09, 0, false, false, 598.48, 767.44), L(559.52, 901.02),
          A(23.27, 23.27, 0, false, false, 588.38, 929.88), L(721.96, 890.92),
          A(93.09, 93.09, 0, false, false, 761.71, 867.37), Z())
      }
      .class(stringIsEmpty(`class`) ? "user-round-pen-icon-view" : "user-round-pen-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 978)
      .xmlns("http://www.w3.org/2000/svg")
      .fill(.none)
      .stroke(.currentColor)
      .strokeWidth(93.09)
      .strokeLinecap(.butt)
      .strokeLinejoin(.miter)
      .ariaHidden(true)
      .build()
    }
  }
#endif
