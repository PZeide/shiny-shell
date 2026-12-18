pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Shiny.Helpers
import qs.components
import qs.config
import qs.utils

Item {
  id: root

  property string text
  property bool separator: false
  property bool checkable: false
  property bool checked: false
  property bool partiallyChecked: false
  property bool radio: false
  property bool autoToggle: true
  property url iconSource
  property var subMenu: null
  readonly property var menu: parent && parent.menu !== undefined ? parent.menu : null
  readonly property bool hovered: mouseArea.containsMouse
  readonly property bool down: mouseArea.pressed
  readonly property bool highlighted: menu ? menu.activeItem === root : hovered
  property real verticalPadding: Config.appearance.padding.xs
  property real horizontalPadding: Config.appearance.padding.sm
  property real spacing: Config.appearance.spacing.xs
  property font font: Qt.font({
    family: Config.appearance.font.family.sans,
    pointSize: Config.appearance.font.size.md
  })

  signal clicked
  signal triggered
  signal toggled

  function openSubMenu(selectFirst = false) {
    if (!enabled || !subMenu || !menu || !menu.opened)
      return;
    menu.setActiveItem(root);
    subMenu.parentMenu = menu;
    subMenu.anchorItem = root;
    subMenu.open();
    if (selectFirst)
      subMenu.selectFirst();
  }

  function trigger() {
    if (!enabled || separator)
      return;
    if (subMenu) {
      openSubMenu(true);
      return;
    }
    if (checkable && autoToggle) {
      checked = radio || partiallyChecked || !checked;
      partiallyChecked = false;
      toggled();
    }
    clicked();
    triggered();
    if (menu)
      menu.dismiss();
  }

  property icon sIcon: Helpers.emptyIcon()
  property alias sIconFont: icon.font
  readonly property bool hasIcon: sIcon.name !== ""

  width: parent ? parent.width : implicitWidth
  implicitWidth: (separator ? 0 : contentItem.implicitWidth) + horizontalPadding * 2
  implicitHeight: (separator ? 1 : 28) + verticalPadding * 2

  onEnabledChanged: {
    if (!enabled && menu && menu.activeItem === root)
      menu.setActiveItem(null);
  }
  onVisibleChanged: {
    if (!visible && menu && menu.activeItem === root)
      menu.setActiveItem(null);
  }

  Accessible.role: separator ? Accessible.Separator : radio ? Accessible.RadioButton : checkable ? Accessible.CheckBox : Accessible.MenuItem
  Accessible.name: text
  Accessible.checkable: checkable
  Accessible.checked: checked
  Accessible.onPressAction: trigger()

  ShinyRectangle {
    anchors.fill: parent
    visible: !root.separator
    radius: Config.appearance.rounding.xs

    color: {
      if (!root.enabled) {
        return "transparent";
      } else if (root.down) {
        return Colors.transparentize(Config.appearance.color.primary, 0.85);
      } else if (root.highlighted) {
        return Colors.transparentize(Config.appearance.color.primary, 0.92);
      } else {
        return "transparent";
      }
    }
  }

  ShinyRectangle {
    anchors.verticalCenter: parent.verticalCenter
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.leftMargin: root.horizontalPadding
    anchors.rightMargin: root.horizontalPadding
    height: 1
    visible: root.separator
    color: Colors.transparentize(Config.appearance.color.outline, 0.5)
  }

  RowLayout {
    id: contentItem
    visible: !root.separator
    anchors.fill: parent
    anchors.leftMargin: root.horizontalPadding
    anchors.rightMargin: root.horizontalPadding
    anchors.topMargin: root.verticalPadding
    anchors.bottomMargin: root.verticalPadding
    spacing: root.spacing

    ShinyIcon {
      id: icon
      Layout.alignment: Qt.AlignLeft
      visible: root.hasIcon && root.iconSource.toString() === "" && !root.checkable
      icon: root.sIcon.name
      fill: root.sIcon.fill
      grade: root.sIcon.grade
      font.pointSize: Config.appearance.font.size.lg
      color: root.enabled ? Config.appearance.color.overSurface : Colors.transparentize(Config.appearance.color.overSurface, 0.3)
    }

    ShinyRectangle {
      id: checkCircle
      visible: root.checkable
      border.width: 1
      radius: root.radio ? Config.appearance.rounding.full : Config.appearance.rounding.xxs
      implicitWidth: 16
      implicitHeight: 16

      border.color: {
        if (!root.checked && !root.partiallyChecked) {
          return root.enabled ? Config.appearance.color.outline : Colors.transparentize(Config.appearance.color.outline, 0.3);
        } else {
          return "transparent";
        }
      }

      color: {
        if (root.checked || root.partiallyChecked) {
          return root.enabled ? Config.appearance.color.primary : Colors.transparentize(Config.appearance.color.primary, 0.3);
        } else {
          return "transparent";
        }
      }

      ShinyIcon {
        anchors.centerIn: parent
        visible: !root.radio && (root.checked || root.partiallyChecked)
        icon: root.partiallyChecked ? "remove" : "check"
        color: root.enabled ? Config.appearance.color.overPrimary : Colors.transparentize(Config.appearance.color.overPrimary, 0.3)
      }

      ShinyRectangle {
        anchors.centerIn: parent
        width: 6
        height: 6
        radius: Config.appearance.rounding.full
        visible: root.radio && root.checked
        color: root.enabled ? Config.appearance.color.overPrimary : Colors.transparentize(Config.appearance.color.overPrimary, 0.3)
      }
    }

    Image {
      visible: root.iconSource.toString() !== ""
      source: root.iconSource
      Layout.preferredWidth: 20
      Layout.preferredHeight: 20
      sourceSize.width: 20
      sourceSize.height: 20
      fillMode: Image.PreserveAspectFit
      asynchronous: true
      opacity: root.enabled ? 1 : 0.7
    }

    ShinyText {
      Layout.fillWidth: true
      text: root.text
      font: root.font
      color: root.enabled ? Config.appearance.color.overSurface : Colors.transparentize(Config.appearance.color.overSurface, 0.3)
      wrapMode: Text.NoWrap
      elide: Text.ElideRight
    }

    ShinyIcon {
      Layout.alignment: Qt.AlignRight
      visible: root.subMenu !== null
      icon: "chevron_right"
      font.pointSize: Config.appearance.font.size.lg
      color: root.enabled ? Config.appearance.color.overSurface : Colors.transparentize(Config.appearance.color.overSurface, 0.3)
    }
  }

  MouseArea {
    id: mouseArea
    enabled: !root.separator
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton
    onEntered: {
      if (root.menu)
        root.menu.setActiveItem(root);
      if (root.subMenu)
        submenuTimer.restart();
    }
    onExited: submenuTimer.stop()
    onClicked: root.trigger()
  }

  Timer {
    id: submenuTimer
    interval: 200
    onTriggered: {
      if (root.hovered)
        root.openSubMenu();
    }
  }
}
