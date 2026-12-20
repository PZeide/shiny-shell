pragma ComponentBehavior: Bound

import QtQuick
import qs.components
import qs.components.controls
import qs.config
import "DisplayLayout.js" as Display

ShinyRectangle {
  id: root

  required property var outputs
  required property string selected
  signal picked(name: string)
  signal moved(name: string, px: int, py: int)
  readonly property var desktops: outputs.filter(o => !o.disabled && !o.mirror)
  readonly property string connectors: JSON.stringify(desktops.map(o => o.name).sort())
  property rect home: Qt.rect(0, 0, 1920, 1080)
  property point pan: Qt.point(0, 0)
  readonly property real ratio: Math.max(0.001, Math.min((width - 64) / home.width, (height - 48) / home.height))
  readonly property real originX: (width - home.width * ratio) / 2 - home.x * ratio + pan.x
  readonly property real originY: (height - home.height * ratio) / 2 - home.y * ratio + pan.y
  implicitHeight: 180
  color: Config.appearance.color.surfaceContainerLowest
  radius: Config.appearance.rounding.sm
  clip: true

  // Fit on connection changes. Moving a tile should never rescale the grid under the pointer.
  onConnectorsChanged: {
    const left = Math.min(0, ...desktops.map(o => o.x));
    const top = Math.min(0, ...desktops.map(o => o.y));
    const right = Math.max(1, ...desktops.map(o => o.x + Display.size(o).w));
    const bottom = Math.max(1, ...desktops.map(o => o.y + Display.size(o).h));
    home = Qt.rect(left, top, right - left, bottom - top);
    pan = Qt.point(0, 0);
  }

  component GridLines: Repeater {
    id: lines
    required property bool vertical
    readonly property real origin: vertical ? root.originX : root.originY
    readonly property int spacing: 16
    readonly property int first: Math.ceil(-origin / spacing)
    model: Math.ceil((vertical ? root.width : root.height) / spacing) + 1

    Rectangle {
      required property int index
      readonly property int line: lines.first + index
      readonly property real offset: Math.round(lines.origin + line * lines.spacing)
      x: lines.vertical ? offset : 0
      y: lines.vertical ? 0 : offset
      width: lines.vertical ? 1 : root.width
      height: lines.vertical ? root.height : 1
      color: Config.appearance.color.outlineVariant
      opacity: line === 0 ? 1 : line % 4 === 0 ? 0.55 : 0.25
    }
  }
  GridLines { vertical: true }
  GridLines { vertical: false }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    preventStealing: true
    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
    property point start
    property point startPan
    onPressed: mouse => {
      start = Qt.point(mouse.x, mouse.y);
      startPan = root.pan;
    }
    onPositionChanged: mouse => {
      if (pressed)
        root.pan = Qt.point(startPan.x + mouse.x - start.x, startPan.y + mouse.y - start.y);
    }
  }

  Repeater {
    model: root.desktops
    delegate: Rectangle {
      id: tile
      required property var modelData
      readonly property var dimensions: Display.size(modelData)
      readonly property bool selected: modelData.name === root.selected
      property point offset: Qt.point(0, 0)
      x: root.originX + modelData.x * root.ratio + offset.x
      y: root.originY + modelData.y * root.ratio + offset.y
      width: dimensions.w * root.ratio
      height: dimensions.h * root.ratio
      z: area.pressed ? 2 : selected ? 1 : 0
      radius: Config.appearance.rounding.xxs
      border.width: selected ? 2 : 1
      border.color: selected ? Config.appearance.color.primary : Config.appearance.color.outline
      color: selected ? Config.appearance.color.primaryContainer : Config.appearance.color.surfaceContainerHigh

      ShinyText {
        anchors.centerIn: parent
        width: parent.width - 4
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: tile.modelData.name
        color: tile.selected ? Config.appearance.color.overPrimaryContainer : Config.appearance.color.overSurface
      }

      MouseArea {
        id: area
        anchors.fill: parent
        preventStealing: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property point origin
        property point startPan
        property point pointer
        property bool dragging: false
        onPressed: mouse => {
          origin = mapToItem(root, mouse.x, mouse.y);
          pointer = origin;
          startPan = root.pan;
        }
        function updateOffset() {
          tile.offset = Qt.point(pointer.x - origin.x + startPan.x - root.pan.x,
                                 pointer.y - origin.y + startPan.y - root.pan.y);
        }
        onPositionChanged: mouse => {
          if (!pressed)
            return;
          pointer = mapToItem(root, mouse.x, mouse.y);
          if (Math.hypot(pointer.x - origin.x, pointer.y - origin.y) >= 3)
            dragging = true;
          updateOffset();
        }
        onCanceled: {
          dragging = false;
          tile.offset = Qt.point(0, 0);
        }
        onReleased: mouse => {
          const o = tile.modelData;
          const p = mapToItem(root, mouse.x, mouse.y);
          const dx = p.x - origin.x + startPan.x - root.pan.x;
          const dy = p.y - origin.y + startPan.y - root.pan.y;
          dragging = false;
          tile.offset = Qt.point(0, 0);
          if (Math.hypot(dx, dy) < 3) {
            root.picked(o.name);
            return;
          }
          const others = root.desktops.filter(d => d.name !== o.name);
          const xs = [], ys = [];
          for (const other of others) {
            const size = Display.size(other);
            xs.push(other.x, other.x + size.w);
            ys.push(other.y, other.y + size.h);
          }
          root.moved(o.name, Display.snap(o.x + dx / root.ratio, tile.dimensions.w, xs, 6 / root.ratio),
                     Display.snap(o.y + dy / root.ratio, tile.dimensions.h, ys, 6 / root.ratio));
        }

        Timer {
          readonly property int stepX: area.pointer.x < 14 ? 4 : area.pointer.x > root.width - 14 ? -4 : 0
          readonly property int stepY: area.pointer.y < 14 ? 4 : area.pointer.y > root.height - 14 ? -4 : 0
          running: area.dragging && (stepX !== 0 || stepY !== 0)
          interval: 16
          repeat: true
          onTriggered: {
            root.pan = Qt.point(root.pan.x + stepX, root.pan.y + stepY);
            area.updateOffset();
          }
        }
      }
    }
  }

  ShinyButton {
    z: 3
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.margins: Config.appearance.spacing.xs
    visible: root.pan.x !== 0 || root.pan.y !== 0
    text: "0 × 0"
    Accessible.name: "Reset grid view to origin"
    sIcon.name: "center_focus_strong"
    variant: ShinyButton.Variant.Secondary
    onClicked: root.pan = Qt.point(0, 0)
  }
}
