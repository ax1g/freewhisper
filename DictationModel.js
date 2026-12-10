.pragma library

// Overlay state for freewhisper. The script writes one JSON payload per
// transition to a private state file; everything here is a pure function
// of that payload so the card never has to trust it.

var knownModes = ({
  recording: true,
  transcribing: true,
  preparing: true,
  done: true,
  empty: true,
  error: true
})

function clean(value, limit) {
  if (typeof value !== "string") return ""
  return value
    .replace(/[\u0000-\u001f\u007f]/g, " ")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, limit)
}

function finite(value) {
  var number = Number(value)
  return isFinite(number) ? number : 0
}

function normalize(payload) {
  var data = payload && typeof payload === "object" ? payload : {}
  var mode = typeof data.state === "string" && knownModes[data.state] ? data.state : "error"
  return {
    mode: mode,
    text: clean(data.text, 240),
    message: clean(data.message, 160),
    since: Math.max(0, finite(data.since)),
    pid: Math.max(0, Math.floor(finite(data.pid))),
    demo: data.demo === true,
    written: finite(data.written)
  }
}

function parse(raw) {
  try {
    return normalize(JSON.parse(raw || "{}"))
  } catch (e) {
    return normalize({})
  }
}

// Recording time as "0:07", "12:03". Whole seconds, never negative.
function elapsedLabel(milliseconds) {
  var total = Math.max(0, Math.floor(finite(milliseconds) / 1000))
  var minutes = Math.floor(total / 60)
  var seconds = total % 60
  return minutes + ":" + (seconds < 10 ? "0" : "") + seconds
}
