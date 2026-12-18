pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.config

Shape {
  id: root

  required property rect bounds
  required property string radii
  required property real power
  required property bool animateRounding
  required property color fill
  required property color outline
  required property color scrim

  property vector4d cornerRadii: {
    const corners = radii.trim().split(/\s+/).map(Number);
    const topLeft = corners[0] || 0;
    const topRight = corners[1] ?? topLeft;
    return Qt.vector4d(topLeft, topRight, corners[2] ?? topLeft, corners[3] ?? topRight);
  }

  Behavior on cornerRadii {
    enabled: root.animateRounding
    PropertyAnimation {
      duration: Config.appearance.anim.durations.expressiveEffect
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Config.appearance.anim.curves.expressiveEffect
    }
  }

  // Sample one quarter of Hyprland's superellipse and reuse it for all four corners.
  readonly property var quarter: {
    const points = [Qt.point(1, 0)];
    const exponent = 2 / Math.max(1, power);
    for (let i = 1; i < 16; ++i) {
      const angle = i * Math.PI / 32;
      points.push(Qt.point(Math.pow(Math.cos(angle), exponent), Math.pow(Math.sin(angle), exponent)));
    }
    points.push(Qt.point(0, 1));
    return points;
  }

  readonly property var contour: {
    const { x, y, width, height } = bounds;
    if (width <= 0 || height <= 0)
      return [];

    const points = [];
    function corner(left, top, radius, flipX, flipY) {
      const r = Math.min(Math.max(0, radius || 0), width / 2, height / 2);
      if (!r) {
        points.push(Qt.point(left, top));
        return;
      }
      for (let i = 0; i < quarter.length; ++i) {
        const p = quarter[flipX === flipY ? i : quarter.length - 1 - i];
        points.push(Qt.point(left + flipX * r * (1 - p.x), top + flipY * r * (1 - p.y)));
      }
    }
    corner(x, y, cornerRadii.x, 1, 1);
    corner(x + width, y, cornerRadii.y, -1, 1);
    corner(x + width, y + height, cornerRadii.z, -1, -1);
    corner(x, y + height, cornerRadii.w, 1, -1);
    points.push(points[0]);
    return points;
  }

  preferredRendererType: Shape.CurveRenderer

  ShapePath {
    strokeWidth: -1
    fillColor: root.scrim
    fillRule: ShapePath.OddEvenFill
    PathRectangle { width: root.width; height: root.height }
    PathPolyline { path: root.contour }
  }

  ShapePath {
    strokeWidth: 2
    strokeColor: root.outline
    fillColor: root.fill
    joinStyle: ShapePath.RoundJoin
    PathPolyline { path: root.contour }
  }
}
