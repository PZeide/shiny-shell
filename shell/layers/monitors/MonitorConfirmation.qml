pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.components.controls
import qs.components.containers
import qs.config

Variants {
  model: MonitorSettings.confirming ? Quickshell.screens : []

  ShinyWindow {
    required property ShellScreen modelData
    name: "confirm-display"
    screen: modelData
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    implicitWidth: Math.min(390, modelData.width)
    implicitHeight: layout.implicitHeight + 2 * Config.appearance.padding.xl

    ShinyRectangle {
      anchors.fill: parent
      radius: Config.appearance.rounding.md
      color: Config.appearance.color.surfaceContainerHigh
      border.color: Config.appearance.color.outlineVariant

      ColumnLayout {
        id: layout
        anchors.fill: parent
        anchors.margins: Config.appearance.padding.xl
        spacing: Config.appearance.spacing.md

        ShinyText {
          text: "Keep display settings?"
          font.pointSize: Config.appearance.font.size.xl
        }
        ShinyText {
          Layout.fillWidth: true
          wrapMode: Text.Wrap
          color: Config.appearance.color.overSurfaceVariant
          text: "Restoring the previous settings for " + (MonitorSettings.pending?.name ?? "") + " in " + MonitorSettings.secondsLeft + " seconds."
        }
        RowLayout {
          Layout.alignment: Qt.AlignRight
          ShinyButton {
            text: "Revert now"
            variant: ShinyButton.Variant.Secondary
            onClicked: MonitorSettings.revert()
          }
          ShinyButton {
            text: "Keep changes"
            onClicked: MonitorSettings.keep()
          }
        }
      }
      Shortcut { sequence: "Escape"; onActivated: MonitorSettings.revert() }
    }
  }
}
