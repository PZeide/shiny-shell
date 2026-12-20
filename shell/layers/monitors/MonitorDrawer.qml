pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.components.containers
import qs.components.misc
import qs.utils.animations

ShinyLayerAnimationHelper {
  id: root

  property ShellScreen host
  property real progress: 0

  Connections {
    target: MonitorSettings
    function onToggleRequested(screen: ShellScreen) {
      if (root.host === screen && root.opened) {
        root.closeLayer();
      } else {
        root.host = screen;
        root.openLayer();
      }
    }
  }
  MonitorConfirmation {}

  onHostChanged: if (!host) closeLayer()
  onShownChanged: MonitorSettings.watching = shown
  enter: Transition {
    EffectNumberAnimation { target: root; property: "progress"; to: 1 }
  }
  exit: Transition {
    EffectNumberAnimation { target: root; property: "progress"; to: 0 }
  }

  Loader {
    active: root.shown && root.host !== null
    sourceComponent: ShinyWindow {
      id: window
      name: "monitors"
      screen: root.host
      anchors.left: true
      anchors.top: true
      anchors.bottom: true
      margins.left: Config.bar.size
      margins.top: Config.appearance.spacing.sm
      margins.bottom: Config.appearance.spacing.sm
      implicitWidth: Math.min(440, Math.max(1, (root.host?.width ?? 0) - Config.bar.size))
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
      mask: Region { item: panel }

      HyprlandFocusGrab {
        active: root.opened && !MonitorSettings.confirming
        windows: [window]
        onCleared: if (!MonitorSettings.confirming) root.closeLayer()
      }

      MonitorPanel {
        id: panel
        width: parent.width
        height: parent.height
        x: (root.progress - 1) * width
        opacity: root.progress
        initialOutput: root.host?.name ?? ""
        onDismissed: root.closeLayer()
      }
    }
  }
}
