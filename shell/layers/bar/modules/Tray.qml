pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import qs.config
import qs.components
import qs.components.controls
import qs.layers.bar

Loader {
  active: trayItemsModel.values.length > 0
  width: parent.width
  height: (item as Item)?.implicitHeight || 0

  ScriptModel {
    id: trayItemsModel
    values: SystemTray.items.values.filter(item => item.status !== Status.Active)
  }

  sourceComponent: BarModuleWrapper {
    id: root

    contentItem: ColumnLayout {
      id: layout
      anchors.centerIn: parent
      spacing: Config.appearance.spacing.xs

      Repeater {
        model: trayItemsModel

        delegate: Item {
          id: trayItem

          required property SystemTrayItem modelData

          implicitWidth: layout.parent.implicitWidth
          implicitHeight: layout.parent.implicitWidth

          Image {
            anchors.centerIn: parent
            asynchronous: true
            sourceSize.width: trayItem.width
            sourceSize.height: trayItem.height
            source: trayItem.modelData.icon
          }

          ShinyInteractiveLayer {
            id: layer
            anchors.fill: parent
            layerRadius: Config.appearance.rounding.xs
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

            onClicked: mouse => {
              if (mouse.button === Qt.MiddleButton) {
                trayItem.modelData.secondaryActivate();
              } else if (trayItem.modelData.hasMenu) {
                if (menu.opened) {
                  menu.close();
                } else {
                  menu.open();
                }
              } else if (mouse.button === Qt.LeftButton) {
                trayItem.modelData.activate();
              }
            }

            onWheel: wheel => {
              if (wheel.angleDelta.y !== 0)
                trayItem.modelData.scroll(wheel.angleDelta.y, false);
              if (wheel.angleDelta.x !== 0)
                trayItem.modelData.scroll(wheel.angleDelta.x, true);
              wheel.accepted = true;
            }
          }

          ShinyTooltip {
            visible: layer.containsMouse && !menu.opened && menu.menuOpacity === 0 && text !== ""
            text: trayItem.modelData.tooltipTitle || trayItem.modelData.title
            placement: ShinyTooltip.Placement.Right
          }

          ShinyDBusMenu {
            id: menu
            title: trayItem.modelData.title !== "" ? trayItem.modelData.title : trayItem.modelData.tooltipTitle

            handle: trayItem.modelData.menu
            anchorItem: trayItem
            x: trayItem.width + Config.appearance.spacing.xs
            y: (trayItem.height - height) / 2
          }
        }
      }
    }
  }
}
