pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components
import qs.components.controls
import "DisplayLayout.js" as Display

ShinyRectangle {
  id: root

  required property string initialOutput
  signal dismissed()
  property string selection: initialOutput
  property var drafts: ({})
  readonly property var outputs: MonitorSettings.outputs
  readonly property var output: outputs.find(o => o.name === selection) ?? outputs[0] ?? null
  readonly property var changes: drafts[output?.name] ?? {}
  readonly property var draft: output ? Object.assign({}, output, changes) : null
  readonly property var others: outputs.filter(o => o.name !== output?.name && !o.disabled && !o.mirror)
  readonly property var modes: output?.modes ?? []
  readonly property string resolution: draft?.mode.split("@")[0] ?? ""
  readonly property var rates: modes.filter(m => m.startsWith(resolution + "@")).map(m => m.split("@")[1])
  readonly property var scales: output ? Display.scaleChoices(output, draft.mode) : []
  readonly property string issue: draft ? Display.issue(outputs, draft) : ""
  readonly property bool dirty: Object.keys(changes).length > 0

  radius: Config.appearance.rounding.md
  color: Config.appearance.color.surface
  focus: true
  Keys.onEscapePressed: dismissed()

  function edit(values) {
    if (!output)
      return;
    const next = Object.assign({}, changes, values);
    for (const key in next) {
      if (next[key] === output[key])
        delete next[key];
    }
    drafts = Object.assign({}, drafts, { [output.name]: next });
    MonitorSettings.message = "";
  }

  function extend(values) {
    const right = others.length ? Math.max(...others.map(o => o.x + Display.size(o).w)) : 0;
    edit(Object.assign({ mirror: "", x: right, y: others[0]?.y ?? 0 }, values));
  }

  function forgetDisconnectedOutputs() {
    const names = outputs.map(o => o.name);
    const removed = Object.keys(drafts).filter(name => !names.includes(name));
    if (removed.length) {
      const next = Object.assign({}, drafts);
      for (const name of removed)
        delete next[name];
      drafts = next;
    }
  }
  onOutputsChanged: Qt.callLater(forgetDisconnectedOutputs)

  Connections {
    target: MonitorSettings
    function onApplied(name: string) {
      const next = Object.assign({}, root.drafts);
      delete next[name];
      root.drafts = next;
    }
  }

  component Label: ShinyText {
    color: Config.appearance.color.overSurfaceVariant
    font.pointSize: Config.appearance.font.size.sm
  }

  component Coordinate: ShinyTextField {
    required property string axis
    Layout.fillWidth: true
    Accessible.name: axis.toUpperCase() + " position"
    validator: IntValidator {}
    text: String(root.draft?.[axis] ?? 0)
    onTextEdited: if (acceptableInput) root.edit({ [axis]: Number(text) })
  }

  ColumnLayout {
    anchors.fill: parent
    anchors.margins: Config.appearance.padding.xl
    spacing: Config.appearance.spacing.md

    RowLayout {
      Layout.fillWidth: true
      ShinyText {
        text: "Displays"
        font.pointSize: Config.appearance.font.size.xl
        Layout.fillWidth: true
      }
      ShinyButton {
        text: "Close"
        Accessible.name: text
        sIcon.name: "close"
        display: ShinyButton.IconOnly
        variant: ShinyButton.Variant.Ghost
        onClicked: root.dismissed()
      }
    }

    Flickable {
      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true
      contentWidth: width
      contentHeight: form.implicitHeight
      boundsBehavior: Flickable.StopAtBounds

      ColumnLayout {
        id: form
        width: parent.width
        spacing: Config.appearance.spacing.sm
        enabled: !MonitorSettings.busy

        Label { text: "Arrangement" }
        DisplayMap {
          Layout.fillWidth: true
          outputs: root.outputs.map(o => o.name === root.output?.name ? root.draft : o)
          selected: root.output?.name ?? ""
          onPicked: name => root.selection = name
          onMoved: (name, px, py) => {
            root.selection = name;
            root.edit({ x: px, y: py });
          }
        }
        Label {
          text: "Drag a display to position it, or drag the grid to pan."
        }

        DisplayChoice {
          Layout.fillWidth: true
          label: "Display"
          choices: root.outputs.map(o => o.name)
          selection: root.output?.name ?? ""
          onPicked: value => root.selection = value
        }
        Label {
          visible: root.output && root.output.model !== root.output.name
          text: root.output?.model ?? ""
        }

        RowLayout {
          Layout.fillWidth: true
          visible: root.output !== null
          ShinyText { text: "Display enabled"; Layout.fillWidth: true }
          ShinySwitch {
            Accessible.name: "Display enabled"
            checked: root.draft && !root.draft.disabled
            enabled: root.draft?.disabled || (root.others.length > 0 && !root.outputs.some(o => !o.disabled && o.mirror === root.output?.name))
            onToggled: {
              if (checked)
                root.extend({disabled: false});
              else
                root.edit({disabled: true});
            }
          }
        }

        GridLayout {
          Layout.fillWidth: true
          visible: root.draft && !root.draft.disabled
          columns: 2
          columnSpacing: Config.appearance.spacing.md
          rowSpacing: Config.appearance.spacing.sm

          Label { text: "Desktop mode" }
          DisplayChoice {
            Layout.fillWidth: true
            label: "Desktop mode"
            choices: root.others.length && !root.outputs.some(o => !o.disabled && o.mirror === root.output?.name) ? ["Extend", "Mirror"] : ["Extend"]
            selection: root.draft?.mirror ? "Mirror" : "Extend"
            onPicked: value => {
              if (value === "Extend" && root.draft.mirror)
                root.extend({});
              else if (value === "Mirror" && !root.draft.mirror)
                root.edit({mirror: root.others[0].name});
            }
          }
          Label { visible: !!root.draft?.mirror; text: "Mirror source" }
          DisplayChoice {
            Layout.fillWidth: true
            visible: !!root.draft?.mirror
            label: "Mirror source"
            choices: root.others.map(o => o.name)
            selection: root.draft?.mirror ?? ""
            onPicked: value => root.edit({mirror: value})
          }

          Label { text: "Resolution" }
          DisplayChoice {
            Layout.fillWidth: true
            label: "Resolution"
            choices: [...new Set(root.modes.map(m => m.split("@")[0]))]
            selection: root.resolution
            onPicked: value => {
              const rates = root.modes.filter(m => m.startsWith(value + "@"));
              const mode = rates.find(m => m.split("@")[1] === root.draft.mode.split("@")[1]) ?? rates[0];
              const scales = Display.scaleChoices(root.output, mode);
              root.edit({ mode, scale: scales.includes(root.draft.scale) ? root.draft.scale : 1 });
            }
          }
          Label { text: "Refresh rate" }
          DisplayChoice {
            Layout.fillWidth: true
            label: "Refresh rate"
            choices: root.rates.map(rate => rate + " Hz")
            selection: root.draft?.mode.includes("@") ? root.draft.mode.split("@")[1] + " Hz" : ""
            onPicked: value => root.edit({mode: root.resolution + "@" + value.split(" ")[0]})
          }
          Label { text: "Scale" }
          DisplayChoice {
            Layout.fillWidth: true
            label: "Scale"
            function percent(scale: real): string { return Number((scale * 100).toFixed(2)) + "%" }
            choices: root.scales.map(scale => percent(scale))
            selection: percent(root.draft?.scale ?? 1)
            onPicked: value => root.edit({scale: root.scales[choices.indexOf(value)]})
          }
          Label { text: "Position"; visible: !root.draft?.mirror }
          RowLayout {
            Layout.fillWidth: true
            visible: !root.draft?.mirror
            Label { text: "X" }
            Coordinate { id: xField; axis: "x" }
            Label { text: "Y" }
            Coordinate { id: yField; axis: "y" }
          }
          Label { text: "Variable refresh rate" }
          ShinySwitch {
            Accessible.name: "Variable refresh rate"
            enabled: !!root.output?.vrrCapable
            checked: !!root.draft?.vrr
            onToggled: root.edit({vrr: checked})
          }
          Label { text: "10-bit color" }
          ShinySwitch {
            Accessible.name: "10-bit color"
            checked: !!root.draft?.tenBit
            onToggled: root.edit({tenBit: checked})
          }
        }
      }
    }

    Label {
      Layout.fillWidth: true
      wrapMode: Text.Wrap
      text: root.issue || MonitorSettings.message || "Changes apply to this session only."
    }
    RowLayout {
      Layout.alignment: Qt.AlignRight
      ShinyButton {
        text: "Reset edits"
        variant: ShinyButton.Variant.Secondary
        enabled: root.dirty && !MonitorSettings.busy
        onClicked: root.drafts = Object.assign({}, root.drafts, { [root.output.name]: {} })
      }
      ShinyButton {
        text: MonitorSettings.busy ? "Applying…" : "Apply"
        enabled: root.dirty && !root.issue && !MonitorSettings.busy && (!xField.visible || (xField.acceptableInput && yField.acceptableInput))
        onClicked: MonitorSettings.apply(root.output.name, root.changes)
      }
    }
  }
}
