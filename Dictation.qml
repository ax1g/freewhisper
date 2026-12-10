import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "DictationModel.js" as Model

// The voice-typing card: a floating overlay at the bottom
// centre, the same place the volume OSD sits. SUPER + H opens it already
// recording; SUPER + H again, or the mic button, stops and transcribes.
// While recording, live input peaks from PipeWire drive the waveform.
//
// The card never takes keyboard focus (WlrKeyboardFocus.None), so the text
// lands in the window that had focus before dictation started, and its input
// region is masked to the card so only the buttons receive clicks.
Item {
  id: root

  readonly property string home: Quickshell.env("HOME")
  readonly property string scriptPath: home + "/.local/bin/freewhisper"

  property bool opened: false
  property string mode: ""
  property string transcript: ""
  property string message: ""
  property string elapsed: "0:00"
  property bool demo: false
  property real since: 0
  property int recorderPid: 0
  property string lastStateJson: ""

  readonly property bool recording: mode === "recording"
  readonly property bool busy: mode === "transcribing" || mode === "preparing"
  readonly property bool finished: mode === "done"
  readonly property bool failed: mode === "error"

  readonly property var audioSource: Pipewire.defaultAudioSource
  property real peakValue: 0
  property real level: 0
  property var bars: []
  property int dotPhase: 0

  readonly property color textColor: Commons.Color.popups.text
  readonly property color dimColor: Util.alpha(root.textColor, 0.6)
  readonly property color accent: Commons.Color.accent
  readonly property color urgentColor: Commons.Color.urgent

  readonly property int pad: Style.space(12)
  readonly property int gap: Style.space(10)
  readonly property int micSize: Style.space(36)
  readonly property int controlSize: Style.space(36)
  readonly property int cardWidth: Style.space(272)
  readonly property int cardHeight: Style.space(68)
  readonly property int waveHeight: Style.space(16)

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  readonly property string primaryLabel: {
    switch (root.mode) {
    case "recording": return strings.t("status.listening")
    case "transcribing": return strings.t("status.transcribing")
    case "preparing": return strings.t("status.preparing")
    case "done": return strings.t("status.inserted")
    case "empty": return strings.t("status.empty")
    default: return strings.t("status.error")
    }
  }

  readonly property string secondaryLabel: {
    if (root.failed) return root.message
    if (root.finished) return root.message.length > 0 ? root.message : root.transcript
    if (root.mode === "recording") return strings.t("hint.listening")
    if (root.mode === "empty") return strings.t("hint.empty")
    if (root.mode === "preparing") return strings.t("status.downloading")
    return ""
  }

  readonly property string stateGlyph: {
    if (root.finished) return "󰄬"
    if (root.failed) return "󰅖"
    return "󰍬"
  }

  readonly property color stateGlyphColor: {
    if (root.finished) return root.accent
    if (root.failed) return root.urgentColor
    return Util.alpha(root.textColor, 0.7)
  }

  function emptyBars() {
    var values = []
    for (var i = 0; i < 26; i++) values.push(0.06)
    return values
  }

  function stepWave() {
    if (root.bars.length === 0) root.bars = root.emptyBars()
    var next = root.bars.slice(1)
    var value
    if (root.demo || !root.audioSource) {
      var t = Date.now() / 260
      value = 0.18 + 0.32 * Math.abs(Math.sin(t + next.length * 0.35)) + 0.16 * Math.abs(Math.sin(t * 1.9))
    } else {
      var peak = root.peakValue
      // Peaks are on PipeWire's cubic scale; map -45..-15 dBFS to 0..1 so
      // silence sits at the baseline instead of half height.
      var target = peak > 0 ? Math.max(0, Math.min(1, (60 * Math.log(peak) / Math.LN10 + 45) / 30)) : 0
      root.level = Math.max(target, root.level * 0.72)
      value = root.level
    }
    if (root.demo) root.level = Math.max(0.12, Math.min(1, value))
    next.push(Math.min(1, value))
    root.bars = next
  }

  function open(payloadJson) {
    var next = Model.parse(payloadJson)
    root.mode = next.mode
    root.transcript = next.text
    root.message = next.message
    root.since = next.since > 0 ? next.since : Date.now()
    root.recorderPid = next.pid
    root.demo = next.demo
    root.peakValue = 0
    root.level = 0
    root.bars = root.emptyBars()
    root.elapsed = "0:00"
    root.opened = true

    if (next.mode === "recording") {
      root.elapsed = Model.elapsedLabel(Date.now() - root.since)
      autoHide.stop()
    } else if (next.mode === "transcribing" || next.mode === "preparing") {
      autoHide.stop()
    } else {
      autoHide.interval = next.mode === "done" ? 1000 : next.mode === "error" ? 5200 : 2400
      autoHide.restart()
    }

    // Previews only exist for inspection: close them after a couple of
    // seconds instead of waiting for a script transition that never comes.
    if (next.demo) {
      autoHide.interval = 2000
      autoHide.restart()
    }
  }

  function close() {
    root.opened = false
    root.mode = ""
    root.transcript = ""
    root.message = ""
    root.demo = false
    root.recorderPid = 0
    autoHide.stop()
  }

  // State arrives through the private runtime state file, not process
  // arguments, so transcripts never appear in another process's cmdline.
  function applyStateText(raw) {
    var trimmed = (raw || "").trim()
    if (trimmed.length === 0 || trimmed === root.lastStateJson) return
    root.lastStateJson = trimmed
    var data
    try {
      data = JSON.parse(trimmed)
    } catch (e) {
      return
    }
    if (!data || data.state === "closed") {
      root.close()
      return
    }
    var written = Number(data.written) || 0
    if (written > 0 && Date.now() - written > 15000 && data.state !== "recording") {
      root.close()
      return
    }
    root.open(trimmed)
  }

  function invoke(argument) {
    if (actionProcess.running) return
    actionProcess.command = [root.scriptPath, argument]
    actionProcess.running = true
  }

  Component.onCompleted: {
    root.bars = root.emptyBars()
    root.applyStateText(stateReader.text())
  }

  Timer {
    id: autoHide
    repeat: false
    onTriggered: root.close()
  }

  Timer {
    interval: 250
    repeat: true
    running: root.opened && root.recording
    onTriggered: root.elapsed = Model.elapsedLabel(Date.now() - root.since)
  }

  Timer {
    interval: 60
    repeat: true
    running: root.opened && (root.recording || root.demo)
    onTriggered: root.stepWave()
  }

  Timer {
    interval: 90
    repeat: true
    running: root.opened && root.busy && !Style.reduceMotion
    onTriggered: root.dotPhase = (root.dotPhase + 1) % 10
  }

  // A recorder killed outside the script (shell restart, OOM) leaves the card
  // claiming to listen. Poll the pid the script handed over.
  Timer {
    interval: 2500
    repeat: true
    running: root.opened && root.recording && !root.demo && root.recorderPid > 0
    onTriggered: {
      aliveProcess.command = ["kill", "-0", String(root.recorderPid)]
      aliveProcess.running = true
    }
  }

  Process {
    id: aliveProcess
    onExited: function(code) {
      if (code !== 0 && root.recording) root.close()
    }
  }

  Process {
    id: actionProcess
  }

  FileView {
    id: stateReader
    path: (Quickshell.env("XDG_RUNTIME_DIR") || "") + "/freewhisper/state.json"
    printErrors: false
    preload: false
    blockAllReads: true
  }

  FileView {
    id: stateWatcher
    path: (Quickshell.env("XDG_RUNTIME_DIR") || "") + "/freewhisper/state.json"
    watchChanges: true
    printErrors: false
    preload: false
    onFileChanged: {
      stateWatcher.reload()
      stateReader.reload()
      root.applyStateText(stateReader.text())
    }
  }

  // Locking the session clears any displayed transcript at once.
  Timer {
    interval: 3000
    repeat: true
    running: root.opened
    onTriggered: if (!lockProcess.running) lockProcess.running = true
  }

  Process {
    id: lockProcess
    command: ["loginctl", "show-session", Quickshell.env("XDG_SESSION_ID") || "self", "-p", "LockedHint", "--value"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (text.trim() === "yes" && root.opened) { root.invoke("cancel"); root.close() }
    }
  }

  PwObjectTracker {
    objects: root.audioSource ? [root.audioSource] : []
  }

  PwNodePeakMonitor {
    id: peakMonitor
    node: root.audioSource
    enabled: root.opened && root.recording && !root.demo && !!root.audioSource
    onPeakChanged: root.peakValue = peak
  }

  ShellIpc {
    target: "freewhisper"
    function show(payloadJson: string): string {
      root.open(payloadJson)
      return "ok"
    }
    function close(): string {
      root.close()
      return "ok"
    }
    function state(): string {
      return root.opened ? root.mode : "closed"
    }
    function ping(): string {
      return "ok"
    }
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    shownKeyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "freewhisper"
    mask: root.opened ? cardMask : emptyMask

    Region {
      id: emptyMask
    }

    Region {
      id: cardMask
      item: card
    }

    BorderSurface {
      id: card
      width: root.cardWidth
      height: root.cardHeight
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: Style.space(67)
      color: Util.alpha(Commons.Color.background, 0.97)
      borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Math.max(1, Style.space(2)))
      radius: Style.cornerRadius

      // ---------------------------------------------------------- mic badge
      Item {
        id: micBadge
        width: root.micSize
        height: root.micSize
        anchors.left: parent.left
        anchors.leftMargin: root.pad
        anchors.verticalCenter: parent.verticalCenter

        Rectangle {
          anchors.fill: parent
          radius: width / 2
          color: "transparent"
          border.width: Math.max(1, Style.space(2))
          border.color: Util.alpha(root.accent, root.recording ? 0.18 + 0.5 * root.level : 0.16)
        }

        Rectangle {
          anchors.fill: parent
          anchors.margins: Math.max(1, Style.space(2))
          radius: width / 2
          color: Util.alpha(root.accent, root.recording ? 0.16 : 0.08)
        }

        Text {
          anchors.centerIn: parent
          text: "󰍬"
          textFormat: Text.PlainText
          font.family: Style.font.family
          font.pixelSize: Math.round(Style.font.display * 0.9)
          color: root.recording ? root.accent : Util.alpha(root.textColor, 0.75)
        }
      }

      // ------------------------------------------------------------ readout
      Column {
        id: readout
        anchors.left: micBadge.right
        anchors.leftMargin: root.gap
        anchors.right: controls.left
        anchors.rightMargin: root.gap
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.busy ? Style.space(1) : Style.space(3)

        Item {
          width: parent.width
          height: Style.space(18)

          Text {
            id: primaryText
            anchors.left: root.recording ? elapsedText.right : parent.left
            anchors.leftMargin: root.recording ? Style.space(6) : 0
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width - (elapsedText.visible ? elapsedText.implicitWidth + Style.space(10) : 0))
            text: root.primaryLabel
            textFormat: Text.PlainText
            elide: Text.ElideRight
            maximumLineCount: 1
            font.family: Style.font.family
            font.pixelSize: root.recording ? Style.font.body : Style.font.title
            font.bold: !root.recording
            color: root.failed ? root.urgentColor : (root.recording ? root.dimColor : root.textColor)
          }

          Text {
            id: elapsedText
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            visible: root.recording
            text: root.elapsed
            textFormat: Text.PlainText
            font.family: Style.font.family
            font.pixelSize: Style.font.title
            font.bold: true
            color: root.textColor
          }
        }


        Item {
          width: parent.width
          height: (root.finished || root.failed) ? 0 : (root.busy ? Style.space(12) : root.waveHeight)

          Row {
            visible: root.recording || root.demo
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(3)

            Repeater {
              model: root.bars

              Rectangle {
                readonly property real value: Math.max(0.04, Math.min(1, modelData))
                width: Math.max(2, Style.space(2))
                height: Math.round(Style.space(3) + value * (root.waveHeight - Style.space(3)))
                radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                color: Util.alpha(root.accent, 0.95)
              }
            }
          }

          Row {
            visible: root.busy
            anchors.left: parent.left
            anchors.leftMargin: Style.space(6)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(5)

            Repeater {
              model: 3

              Rectangle {
                width: Style.space(5)
                height: width
                radius: width / 2
                color: root.accent
                y: Style.space(5) - Math.max(0, Math.sin((root.dotPhase / 10 + index / 3) * Math.PI * 2)) * Style.space(3)
              }
            }
          }

          Text {
            visible: !root.recording && !root.busy && !root.demo && !root.finished && !root.failed
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.stateGlyph
            textFormat: Text.PlainText
            font.family: Style.font.family
            font.pixelSize: Style.font.title
            color: root.stateGlyphColor
          }
        }

        Text {
          width: parent.width
          text: root.secondaryLabel
          textFormat: Text.PlainText
          visible: text.length > 0
          elide: Text.ElideRight
          maximumLineCount: 1
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          color: root.failed ? Util.alpha(root.urgentColor, 0.9) : root.dimColor
        }
      }

      // ----------------------------------------------------------- controls
      Column {
        id: controls
        width: root.controlSize
        anchors.right: parent.right
        anchors.rightMargin: root.pad
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(6)

        Item {
          width: root.controlSize
          height: root.controlSize
          visible: root.recording

          Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: stopArea.containsMouse ? Util.alpha(root.accent, 0.85) : root.accent
          }

          Text {
            anchors.centerIn: parent
            text: "󰓛"
            textFormat: Text.PlainText
            font.family: Style.font.family
            font.pixelSize: Style.font.iconLarge
            color: Commons.Color.background
          }

          MouseArea {
            id: stopArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.invoke("stop")
          }
        }

        Item {
          width: root.controlSize
          height: root.controlSize
          visible: root.busy

          Text {
            anchors.centerIn: parent
            text: "󰝲"
            textFormat: Text.PlainText
            font.family: Style.font.family
            font.pixelSize: Style.font.iconLarge
            color: Util.alpha(root.accent, 0.85)
            transformOrigin: Item.Center

            RotationAnimation on rotation {
              running: root.busy && !Style.reduceMotion
              from: 0
              to: 360
              duration: Math.max(1, Style.duration(1000))
              loops: Animation.Infinite
            }
          }
        }

        Item {
          width: root.controlSize
          height: root.controlSize
          visible: root.finished || root.failed

          Text {
            anchors.centerIn: parent
            text: root.stateGlyph
            textFormat: Text.PlainText
            font.family: Style.font.family
            font.pixelSize: Style.font.iconLarge
            color: root.stateGlyphColor
          }
        }

      }

    }
  }
}
