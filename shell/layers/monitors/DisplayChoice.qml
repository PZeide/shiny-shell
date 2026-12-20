pragma ComponentBehavior: Bound

import QtQuick
import qs.components.controls

ShinyComboBox {
  required property string label
  required property var choices
  required property string selection
  signal picked(value: string)

  Accessible.name: label
  model: choices
  currentIndex: choices.indexOf(selection)
  onActivated: index => picked(choices[index])
}
