.pragma library

function fromHyprland(rows) {
  return rows.map(row => {
    const modes = (row.availableModes || []).map(mode => mode.replace(/Hz$/, ""));
    const current = row.width + "x" + row.height + "@" + Number(row.refreshRate).toFixed(2);
    if (!row.disabled && !modes.includes(current))
      modes.unshift(current);
    const source = rows.find(other => String(other.id) === String(row.mirrorOf) || other.name === row.mirrorOf);
    return {
      name: row.name, model: row.model || row.name, modes,
      mode: row.disabled ? modes[0] || "preferred" : current,
      x: row.x, y: row.y, scale: row.scale > 0 ? row.scale : 1,
      scales: row.availableScales || [], transform: row.transform || 0,
      mirror: source?.name || "", disabled: row.disabled,
      vrr: !!row.vrr, vrrCapable: !!row.hardwareDetails?.vrrCapable,
      tenBit: (row.currentFormat || "").includes("2101010")
    };
  });
}

function size(output) {
  const dimensions = output.mode.split("@")[0].split("x").map(Number);
  if (output.transform % 2)
    dimensions.reverse();
  return { w: Math.round((dimensions[0] || 1) / output.scale), h: Math.round((dimensions[1] || 1) / output.scale) };
}

function scaleChoices(output, mode) {
  const size = mode.split("@")[0];
  if (size === output.mode.split("@")[0] && output.scales.length)
    return [...new Set([...output.scales, output.scale])].sort((a, b) => a - b);
  const pixels = size.split("x").map(Number);
  return [...new Set([0.5, 0.75, 1, 1.25, 1.5, 1.75, 2, 2.5, 3, 4, output.scale])]
    .filter(scale => pixels.every(px => Math.abs(px / scale - Math.round(px / scale)) < 0.001))
    .sort((a, b) => a - b);
}

function snap(value, length, edges, tolerance) {
  let distance = tolerance;
  let best = value;
  for (const edge of edges) {
    for (const start of [edge, edge - length]) {
      if (Math.abs(start - value) < distance) {
        best = start;
        distance = Math.abs(start - value);
      }
    }
  }
  return Math.round(best);
}

function issue(outputs, next) {
  const others = outputs.filter(o => o.name !== next.name && !o.disabled && !o.mirror);
  const followers = outputs.some(o => !o.disabled && o.mirror === next.name);
  if ((next.disabled || next.mirror) && (!others.length || followers))
    return followers ? "Another display mirrors this output." : "Keep one extended display enabled.";
  if (next.disabled)
    return "";
  if (next.mode !== "preferred" && !next.modes.includes(next.mode))
    return "Choose a mode supported by this display.";
  if (next.mirror)
    return others.some(o => o.name === next.mirror) ? "" : "Choose an available mirror source.";
  if (!Number.isInteger(next.x) || !Number.isInteger(next.y))
    return "Enter whole numbers for X and Y.";
  const box = size(next);
  for (const other of others) {
    const side = size(other);
    if (next.x < other.x + side.w && next.x + box.w > other.x && next.y < other.y + side.h && next.y + box.h > other.y)
      return "Move the display so the extended desktops do not overlap.";
  }
  return "";
}

function rule(output, changes) {
  const next = Object.assign({}, output, changes);
  // Pass a single argv entry to hyprctl. Serialize the connector names as Lua strings.
  const fields = { output: output.name, disabled: next.disabled };
  if (!next.disabled) {
    fields.mode = next.mode;
    fields.position = next.x + "x" + next.y;
    fields.scale = String(next.scale);
    fields.transform = next.transform;
    fields.mirror = next.mirror;
    if ("tenBit" in changes || output.tenBit)
      fields.bitdepth = next.tenBit ? 10 : 8;
    if ("vrr" in changes || output.vrr)
      fields.vrr = next.vrr ? 1 : 0;
  }
  return "hl.monitor({" + Object.entries(fields).map(([key, value]) => key + "=" + JSON.stringify(value)).join(",") + "})";
}

function matches(output, changes) {
  if (!output)
    return false;
  if (changes.disabled)
    return output.disabled;
  return Object.entries(changes).every(([key, value]) => {
    if ((key === "x" || key === "y") && output.mirror)
      return true;
    return key === "scale" ? Math.abs(output.scale - value) < 0.005 : output[key] === value;
  });
}
