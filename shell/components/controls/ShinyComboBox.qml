pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import qs.components
import qs.config
import qs.utils.animations

T.ComboBox {
  id: root

  property string placeholderText: ""
  readonly property bool expanded: popup.visible
  hoverEnabled: true
  font.family: Config.appearance.font.family.sans
  font.pointSize: Config.appearance.font.size.md
  padding: Config.appearance.padding.md
  spacing: Config.appearance.spacing.xs
  leftPadding: padding + (mirrored ? indicator.width + spacing : 0)
  rightPadding: padding + (mirrored ? 0 : indicator.width + spacing)
  implicitWidth: Math.max(140, implicitContentWidth + leftPadding + rightPadding)
  implicitHeight: Math.max(implicitContentHeight, implicitIndicatorHeight) + verticalPadding * 2
  opacity: enabled ? 1 : 0.5

  contentItem: T.TextField {
    id: field
    text: root.editable ? root.editText : root.displayText
    placeholderText: root.placeholderText
    enabled: root.editable
    readOnly: root.down
    autoScroll: root.editable
    validator: root.validator
    inputMethodHints: root.inputMethodHints
    selectByMouse: root.selectTextByMouse
    font: root.font
    color: Config.appearance.color.overSurface
    placeholderTextColor: Config.appearance.color.overSurfaceVariant
    selectionColor: Config.appearance.color.primaryContainer
    selectedTextColor: Config.appearance.color.overPrimaryContainer
    verticalAlignment: TextInput.AlignVCenter
    clip: true

    ShinyText {
      anchors.fill: parent
      visible: !field.length && !field.preeditText
      text: field.placeholderText
      font: field.font
      color: field.placeholderTextColor
      verticalAlignment: Text.AlignVCenter
      elide: Text.ElideRight
    }
  }

  indicator: ShinyIcon {
    x: root.mirrored ? root.padding : root.width - width - root.padding
    anchors.verticalCenter: parent.verticalCenter
    icon: "expand_more"
    color: root.expanded ? Config.appearance.color.primary : Config.appearance.color.overSurfaceVariant
    rotation: root.expanded ? 180 : 0
    Behavior on rotation { EffectNumberAnimation {} }
  }

  background: ShinyRectangle {
    radius: Config.appearance.rounding.xs
    color: root.hovered || root.expanded ? Config.appearance.color.surfaceContainerHighest : Config.appearance.color.surfaceContainerHigh
    border.width: root.visualFocus || root.expanded ? 2 : 1
    border.color: root.visualFocus || root.expanded ? Config.appearance.color.primary : Config.appearance.color.outlineVariant
  }

  delegate: T.ItemDelegate {
    id: row
    required property int index
    required property var model
    width: ListView.view.width
    text: model[root.textRole]
    font: root.font
    hoverEnabled: true
    highlighted: root.highlightedIndex === index
    padding: Config.appearance.padding.md
    implicitHeight: label.implicitHeight + 2 * padding

    contentItem: Item {
      ShinyIcon {
        id: check
        anchors.verticalCenter: parent.verticalCenter
        icon: "check"
        color: Config.appearance.color.primary
        visible: root.currentIndex === row.index
      }
      ShinyText {
        id: label
        anchors.left: check.right
        anchors.leftMargin: root.spacing
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: row.text
        elide: Text.ElideRight
        font: row.font
        color: root.currentIndex === row.index ? Config.appearance.color.primary : Config.appearance.color.overSurface
      }
    }
    background: Rectangle {
      radius: Config.appearance.rounding.xs
      color: row.highlighted ? Config.appearance.color.surfaceBright : "transparent"
    }
  }

  popup: T.Popup {
    y: root.height + Config.appearance.spacing.xxs
    width: root.width
    margins: Config.appearance.spacing.xs
    padding: Config.appearance.padding.xs
    height: Math.min(list.contentHeight + 2 * padding, 300, root.Window.height - 2 * margins)
    popupType: T.Popup.Item
    contentItem: ListView {
      id: list
      clip: true
      model: root.delegateModel
      currentIndex: root.highlightedIndex
      highlightMoveDuration: 0
      boundsBehavior: Flickable.StopAtBounds
      T.ScrollBar.vertical: ShinyScrollBar {}
    }
    background: ShinyRectangle {
      radius: Config.appearance.rounding.sm
      color: Config.appearance.color.surfaceContainerHighest
      border.width: 1
      border.color: Config.appearance.color.outlineVariant
    }
    enter: Transition { EffectNumberAnimation { property: "opacity"; from: 0; to: 1 } }
    exit: Transition { EffectNumberAnimation { property: "opacity"; from: 1; to: 0 } }
  }
}
