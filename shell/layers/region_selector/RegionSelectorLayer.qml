pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import qs.services
import qs.config
import qs.utils
import qs.utils.animations

Item {
  id: root

  required property ShellScreen screen
  required property real overlayOpacity
  required property bool freeze
  required property bool hintWindows
  readonly property int pressAndHoldInterval: 500
  readonly property int pressAndHoldThreshold: 50
  property bool selectionMade: false
  readonly property HyprlandMonitor hyprlandMonitor: HyprCompositor.monitorFor(screen)
  readonly property list<HyprlandToplevel> windows: hyprlandMonitor?.activeWorkspace?.toplevels.values ?? []
  readonly property list<RectangularRegion> windowRegions: {
    if (!hintWindows)
      return [];

    return windows.map(window => window.lastIpcObject)
      .filter(client => client?.at?.length === 2 && client.size?.length === 2 && !client.hidden)
      .sort((a, b) => {
        if (a.floating !== b.floating)
          return a.floating ? -1 : 1;
        return a.focusHistoryID - b.focusHistoryID;
      })
      .map(client => regionComponent.createObject(root, {
        source: "window",
        windowAddress: (client.fullscreen & 2) ? "" : client.address,
        screen: root.screen,
        x: client.at[0] - root.hyprlandMonitor.x,
        y: client.at[1] - root.hyprlandMonitor.y,
        width: client.size[0],
        height: client.size[1]
      }));
  }

  signal selected(region: RectangularRegion)
  signal cancelled

  onWindowRegionsChanged: area.checkForRegionHint()

  Loader {
    anchors.fill: parent
    active: root.freeze
    sourceComponent: ScreencopyView {
      anchors.fill: parent
      live: false
      paintCursor: false
      captureSource: root.screen
    }
  }

  Item {
    anchors.fill: parent
    opacity: root.overlayOpacity
    clip: true

    Item {
      id: selection

      readonly property RectangularRegion hint: area.containsMouse && !area.isHolding ? area.hoveredRegion : null
      readonly property color hintColor: Colors.transparentize(Config.appearance.color.secondary, 0.73)
      property rect hintBounds
      property string windowAddress: ""
      property real hintStrength: hint ? 1 : 0

      // Keep the last bounds while fading into the surrounding scrim.
      onHintChanged: {
        if (hint) {
          hintBounds = Qt.rect(hint.x, hint.y, hint.width, hint.height);
          windowAddress = hint.windowAddress;
        }
      }

      Behavior on hintBounds {
        enabled: selection.hintStrength > 0 && !area.isHolding
        PropertyAnimation {
          duration: Config.appearance.anim.durations.expressiveEffect
          easing.type: Easing.BezierSpline
          easing.bezierCurve: Config.appearance.anim.curves.expressiveEffect
        }
      }

      Behavior on hintStrength {
        EffectNumberAnimation {}
      }

      x: area.isHolding ? Math.min(area.userSelectionStartX, area.userSelectionEndX) : hintBounds.x
      y: area.isHolding ? Math.min(area.userSelectionStartY, area.userSelectionEndY) : hintBounds.y
      width: area.isHolding ? Math.abs(area.userSelectionEndX - area.userSelectionStartX) : hintBounds.width
      height: area.isHolding ? Math.abs(area.userSelectionEndY - area.userSelectionStartY) : hintBounds.height
    }

    Instantiator {
      id: roundingQuery
      model: selection.windowAddress && !area.isHolding ? [selection.windowAddress] : []
      delegate: Process {
        id: query
        required property string modelData
        property string radii: ""
        property real power: 0

        command: ["hyprctl", "--batch", `getprop address:${modelData} rounding; getprop address:${modelData} rounding_power`]
        running: true
        stdout: StdioCollector {
          onStreamFinished: {
            const lines = text.trim().split(/\n\s*\n/);
            if (/^\d+(?:\s+\d+){0,3}$/.test(lines[0]))
              query.radii = lines[0];
            if (Number(lines[1]) >= 1)
              query.power = Number(lines[1]);
          }
        }
      }
    }

    RegionOutline {
      anchors.fill: parent
      bounds: Qt.rect(selection.x, selection.y, selection.width, selection.height)
      animateRounding: selection.hintStrength > 0 && !area.isHolding
      radii: selection.windowAddress && !area.isHolding ? roundingQuery.object?.radii || String(HyprCompositor.optionValueFor("decoration:rounding") ?? 0) : "0"
      power: roundingQuery.object?.power || Number(HyprCompositor.optionValueFor("decoration:rounding_power") ?? 2)
      scrim: Config.appearance.color.scrim
      fill: area.isHolding ? "transparent" : Colors.mix(selection.hintColor, scrim, selection.hintStrength)
      outline: area.isHolding ? Config.appearance.color.primary : Colors.mix(Config.appearance.color.secondary, scrim, selection.hintStrength)
    }
  }

  MouseArea {
    id: area
    anchors.fill: parent
    cursorShape: Qt.CrossCursor
    hoverEnabled: true
    focus: true

    property bool isHolding: false
    property real userSelectionStartX: 0
    property real userSelectionStartY: 0
    property real userSelectionEndX: 0
    property real userSelectionEndY: 0
    property RectangularRegion hoveredRegion: null

    Keys.onEscapePressed: root.cancelled()

    onPressed: {
      holdTimer.restart();
      userSelectionStartX = mouseX;
      userSelectionStartY = mouseY;
      userSelectionEndX = mouseX;
      userSelectionEndY = mouseY;
    }

    onReleased: {
      holdTimer.stop();

      if (isHolding) {
        root.selected(regionComponent.createObject(root, {
          source: "user",
          screen: root.screen,
          x: Math.min(userSelectionStartX, userSelectionEndX),
          y: Math.min(userSelectionStartY, userSelectionEndY),
          width: Math.abs(userSelectionEndX - userSelectionStartX),
          height: Math.abs(userSelectionEndY - userSelectionStartY)
        }));

        root.selectionMade = true;
      } else if (hoveredRegion !== null) {
        root.selected(hoveredRegion);
        root.selectionMade = true;
      }
    }

    onPositionChanged: {
      if (root.selectionMade)
        return;

      checkForRegionHint();

      if (pressed && !isHolding) {
        if (Math.abs(mouseX - userSelectionStartX) > root.pressAndHoldThreshold || Math.abs(mouseY - userSelectionStartY) > root.pressAndHoldThreshold) {
          holdTimer.stop();
          isHolding = true;
        }
      }

      if (isHolding) {
        userSelectionEndX = mouseX;
        userSelectionEndY = mouseY;
      }
    }

    function checkForRegionHint() {
      for (const region of root.windowRegions) {
        if (region.contains(mouseX, mouseY)) {
          hoveredRegion = region;
          return;
        }
      }

      hoveredRegion = null;
    }

    Timer {
      id: holdTimer
      interval: 500
      onTriggered: area.isHolding = true
    }
  }

  Component {
    id: regionComponent
    RectangularRegion {}
  }
}
