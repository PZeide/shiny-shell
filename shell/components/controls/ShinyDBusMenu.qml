pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

ShinyMenu {
  id: root

  property QsMenuHandle handle: null

  property QsMenuOpener opener: QsMenuOpener {
    // Keep the entries alive through the exit animation; refetch on each open.
    menu: root.opened || root.menuOpacity > 0 ? root.handle : null
  }

  onHandleChanged: {
    if (!handle)
      close();
  }

  Repeater {
    model: root.opener.children

    delegate: ShinyMenuItem {
      id: entry

      required property QsMenuEntry modelData

      separator: modelData ? modelData.isSeparator : false
      text: !modelData || separator ? "" : modelData.text
      enabled: modelData !== null && !separator && modelData.enabled
      iconSource: !modelData || separator ? "" : modelData.icon
      checkable: modelData !== null && !separator && modelData.buttonType !== QsMenuButtonType.None
      radio: modelData !== null && !separator && modelData.buttonType === QsMenuButtonType.RadioButton
      checked: modelData !== null && checkable && modelData.checkState === Qt.Checked
      partiallyChecked: modelData !== null && checkable && modelData.checkState === Qt.PartiallyChecked
      // The application owns the check state, including radio groups.
      autoToggle: false
      subMenu: submenuLoader.item
      onTriggered: {
        if (modelData)
          modelData.triggered();
      }

      Loader {
        id: submenuLoader
        active: entry.modelData !== null && !entry.separator && entry.modelData.hasChildren

        // A URL loader allows arbitrary depth without a recursive QML type.
        source: Qt.resolvedUrl("ShinyDBusMenu.qml")
        onLoaded: item.handle = Qt.binding(() => entry.modelData)
      }
    }
  }
}
