pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.components.controls
import qs.config

Variants {
  model: Quickshell.screens

  FloatingWindow {
    required property ShellScreen modelData
    screen: modelData
    color: Config.appearance.color.surface
    implicitWidth: 400
    implicitHeight: 520

    ColumnLayout {
      anchors.centerIn: parent
      width: Math.min(280, parent.width)
      spacing: Config.appearance.spacing.sm

      ShinyText { text: "Display mode" }
      ShinyComboBox {
        Layout.fillWidth: true
        Accessible.name: "Display mode"
        model: ["Extend", "Mirror"]
      }

      ShinyText { text: "Refresh rate" }
      ShinyComboBox {
        id: rate
        Layout.fillWidth: true
        Accessible.name: "Refresh rate"
        textRole: "label"
        valueRole: "hz"
        model: [60, 75, 90, 100, 120, 144, 165, 180, 200, 240, 360].map(hz => ({ label: hz + " Hz", hz }))
        currentIndex: 5
      }
      ShinyText { text: "Selected value: " + rate.currentValue }

      ShinyText { text: "Custom label" }
      ShinyComboBox {
        Layout.fillWidth: true
        Accessible.name: "Custom label"
        editable: true
        model: ["Desk", "Projector"]
      }

      ShinyComboBox {
        Layout.fillWidth: true
        Accessible.name: "Unavailable setting"
        enabled: false
        placeholderText: "Unavailable"
        model: []
      }
    }
  }
}
