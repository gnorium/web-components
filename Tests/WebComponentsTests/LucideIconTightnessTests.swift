import CSSBuilder
import DOMBuilder
import Foundation
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

/// The Lucide icon ports are tight: each viewBox is its stroked
/// glyph's own bounding box, measured here from the drawn geometry (paths
/// and circles, arcs sampled), not from the bounds the view declares.
final class LucideIconTightnessTests: XCTestCase {
  private struct Bounds {
    var minX = Double.infinity, minY = Double.infinity
    var maxX = -Double.infinity, maxY = -Double.infinity
    mutating func add(_ x: Double, _ y: Double) {
      minX = min(minX, x); minY = min(minY, y)
      maxX = max(maxX, x); maxY = max(maxY, y)
    }
  }

  private struct Point {
    let x: Double
    let y: Double
  }

  private struct Segment {
    let start: Point
    let startTangent: Point
    let end: Point
    let endTangent: Point
  }

  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func numbers(_ text: String) -> [Double] {
    let regex = try! NSRegularExpression(pattern: #"-?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?"#)
    let range = NSRange(text.startIndex..., in: text)
    return regex.matches(in: text, range: range).map { Double(text[Range($0.range, in: text)!])! }
  }

  private func unit(_ dx: Double, _ dy: Double) -> Point? {
    let length = hypot(dx, dy)
    guard length > 1e-12 else { return nil }
    return Point(x: dx / length, y: dy / length)
  }

  private func addRibbonPoint(_ p: Point, tangent t: Point, half: Double, to bounds: inout Bounds) {
    let nx = -t.y, ny = t.x
    bounds.add(p.x + half * nx, p.y + half * ny)
    bounds.add(p.x - half * nx, p.y - half * ny)
  }

  private func addMiter(
    at vertex: Point, in t1: Point, out t2: Point, half: Double, miterLimit: Double, to bounds: inout Bounds
  ) {
    let cross = t1.x * t2.y - t1.y * t2.x
    let dot = t1.x * t2.x + t1.y * t2.y
    guard abs(cross) > 1e-9 else { return }
    let sinHalf = max(0.0, (1.0 + dot) / 2.0).squareRoot()
    guard sinHalf > 1e-9, 1.0 / sinHalf <= miterLimit else { return }
    let sign = cross > 0 ? -1.0 : 1.0
    let n1x = -t1.y, n1y = t1.x
    let n2x = -t2.y, n2y = t2.x
    let denom = 1.0 + dot
    bounds.add(
      vertex.x + half * sign * (n1x + n2x) / denom,
      vertex.y + half * sign * (n1y + n2y) / denom)
  }

  private func addLine(
    from a: Point, to b: Point, half: Double, subpath: inout [Segment], to bounds: inout Bounds
  ) {
    guard let t = unit(b.x - a.x, b.y - a.y) else { return }
    addRibbonPoint(a, tangent: t, half: half, to: &bounds)
    addRibbonPoint(b, tangent: t, half: half, to: &bounds)
    subpath.append(Segment(start: a, startTangent: t, end: b, endTangent: t))
  }

  private func finishSubpath(
    _ subpath: inout [Segment], closed: Bool, half: Double, miterLimit: Double, to bounds: inout Bounds
  ) {
    guard !subpath.isEmpty else { return }
    for i in 0..<(subpath.count - 1) {
      addMiter(
        at: subpath[i].end, in: subpath[i].endTangent, out: subpath[i + 1].startTangent,
        half: half, miterLimit: miterLimit, to: &bounds)
    }
    if closed, let last = subpath.last, let first = subpath.first {
      addMiter(
        at: last.end, in: last.endTangent, out: first.startTangent,
        half: half, miterLimit: miterLimit, to: &bounds)
    }
    subpath.removeAll()
  }

  private func evaluateBezier(_ control: [Point], at t: Double) -> Point {
    var level = control
    while level.count > 1 {
      level = (0..<(level.count - 1)).map { j in
        Point(
          x: level[j].x + (level[j + 1].x - level[j].x) * t,
          y: level[j].y + (level[j + 1].y - level[j].y) * t)
      }
    }
    return level[0]
  }

  /// Adds the stroked ink envelope of an SVG path under butt caps and miter joins.
  private func addPath(_ d: String, half: Double, miterLimit: Double, to bounds: inout Bounds) {
    let regex = try! NSRegularExpression(pattern: #"[MmLlHhVvAaCcQqZz][^MmLlHhVvAaCcQqZz]*"#)
    var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0
    var subpath: [Segment] = []
    for match in regex.matches(in: d, range: NSRange(d.startIndex..., in: d)) {
      let segment = String(d[Range(match.range, in: d)!])
      let command = segment.first!
      let args = numbers(String(segment.dropFirst()))
      let relative = command.isLowercase
      switch command.uppercased() {
      case "M":
        var i = 0
        while i + 1 < args.count {
          let next = Point(x: (relative ? x : 0) + args[i], y: (relative ? y : 0) + args[i + 1])
          if i == 0 {
            finishSubpath(&subpath, closed: false, half: half, miterLimit: miterLimit, to: &bounds)
            startX = next.x; startY = next.y
          } else {
            addLine(from: Point(x: x, y: y), to: next, half: half, subpath: &subpath, to: &bounds)
          }
          x = next.x; y = next.y; i += 2
        }
      case "L":
        var i = 0
        while i + 1 < args.count {
          let next = Point(x: (relative ? x : 0) + args[i], y: (relative ? y : 0) + args[i + 1])
          addLine(from: Point(x: x, y: y), to: next, half: half, subpath: &subpath, to: &bounds)
          x = next.x; y = next.y; i += 2
        }
      case "H":
        for value in args {
          let nextX = (relative ? x : 0) + value
          addLine(from: Point(x: x, y: y), to: Point(x: nextX, y: y), half: half, subpath: &subpath, to: &bounds)
          x = nextX
        }
      case "V":
        for value in args {
          let nextY = (relative ? y : 0) + value
          addLine(from: Point(x: x, y: y), to: Point(x: x, y: nextY), half: half, subpath: &subpath, to: &bounds)
          y = nextY
        }
      case "A":
        var i = 0
        while i + 6 < args.count {
          let r = args[i], large = args[i + 3] != 0, sweep = args[i + 4] != 0
          let endX = (relative ? x : 0) + args[i + 5], endY = (relative ? y : 0) + args[i + 6]
          if let seg = addArc(
            from: Point(x: x, y: y), to: Point(x: endX, y: endY), radius: r, large: large, sweep: sweep,
            half: half, to: &bounds)
          {
            subpath.append(seg)
          }
          x = endX; y = endY; i += 7
        }
      case "C", "Q":
        let order = command.uppercased() == "C" ? 6 : 4
        var i = 0
        while i + order - 1 < args.count {
          let base = Point(x: relative ? x : 0, y: relative ? y : 0)
          var points = [Point(x: x, y: y)]
          for k in stride(from: 0, to: order, by: 2) {
            points.append(Point(x: base.x + args[i + k], y: base.y + args[i + k + 1]))
          }
          let degree = points.count - 1
          let deriv = (0..<degree).map { j in
            Point(
              x: Double(degree) * (points[j + 1].x - points[j].x),
              y: Double(degree) * (points[j + 1].y - points[j].y))
          }
          for step in 0...512 {
            let t = Double(step) / 512
            let p = evaluateBezier(points, at: t)
            let d = evaluateBezier(deriv, at: min(1 - 1e-6, max(1e-6, t)))
            if let tangent = unit(d.x, d.y) {
              addRibbonPoint(p, tangent: tangent, half: half, to: &bounds)
            }
          }
          let d0 = evaluateBezier(deriv, at: 1e-6)
          let d1 = evaluateBezier(deriv, at: 1 - 1e-6)
          if let t0 = unit(d0.x, d0.y), let t1 = unit(d1.x, d1.y) {
            subpath.append(Segment(start: points[0], startTangent: t0, end: points[degree], endTangent: t1))
          }
          x = points[degree].x; y = points[degree].y; i += order
        }
      case "Z":
        if hypot(startX - x, startY - y) > 1e-6 {
          addLine(from: Point(x: x, y: y), to: Point(x: startX, y: startY), half: half, subpath: &subpath, to: &bounds)
        }
        x = startX; y = startY
        finishSubpath(&subpath, closed: true, half: half, miterLimit: miterLimit, to: &bounds)
      default:
        XCTFail("Unexpected path command \(command) in \(d)")
      }
    }
    finishSubpath(&subpath, closed: false, half: half, miterLimit: miterLimit, to: &bounds)
  }

  /// A circular arc (rx = ry, no rotation), stroked along its radial sweep.
  private func addArc(
    from start: Point, to end: Point, radius: Double, large: Bool, sweep: Bool, half: Double,
    to bounds: inout Bounds
  ) -> Segment? {
    let dx = end.x - start.x, dy = end.y - start.y
    let chord = hypot(dx, dy)
    guard chord > 1e-9 else { return nil }
    // SVG scales a radius too small for the chord up to half the chord.
    let radius = max(radius, chord / 2)
    let h = max(0, radius * radius - chord * chord / 4).squareRoot()
    let midX = (start.x + end.x) / 2, midY = (start.y + end.y) / 2
    for sign in [1.0, -1.0] {
      let cx = midX - sign * dy / chord * h, cy = midY + sign * dx / chord * h
      let a1 = atan2(start.y - cy, start.x - cx)
      var delta = atan2(end.y - cy, end.x - cx) - a1
      if sweep { while delta < 0 { delta += 2 * .pi } } else { while delta > 0 { delta -= 2 * .pi } }
      if h < 1e-9 || (abs(delta) > .pi) == large {
        let dir = delta >= 0 ? 1.0 : -1.0
        for step in 0...512 {
          let angle = a1 + delta * Double(step) / 512
          let c = cos(angle), s = sin(angle)
          bounds.add(cx + (radius + half) * c, cy + (radius + half) * s)
          bounds.add(cx + (radius - half) * c, cy + (radius - half) * s)
        }
        let t0 = Point(x: -sin(a1) * dir, y: cos(a1) * dir)
        let a2 = a1 + delta
        let t1 = Point(x: -sin(a2) * dir, y: cos(a2) * dir)
        return Segment(start: start, startTangent: t0, end: end, endTangent: t1)
      }
    }
    XCTFail("No arc center found")
    return nil
  }

  func testIconPortsAreTightToTheirStrokedGlyph() throws {
    let icons: [(String, DOM.Node)] = [
      ("Plus", PlusIconView(size: px(22)).build()),
      ("ArchiveRestore", ArchiveRestoreIconView(size: px(22)).build()),
      ("ArrowDown", ArrowDownIconView(size: px(22)).build()),
      ("ArrowRight", ArrowRightIconView(size: px(22)).build()),
      ("ArrowLeft", ArrowLeftIconView(size: px(22)).build()),
      ("ArrowUp", ArrowUpIconView(size: px(22)).build()),
      ("FileText", FileTextIconView(size: px(22)).build()),
      ("BookA", BookAIconView(size: px(22)).build()),
      ("BookText", BookTextIconView(size: px(22)).build()),
      ("Brain", BrainIconView(size: px(22)).build()),
      ("ChartNoAxesCombined", ChartNoAxesCombinedIconView(size: px(22)).build()),
      ("CPU", CPUIconView(size: px(22)).build()),
      ("FileDiff", FileDiffIconView(size: px(22)).build()),
      ("LayoutDashboard", LayoutDashboardIconView(size: px(22)).build()),
      ("Radar", RadarIconView(size: px(22)).build()),
      ("Route", RouteIconView(size: px(22)).build()),
      ("Ruler", RulerIconView(size: px(22)).build()),
      ("SquareDot", SquareDotIconView(size: px(22)).build()),
      ("SquareSquare", SquareSquareIconView(size: px(22)).build()),
      ("FilePlus", FilePlusIconView(size: px(22)).build()),
      ("FileStack", FileStackIconView(size: px(22)).build()),
      ("Ban", BanIconView(size: px(22)).build()),
      ("Book", BookIconView(size: px(22)).build()),
      ("Bookmark", BookmarkIconView(size: px(22)).build()),
      ("BookmarkCheck", BookmarkCheckIconView(size: px(22)).build()),
      ("Braces", BracesIconView(size: px(22)).build()),
      ("Calendar", CalendarIconView(size: px(22)).build()),
      ("Check", CheckIconView(size: px(22)).build()),
      ("CheckCheck", CheckCheckIconView(size: px(22)).build()),
      ("CircleCheck", CircleCheckIconView(size: px(22)).build()),
      ("CircleX", CircleXIconView(size: px(22)).build()),
      ("Clock", ClockIconView(size: px(22)).build()),
      ("CodeXML", CodeXMLIconView(size: px(22)).build()),
      ("ChevronUp", ChevronUpIconView(size: px(22)).build()),
      ("SlidersVertical", SlidersVerticalIconView(size: px(22)).build()),
      ("Contrast", ContrastIconView(size: px(22)).build()),
      ("Copy", CopyIconView(size: px(22)).build()),
      ("Delete", DeleteIconView(size: px(22)).build()),
      ("Diff", DiffIconView(size: px(22)).build()),
      ("ChevronDown", ChevronDownIconView(size: px(22)).build()),
      ("Download", DownloadIconView(size: px(22)).build()),
      ("GripVertical", GripVerticalIconView(size: px(22)).build()),
      ("Pencil", PencilIconView(size: px(22)).build()),
      ("Ellipsis", EllipsisIconView(size: px(22)).build()),
      ("FaceSlightlySmilingPlus", FaceSlightlySmilingPlusIconView(size: px(22)).build()),
      ("Feather", FeatherIconView(size: px(22)).build()),
      ("Lightbulb", LightbulbIconView(size: px(22)).build()),
      ("Flag", FlagIconView(size: px(22)).build()),
      ("Gavel", GavelIconView(size: px(22)).build()),
      ("Globe", GlobeIconView(size: px(22)).build()),
      ("Heart", HeartIconView(size: px(22)).build()),
      ("CircleQuestionMark", CircleQuestionMarkIconView(size: px(22)).build()),
      ("MessageCircleQuestionMark", MessageCircleQuestionMarkIconView(size: px(22)).build()),
      ("Anchor", AnchorIconView(size: px(22)).build()),
      ("MessageCircleUndo2", MessageCircleUndo2IconView(size: px(22)).build()),
      ("MessageCircleX", MessageCircleXIconView(size: px(22)).build()),
      ("History", HistoryIconView(size: px(22)).build()),
      ("House", HouseIconView(size: px(22)).build()),
      ("Image", ImageIconView(size: px(22)).build()),
      ("Inbox", InboxIconView(size: px(22)).build()),
      ("Info", InfoIconView(size: px(22)).build()),
      ("Integral", IntegralIconView(size: px(22)).build()),
      ("Key", KeyIconView(size: px(22)).build()),
      ("Languages", LanguagesIconView(size: px(22)).build()),
      ("Layers", LayersIconView(size: px(22)).build()),
      ("Link", LinkIconView(size: px(22)).build()),
      ("ExternalLink", ExternalLinkIconView(size: px(22)).build()),
      ("List", ListIconView(size: px(22)).build()),
      ("Lock", LockIconView(size: px(22)).build()),
      ("LogIn", LogInIconView(size: px(22)).build()),
      ("LogOut", LogOutIconView(size: px(22)).build()),
      ("Markdown", MarkdownIconView(size: px(22)).build()),
      ("Maximize", MaximizeIconView(size: px(22)).build()),
      ("Menu", MenuIconView(size: px(22)).build()),
      ("Merge", MergeIconView(size: px(22)).build()),
      ("MessageSquare", MessageSquareIconView(size: px(22)).build()),
      ("Minimize", MinimizeIconView(size: px(22)).build()),
      ("Moon", MoonIconView(size: px(22)).build()),
      ("ChevronFirst", ChevronFirstIconView(size: px(22)).build()),
      ("ChevronLast", ChevronLastIconView(size: px(22)).build()),
      ("SquareArrowOutUpRight", SquareArrowOutUpRightIconView(size: px(22)).build()),
      ("ChevronRight", ChevronRightIconView(size: px(22)).build()),
      ("OctagonAlert", OctagonAlertIconView(size: px(22)).build()),
      ("PanelTop", PanelTopIconView(size: px(22)).build()),
      ("PanelLeft", PanelLeftIconView(size: px(22)).build()),
      ("Pause", PauseIconView(size: px(22)).build()),
      ("Play", PlayIconView(size: px(22)).build()),
      ("ChevronLeft", ChevronLeftIconView(size: px(22)).build()),
      ("Quote", QuoteIconView(size: px(22)).build()),
      ("RefreshClockwise", RefreshClockwiseIconView(size: px(22)).build()),
      ("RefreshClockwiseOff", RefreshClockwiseOffIconView(size: px(22)).build()),
      ("RotateClockwise", RotateClockwiseIconView(size: px(22)).build()),
      ("RotateCounterclockwise", RotateCounterclockwiseIconView(size: px(22)).build()),
      ("Save", SaveIconView(size: px(22)).build()),
      ("ScrollText", ScrollTextIconView(size: px(22)).build()),
      ("Search", SearchIconView(size: px(22)).build()),
      ("Send", SendIconView(size: px(22)).build()),
      ("Settings", SettingsIconView(size: px(22)).build()),
      ("Forward", ForwardIconView(size: px(22)).build()),
      ("Square", SquareIconView(size: px(22)).build()),
      ("Stamp", StampIconView(size: px(22)).build()),
      ("StepForward", StepForwardIconView(size: px(22)).build()),
      ("Minus", MinusIconView(size: px(22)).build()),
      ("Sun", SunIconView(size: px(22)).build()),
      ("ArrowLeftRight", ArrowLeftRightIconView(size: px(22)).build()),
      ("TextWrap", TextWrapIconView(size: px(22)).build()),
      ("ThumbsDown", ThumbsDownIconView(size: px(22)).build()),
      ("ThumbsUp", ThumbsUpIconView(size: px(22)).build()),
      ("Trash2", Trash2IconView(size: px(22)).build()),
      ("TriangleAlert", TriangleAlertIconView(size: px(22)).build()),
      ("Undo2", Undo2IconView(size: px(22)).build()),
      ("Unlink", UnlinkIconView(size: px(22)).build()),
      ("Upload", UploadIconView(size: px(22)).build()),
      ("UserRound", UserRoundIconView(size: px(22)).build()),
      ("UserPlus", UserPlusIconView(size: px(22)).build()),
      ("LayoutList", LayoutListIconView(size: px(22)).build()),
      ("Volume2", Volume2IconView(size: px(22)).build()),
      ("X", XIconView(size: px(22)).build()),
    ]
    for (name, node) in icons {
      let svg = try XCTUnwrap(node as? DOM.Element, name)
      let box = numbers(try XCTUnwrap(attribute("viewBox", in: svg), name))
      XCTAssertEqual(box.count, 4, name)
      XCTAssertEqual(box[0], 0, name)
      XCTAssertEqual(box[1], 0, name)
      XCTAssertEqual(max(box[2], box[3]), 1024, accuracy: 0.01, "\(name): the long edge is 1024")
      // The size token sits on the long edge (height when square), in CSS;
      // none in attributes.
      let style = try XCTUnwrap(attribute("style", in: svg), name)
      XCTAssertEqual(style, box[2] > box[3] ? "width: 22px;" : "height: 22px;", name)
      XCTAssertNil(attribute("width", in: svg), name)
      XCTAssertNil(attribute("height", in: svg), name)
      XCTAssertEqual(attribute("stroke-linecap", in: svg), "butt", name)
      XCTAssertEqual(attribute("stroke-linejoin", in: svg), "miter", name)

      // The shapes in the box's own units, under no transform, the house
      // stroke on the svg as written (user, 2026-10-26).
      let stroke = try XCTUnwrap(Double(try XCTUnwrap(attribute("stroke-width", in: svg), name)), name)
      XCTAssertEqual(stroke, iconStrokeWidth, accuracy: 0.01, "\(name): the house stroke")
      let half = stroke / 2
      let miterLimit = attribute("stroke-miterlimit", in: svg).flatMap(Double.init) ?? 4.0

      var glyph = Bounds()
      for case let part as DOM.Element in svg.children {
        XCTAssertNil(attribute("transform", in: part), "\(name): no transform")
        switch part.tag {
        case "path":
          addPath(
            try XCTUnwrap(attribute("d", in: part), name), half: half, miterLimit: miterLimit, to: &glyph)
        case "rect":
          // `x`, `y`, `width`, `height` may carry a px unit.
          let value = { (key: String) in self.numbers(self.attribute(key, in: part) ?? "")[0] }
          let rx = value("x"), ry = value("y")
          glyph.add(rx - half, ry - half)
          glyph.add(rx + value("width") + half, ry + value("height") + half)
        case "ellipse":
          let cx = Double(attribute("cx", in: part)!)!, cy = Double(attribute("cy", in: part)!)!
          let rx = numbers(attribute("rx", in: part)!)[0], ry = numbers(attribute("ry", in: part)!)[0]
          glyph.add(cx - rx - half, cy - ry - half)
          glyph.add(cx + rx + half, cy + ry + half)
        case "circle":
          let cx = Double(attribute("cx", in: part)!)!, cy = Double(attribute("cy", in: part)!)!
          let r = Double(attribute("r", in: part)!)!
          glyph.add(cx - r - half, cy - r - half)
          glyph.add(cx + r + half, cy + r + half)
        default:
          XCTFail("\(name): unexpected \(part.tag)")
        }
      }
      // Butt caps stop flush at endpoints and miter joins extend to their outer
      // vertex: the stroked glyph touches all four sides within 1 grid unit
      // (covering integer-rounded short viewBox edges on the 1024 grid).
      let tolerance = 1.0
      XCTAssertEqual(glyph.minX, 0, accuracy: tolerance, "\(name): left margin")
      XCTAssertEqual(glyph.minY, 0, accuracy: tolerance, "\(name): top margin")
      XCTAssertEqual(glyph.maxX, box[2], accuracy: tolerance, "\(name): right margin")
      XCTAssertEqual(glyph.maxY, box[3], accuracy: tolerance, "\(name): bottom margin")
    }
  }
}
