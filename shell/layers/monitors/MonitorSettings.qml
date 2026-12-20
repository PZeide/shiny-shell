pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "DisplayLayout.js" as Display

Singleton {
  id: root

  signal toggleRequested(screen: ShellScreen)
  signal applied(name: string)
  property var outputs: []
  property string message: ""
  property bool watching: false
  property var pending: null
  property string phase: "idle"
  readonly property bool busy: phase !== "idle"
  readonly property bool confirming: phase === "confirming"
  property int secondsLeft: 0
  property double deadline: 0
  property int checks: 0

  function refresh() {
    if (!reader.running && !writer.running)
      reader.running = true;
  }

  function finish(status) {
    message = status;
    phase = "idle";
    pending = null;
  }

  function apply(name, changes) {
    if (busy)
      return;
    // Read a fresh snapshot before issuing the first write.
    pending = { name, changes };
    phase = "preparing";
    message = "";
    refresh();
  }

  function writeRule(output, changes) {
    checks = 0;
    writer.exec({command: ["hyprctl", "eval", Display.rule(output, changes)]});
  }

  function keep() {
    if (!confirming)
      return;
    if (Date.now() >= deadline) {
      revert();
      return;
    }
    applied(pending.name);
    finish("Changes kept for this session.");
  }

  function revert(reason = "") {
    if (phase !== "applying" && !confirming)
      return;
    const before = pending.before;
    if (before.disabled && !outputs.some(o => o.name !== pending.name && !o.disabled && !o.mirror)) {
      finish("Could not restore the disabled state because this is the only desktop.");
      return;
    }
    pending.reason = reason;
    phase = "reverting";
    writeRule(before, pending.restore);
  }

  function readState(rows) {
    if (!busy || writer.running)
      return;
    const current = rows.find(o => o.name === pending.name);
    if (phase === "preparing") {
      if (!current) {
        finish("The display is no longer connected.");
        return;
      }
      const issue = Display.issue(rows, Object.assign({}, current, pending.changes));
      if (issue) {
        finish(issue);
        return;
      }
      pending.before = current;
      const restore = {disabled: current.disabled};
      if (!current.disabled) {
        for (const key of ["mode", "scale", "x", "y", "transform", "mirror"])
          restore[key] = current[key];
        for (const key of ["tenBit", "vrr"]) {
          if (key in pending.changes)
            restore[key] = current[key];
        }
      }
      pending.restore = restore;
      phase = "applying";
      writeRule(current, pending.changes);
    } else if (phase === "applying") {
      if (Display.matches(current, pending.changes)) {
        secondsLeft = 15;
        deadline = Date.now() + secondsLeft * 1000;
        phase = "confirming";
      } else if (++checks >= 5) {
        revert("Hyprland did not apply all the requested settings.");
      }
    } else if (phase === "reverting") {
      if (Display.matches(current, pending.restore)) {
        applied(pending.name);
        finish((pending.reason ? pending.reason + " " : "") + "Previous display settings restored.");
      } else if (++checks >= 5) {
        finish("Hyprland could not restore all the previous display settings.");
      }
    }
  }

  onWatchingChanged: if (watching) refresh()

  Timer {
    interval: root.busy && !root.confirming ? 350 : 2000
    running: root.watching || root.busy
    repeat: true
    onTriggered: root.refresh()
  }

  // The timer belongs to the session, even if the drawer or its output disappears.
  Timer {
    interval: 200
    running: root.confirming
    repeat: true
    onTriggered: {
      root.secondsLeft = Math.max(0, Math.ceil((root.deadline - Date.now()) / 1000));
      if (root.secondsLeft === 0)
        root.revert();
    }
  }

  Process {
    id: reader
    command: ["hyprctl", "-j", "monitors", "all"]
    stdout: StdioCollector { id: inventory }
    stderr: StdioCollector { id: readError }
    onExited: code => {
      try {
        if (code !== 0)
          throw Error(readError.text.trim() || "Could not read displays.");
        const rows = Display.fromHyprland(JSON.parse(inventory.text));
        if (JSON.stringify(rows) !== JSON.stringify(root.outputs))
          root.outputs = rows;
        root.readState(rows);
      } catch (error) {
        if (root.phase === "applying" || root.confirming)
          root.revert(String(error));
        else if (root.phase !== "reverting" || ++root.checks >= 5)
          root.finish(root.phase === "reverting" ? "Could not verify the restored display settings." : String(error));
      }
    }
  }

  Process {
    id: writer
    stdout: StdioCollector { id: response }
    stderr: StdioCollector { id: writeError }
    onExited: code => {
      if (code !== 0 || response.text.trim() !== "ok") {
        const error = writeError.text.trim() || response.text.trim() || "Hyprland rejected the change.";
        if (root.phase === "applying")
          root.revert(error);
        else
          root.finish("Could not restore the previous display settings. " + error);
        return;
      }
      root.refresh();
    }
  }
}
