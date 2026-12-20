pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.components.controls
import qs.layers.bar
import qs.layers.monitors

BarModuleWrapper {
  id: root

  required property ShellScreen screen

  ShinyInteractiveLayer {
    id: button
    anchors.fill: parent
    layerRadius: Config.appearance.rounding.xs
    onPressed: MonitorSettings.toggleRequested(root.screen)
  }

  ShinyTooltip {
    visible: button.containsMouse
    placement: ShinyTooltip.Placement.Right
    text: "Configure displays"
  }

  contentItem: Item {
    implicitHeight: parent.implicitWidth
    ShinyIcon {
      anchors.centerIn: parent
      icon: "desktop_windows"
      font.pointSize: Config.appearance.font.size.md
      color: Config.appearance.color.overSurface
    }
  }
}
