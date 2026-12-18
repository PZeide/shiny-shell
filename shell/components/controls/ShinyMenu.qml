pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.components
import qs.config
import qs.utils
import qs.utils.animations

Item {
  id: root

  default property alias contentData: entries.data
  property Item anchorItem: parent
  property string title
  property font font: Qt.font({
    family: Config.appearance.font.family.sans,
    weight: Font.Bold,
    pointSize: Config.appearance.font.size.xs
  })
  property real verticalPadding: Config.appearance.padding.sm
  property real horizontalPadding: Config.appearance.padding.sm
  property real spacing: Config.appearance.spacing.xxs
  property real maximumWidth: 240
  property bool opened: false
  property real menuOpacity: opened ? 1 : 0
  property var parentMenu: null
  // Session-lock surfaces cannot host a separate popup window.
  property bool embedded: parentMenu ? parentMenu.embedded : false
  readonly property Item overlayItem: parentMenu ? parentMenu.overlayItem : overlay
  property Item previousFocusItem: null
  property Item activeItem: null
  property bool selectFirstWhenReady: false
  readonly property var items: Array.from(entries.children).filter(item => item instanceof ShinyMenuItem && item.visible)

  implicitWidth: Math.max(titleText.implicitWidth + Config.appearance.spacing.xs, Math.min(maximumWidth, items.reduce((width, item) => Math.max(width, item.implicitWidth), 0))) + horizontalPadding * 2
  implicitHeight: contents.implicitHeight + verticalPadding * 2
  visible: false

  function open() {
    if (!enabled || !anchorItem || !(embedded ? anchorItem.Window.contentItem : anchorItem.QsWindow.window))
      return;
    if (embedded && !opened && !parentMenu)
      previousFocusItem = anchorItem.Window.activeFocusItem;
    opened = true;
    updateEmbeddedPosition();
    surface.forceActiveFocus();
  }

  function close() {
    opened = false;
    setActiveItem(null);
  }

  function dismiss() {
    if (parentMenu)
      parentMenu.dismiss();
    else
      close();
  }

  function setActiveItem(item) {
    if (activeItem === item)
      return;
    if (activeItem && activeItem.subMenu)
      activeItem.subMenu.close();
    activeItem = item;
  }

  function moveSelection(direction) {
    const available = items.filter(item => item.enabled && !item.separator);
    if (!available.length)
      return;
    const index = available.indexOf(activeItem);
    setActiveItem(available[(index < 0 ? (direction > 0 ? 0 : available.length - 1) : index + direction + available.length) % available.length]);
  }

  function selectFirst() {
    selectFirstWhenReady = true;
    selectInitialItem();
  }

  function selectInitialItem() {
    if (!opened || !selectFirstWhenReady || !items.some(item => item.enabled && !item.separator))
      return;
    selectFirstWhenReady = false;
    setActiveItem(null);
    moveSelection(1);
  }

  onItemsChanged: selectInitialItem()

  function updateEmbeddedPosition() {
    if (!embedded || !opened || !anchorItem || !overlayItem)
      return;
    const position = overlayItem.mapFromItem(anchorItem, parentMenu ? anchorItem.width : x, parentMenu ? -verticalPadding : y);
    let left = position.x;
    if (parentMenu && left + width > overlayItem.width)
      left = overlayItem.mapFromItem(anchorItem, -width, 0).x;
    surface.x = Math.round(Math.max(0, Math.min(left, overlayItem.width - width)));
    surface.y = Math.round(Math.max(0, Math.min(position.y, overlayItem.height - height)));
  }

  onOpenedChanged: {
    if (!opened) {
      selectFirstWhenReady = false;
      setActiveItem(null);
      if (embedded && !parentMenu && previousFocusItem) {
        previousFocusItem.forceActiveFocus();
        previousFocusItem = null;
      }
    }
  }
  onEnabledChanged: {
    if (!enabled)
      close();
  }
  onXChanged: embedded ? updateEmbeddedPosition() : popup.anchor.updateAnchor()
  onYChanged: embedded ? updateEmbeddedPosition() : popup.anchor.updateAnchor()
  onWidthChanged: updateEmbeddedPosition()
  onHeightChanged: updateEmbeddedPosition()

  Behavior on menuOpacity {
    EffectNumberAnimation {}
  }

  property Item embeddedOverlay: Item {
    id: overlay

    parent: root.embedded && !root.parentMenu && root.anchorItem ? root.anchorItem.Window.contentItem : null
    anchors.fill: parent
    z: 1000
    visible: root.embedded && !root.parentMenu && (root.opened || root.menuOpacity > 0)

    onWidthChanged: root.updateEmbeddedPosition()
    onHeightChanged: root.updateEmbeddedPosition()

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.AllButtons
      onPressed: root.dismiss()
      onWheel: wheel => wheel.accepted = true
    }
  }

  property PopupWindow popupWindow: PopupWindow {
    id: popup

    implicitWidth: root.width
    implicitHeight: root.height
    color: "transparent"
    visible: !root.embedded && (root.opened || root.menuOpacity > 0)
    grabFocus: true

    onVisibleChanged: {
      // The compositor dismisses a grabbed popup on an outside click.
      if (!visible && !root.embedded)
        root.close();
      else if (visible)
        surface.forceActiveFocus();
    }

    anchor {
      window: !root.embedded && root.anchorItem ? root.anchorItem.QsWindow.window : null
      adjustment: PopupAdjustment.FlipX | PopupAdjustment.SlideX | PopupAdjustment.SlideY
      edges: root.parentMenu ? Edges.Top | Edges.Right : Edges.Top | Edges.Left
      gravity: Edges.Bottom | Edges.Right

      onAnchoring: {
        if (!root.anchorItem || !root.anchorItem.QsWindow.contentItem)
          return;
        const position = root.anchorItem.QsWindow.contentItem.mapFromItem(root.anchorItem, root.parentMenu ? 0 : root.x, root.parentMenu ? -root.verticalPadding : root.y);
        popup.anchor.rect.x = Math.round(position.x);
        popup.anchor.rect.y = Math.round(position.y);
        popup.anchor.rect.width = root.parentMenu ? Math.round(root.anchorItem.width) : 1;
        popup.anchor.rect.height = 1;
      }
    }

    ShinyRectangle {
      id: surface

      parent: root.embedded ? root.overlayItem : popup.contentItem
      width: root.width
      height: root.height
      visible: root.opened || root.menuOpacity > 0
      z: 1
      opacity: root.menuOpacity
      enabled: root.opened
      focus: root.opened
      color: Config.appearance.color.surfaceContainerHighest
      radius: Config.appearance.rounding.md
      border.width: 1
      border.color: Colors.transparentize(Config.appearance.color.outline, 0.5)

      transform: Scale {
        origin.x: surface.width / 2
        origin.y: surface.height / 2
        xScale: 0.95 + root.menuOpacity * 0.05
        yScale: xScale
      }

      Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Escape:
          root.dismiss();
          break;
        case Qt.Key_Up:
          root.moveSelection(-1);
          break;
        case Qt.Key_Down:
          root.moveSelection(1);
          break;
        case Qt.Key_Home:
        case Qt.Key_End:
          root.setActiveItem(null);
          root.moveSelection(event.key === Qt.Key_Home ? 1 : -1);
          break;
        case Qt.Key_Right:
          if (root.activeItem)
            root.activeItem.openSubMenu(true);
          break;
        case Qt.Key_Left:
          if (root.parentMenu) {
            root.close();
            root.parentMenu.focusMenu();
          }
          break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
          if (root.activeItem)
            root.activeItem.trigger();
          break;
        default:
          return;
        }
        event.accepted = true;
      }

      // Keep clicks on the padding from reaching the dismiss area underneath.
      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true
      }

      Column {
        id: contents

        anchors.fill: parent
        anchors.leftMargin: root.horizontalPadding
        anchors.rightMargin: root.horizontalPadding
        anchors.topMargin: root.verticalPadding
        anchors.bottomMargin: root.verticalPadding
        spacing: root.spacing

        ShinyText {
          id: titleText

          x: Config.appearance.spacing.xs
          visible: root.title !== ""
          text: root.title
          color: Config.appearance.color.overSurfaceVariant
          font: root.font
        }

        Column {
          id: entries

          readonly property var menu: root
          width: parent.width
          spacing: root.spacing
        }
      }
    }
  }

  function focusMenu() {
    surface.forceActiveFocus();
  }
}
