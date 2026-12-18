pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
  id: root

  readonly property var monitors: Hyprland.monitors
  readonly property var workspaces: Hyprland.workspaces
  readonly property var toplevels: Hyprland.toplevels
  property var options: []

  readonly property HyprlandMonitor activeMonitor: Hyprland.focusedMonitor
  readonly property HyprlandWorkspace activeWorkspace: Hyprland.focusedWorkspace
  readonly property HyprlandToplevel activeToplevel: Hyprland.activeToplevel

  function dispatch(request: string) {
    Hyprland.dispatch(request);
  }

  function monitorFor(screen: ShellScreen): HyprlandMonitor {
    return Hyprland.monitorFor(screen);
  }

  function toShellScreen(monitor: HyprlandMonitor): ShellScreen {
    return Quickshell.screens.find(s => s.name === monitor.name);
  }

  function optionValueFor(key: string): var {
    return root.options.find(o => o.name === key)?.current ?? null;
  }

  function refreshMonitors() {
    Hyprland.refreshMonitors();
  }

  function refreshWorkspaces() {
    Hyprland.refreshWorkspaces();
  }

  function refreshToplevels() {
    Hyprland.refreshToplevels();
  }

  function refreshOptions() {
    optionsProcess.exec({});
  }

  Process {
    id: optionsProcess
    command: ["hyprctl", "descriptions", "-j"]
    stdout: StdioCollector {
      id: optionsCollector
      onStreamFinished: {
        root.options = JSON.parse(optionsCollector.text);
      }
    }
  }

  Connections {
    target: Hyprland

    function onRawEvent(event: HyprlandEvent) {
      const n = event.name;
      if (n.endsWith("v2"))
        return;

      switch (n) {
      // --- Toplevels AND Workspaces ---
      // These events change both the window state AND the structural layout
      // or client count of the workspace(s) they reside in.
      case "openwindow":
      case "closewindow":
      case "kill":
      case "movewindow":
      case "fullscreen":
        root.refreshToplevels();
        root.refreshWorkspaces();
        break;

      /// --- Toplevels ONLY ---
      // These events only change the metadata or visual state of a specific window.
      case "activewindow":
      case "changefloatingmode":
      case "pin":
      case "togglegroup":
      case "moveintogroup":
      case "moveoutofgroup":
      case "windowtitle":
      case "urgent":
      case "minimized":
        root.refreshToplevels();
        break;

      // --- Workspaces AND Monitors ---
      // Monitor connects/disconnects shift workspaces around.
      // Moving a workspace directly affects the monitor's state as well.
      case "workspace":
      case "focusedmon":
      case "activespecial":
      case "monitoradded":
      case "monitorremoved":
      case "moveworkspace":
        root.refreshMonitors();
        root.refreshWorkspaces();
        break;

      // --- Workspaces ONLY ---
      // Structural changes to workspaces that don't directly change monitor
      // count or individual window states.
      case "createworkspace":
      case "destroyworkspace":
      case "renameworkspace":
        root.refreshWorkspaces();
        break;

      // --- Config / Options ---
      case "configreloaded":
        root.refreshOptions();
        break;
      }
    }
  }

  Component.onCompleted: root.refreshOptions()
}
