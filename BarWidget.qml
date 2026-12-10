import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons
import qs.Commons as Commons

// Bar entry point: a waveform button (distinct from the stock microphone
// widget) opening a settings popup anchored to this widget, like the
// popups of the built-in bar plugins. Sizing and alignment come from
// BarIconButton, so the button takes the standard icon slot anywhere the
// bar can be placed. The menu header is fixed; the option cards below it
// scroll when the screen forces the popup shorter than its content.
BarWidget {
  id: root
  moduleName: "io.github.ax1g.freewhisper"

  readonly property string scriptPath: Quickshell.env("HOME") + "/.local/bin/freewhisper"

  property bool popupOpen: false
  readonly property bool opened: popupOpen

  // Popout contract: the bar and PopupCard call close() on the owner to
  // dismiss; without it the popup's own open binding gets severed instead.
  function open() { popupOpen = true }
  function close() { popupOpen = false }

  property bool clipboardOn: false
  property string modelName: "base"
  property string typingMethod: "argv"
  property bool micMuted: false
  property bool baseInstalled: false
  property bool smallInstalled: false
  readonly property bool selectedInstalled: modelName === "small" ? smallInstalled : baseInstalled

  // One shared card rhythm: every option card uses the same padding,
  // caption gap and height so the stack reads as a single fixed layout.
  readonly property int cardPadding: Style.space(12)
  readonly property int cardHeight: Style.space(80)

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function rereadSettings() {
    try {
      var data = JSON.parse(settingsReader.text() || "{}")
      root.clipboardOn = data.clipboard === true
      root.modelName = data.model === "small" ? "small" : "base"
      root.typingMethod = data.typing === "stdin" ? "stdin" : "argv"
    } catch (e) {
    }
  }

  function refreshMic() {
    if (!micQueryProcess.running) micQueryProcess.running = true
  }

  function refreshModels() {
    if (!baseInstalledProcess.running) baseInstalledProcess.running = true
    if (!smallInstalledProcess.running) smallInstalledProcess.running = true
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Component.onCompleted: root.rereadSettings()

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: String.fromCodePoint(0xF147D)
    active: root.popupOpen
    tooltipText: "FreeWhisper"
    onPressed: function(b) {
      if (b === Qt.MiddleButton) {
        if (!micToggleProcess.running) micToggleProcess.running = true
      } else {
        root.popupOpen = !root.popupOpen
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(280))
    contentHeight: popup.fittedContentHeight(column.implicitHeight + headerRow.implicitHeight + Style.space(36))
    onOpenChanged: if (open) { root.rereadSettings(); root.refreshMic(); root.refreshModels() }

    Item {
      anchors.fill: parent

      Row {
        id: headerRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(10)

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: String.fromCodePoint(0xF147D)
          textFormat: Text.PlainText
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.displayLarge
          color: Commons.Color.accent
        }

        Column {
          spacing: Style.space(2)
          anchors.verticalCenter: parent.verticalCenter

          Text {
            text: "FreeWhisper"
            textFormat: Text.PlainText
            color: root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }

          Text {
            text: "v1.0.0"
            textFormat: Text.PlainText
            color: Util.alpha(root.bar.foreground, 0.55)
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.caption
          }
        }
      }

      Item {
        id: repoLink
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: Style.space(2)
        width: Style.space(24)
        height: Style.space(24)

        Text {
          anchors.centerIn: parent
          text: String.fromCodePoint(0xF0327)
          textFormat: Text.PlainText
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.body
          color: repoLinkArea.containsMouse ? Commons.Color.accent : Util.alpha(root.bar.foreground, 0.6)
        }

        MouseArea {
          id: repoLinkArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          ToolTip.text: strings.t("settings.repoLink")
          ToolTip.delay: 300
          ToolTip.visible: containsMouse
          onClicked: Qt.openUrlExternally("https://github.com/ax1g/freewhisper")
        }
      }

      Item {
        id: resetBtn
        anchors.right: repoLink.left
        anchors.rightMargin: Style.space(2)
        anchors.top: parent.top
        anchors.topMargin: Style.space(2)
        width: Style.space(24)
        height: Style.space(24)

        Text {
          anchors.centerIn: parent
          text: String.fromCodePoint(0xF0709)
          textFormat: Text.PlainText
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.body
          color: resetBtnArea.containsMouse ? Commons.Color.accent : Util.alpha(root.bar.foreground, 0.6)
        }

        MouseArea {
          id: resetBtnArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          ToolTip.text: strings.t("settings.reset")
          ToolTip.delay: 300
          ToolTip.visible: containsMouse
          onClicked: resetProcess.running = true
        }
      }

      PanelSeparator {
        id: headerSeparator
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: headerRow.bottom
        anchors.topMargin: Style.space(12)
        foreground: root.bar.foreground
      }

      Flickable {
        id: list
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.top: headerSeparator.bottom
        anchors.topMargin: Style.space(12)
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        Column {
          id: column
          width: parent.width
          spacing: Style.space(12)

          Item {
            width: parent.width
            height: root.cardHeight

            Rectangle {
              anchors.fill: parent
              radius: Style.cornerRadius
              color: Util.alpha(root.bar.foreground, micCardArea.containsMouse ? 0.12 : 0.06)
              border.width: Math.max(1, Style.space(1))
              border.color: Util.alpha(root.bar.foreground, 0.14)
            }

            MouseArea {
              id: micCardArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: if (!micToggleProcess.running) micToggleProcess.running = true
            }

            Text {
              id: micIcon
              anchors.left: parent.left
              anchors.leftMargin: root.cardPadding
              anchors.baseline: micLabel.baseline
              anchors.baselineOffset: Style.space(2)
              text: String.fromCodePoint(root.micMuted ? 0xF036D : 0xF036C)
              textFormat: Text.PlainText
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              color: Commons.Color.accent
            }

            Text {
              id: micLabel
              anchors.left: micIcon.right
              anchors.leftMargin: Style.space(8)
              anchors.right: micValue.left
              anchors.rightMargin: Style.space(10)
              anchors.top: parent.top
              anchors.topMargin: root.cardPadding
              text: strings.t("settings.microphone")
              textFormat: Text.PlainText
              elide: Text.ElideRight
              maximumLineCount: 1
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.body
              font.bold: true
              color: root.bar.foreground
            }

            Text {
              anchors.left: parent.left
              anchors.leftMargin: root.cardPadding
              anchors.right: parent.right
              anchors.rightMargin: root.cardPadding
              anchors.top: micLabel.bottom
              anchors.topMargin: Style.space(6)
              text: strings.t("settings.captionMic")
              textFormat: Text.PlainText
              wrapMode: Text.Wrap
              maximumLineCount: 2
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              color: Util.alpha(root.bar.foreground, 0.55)
            }

            Text {
              id: micValue
              anchors.right: parent.right
              anchors.rightMargin: root.cardPadding
              anchors.top: parent.top
              anchors.topMargin: root.cardPadding
              text: root.micMuted ? strings.t("settings.muted") : strings.t("settings.live")
              textFormat: Text.PlainText
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.body
              font.bold: true
              color: Commons.Color.accent
            }
          }

          Item {
            width: parent.width
            height: root.cardHeight

            Rectangle {
              anchors.fill: parent
              radius: Style.cornerRadius
              color: Util.alpha(root.bar.foreground, clipboardCardArea.containsMouse ? 0.12 : 0.06)
              border.width: Math.max(1, Style.space(1))
              border.color: Util.alpha(root.bar.foreground, 0.14)
            }

            MouseArea {
              id: clipboardCardArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: if (!clipboardToggleProcess.running) clipboardToggleProcess.running = true
            }

            Text {
              id: clipboardIcon
              anchors.left: parent.left
              anchors.leftMargin: root.cardPadding
              anchors.baseline: clipboardLabel.baseline
              anchors.baselineOffset: Style.space(2)
              text: String.fromCodePoint(0xF02DA)
              textFormat: Text.PlainText
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              color: Commons.Color.accent
            }

            Text {
              id: clipboardLabel
              anchors.left: clipboardIcon.right
              anchors.leftMargin: Style.space(8)
              anchors.right: clipboardValue.left
              anchors.rightMargin: Style.space(10)
              anchors.top: parent.top
              anchors.topMargin: root.cardPadding
              text: strings.t("settings.clipboard")
              textFormat: Text.PlainText
              elide: Text.ElideRight
              maximumLineCount: 1
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.body
              font.bold: true
              color: root.bar.foreground
            }

            Text {
              anchors.left: parent.left
              anchors.leftMargin: root.cardPadding
              anchors.right: parent.right
              anchors.rightMargin: root.cardPadding
              anchors.top: clipboardLabel.bottom
              anchors.topMargin: Style.space(6)
              text: root.clipboardOn ? strings.t("settings.captionClipboardOn") : strings.t("settings.captionClipboardOff")
              textFormat: Text.PlainText
              wrapMode: Text.Wrap
              maximumLineCount: 2
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              color: Util.alpha(root.bar.foreground, 0.55)
            }

            Text {
              id: clipboardValue
              anchors.right: parent.right
              anchors.rightMargin: root.cardPadding
              anchors.top: parent.top
              anchors.topMargin: root.cardPadding
              text: root.clipboardOn ? strings.t("settings.on") : strings.t("settings.off")
              textFormat: Text.PlainText
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.body
              font.bold: true
              color: Commons.Color.accent
            }
          }

          Item {
            width: parent.width
            height: root.cardHeight

            Rectangle {
              anchors.fill: parent
              radius: Style.cornerRadius
              color: Util.alpha(root.bar.foreground, modelCardArea.containsMouse ? 0.12 : 0.06)
              border.width: Math.max(1, Style.space(1))
              border.color: Util.alpha(root.bar.foreground, 0.14)
            }

            MouseArea {
              id: modelCardArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (installModelProcess.running) return
                if (!root.selectedInstalled) {
                  installModelProcess.running = true
                } else if (!modelCycleProcess.running) {
                  modelCycleProcess.running = true
                }
              }
            }

            Text {
              id: modelIcon
              anchors.left: parent.left
              anchors.leftMargin: root.cardPadding
              anchors.baseline: modelLabel.baseline
              anchors.baselineOffset: Style.space(2)
              text: String.fromCodePoint(0xF09D1)
              textFormat: Text.PlainText
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              color: Commons.Color.accent
            }

            Text {
              id: modelLabel
              anchors.left: modelIcon.right
              anchors.leftMargin: Style.space(8)
              anchors.right: modelValue.left
              anchors.rightMargin: Style.space(10)
              anchors.top: parent.top
              anchors.topMargin: root.cardPadding
              text: strings.t("settings.model")
              textFormat: Text.PlainText
              elide: Text.ElideRight
              maximumLineCount: 1
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.body
              font.bold: true
              color: root.bar.foreground
            }

            Text {
              id: modelCaption
              anchors.left: parent.left
              anchors.leftMargin: root.cardPadding
              anchors.right: parent.right
              anchors.rightMargin: root.cardPadding
              anchors.top: modelLabel.bottom
              anchors.topMargin: Style.space(6)
              textFormat: Text.PlainText
              wrapMode: Text.Wrap
              maximumLineCount: 2
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              color: Util.alpha(root.bar.foreground, 0.55)
              text: (root.modelName === "small" ? strings.t("settings.captionModelSmall") : strings.t("settings.captionModelBase"))
                + " ["
                + (installModelProcess.running ? strings.t("settings.downloading")
                  : (root.selectedInstalled ? strings.t("settings.installed") : strings.t("settings.notInstalled")))
                + "]"
            }

            Text {
              id: modelValue
              anchors.right: parent.right
              anchors.rightMargin: root.cardPadding
              anchors.top: parent.top
              anchors.topMargin: root.cardPadding
              text: root.modelName === "small" ? strings.t("settings.small") : strings.t("settings.base")
              textFormat: Text.PlainText
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.body
              font.bold: true
              color: Commons.Color.accent
            }
          }

          Item {
            width: parent.width
            height: root.cardHeight

            Rectangle {
              anchors.fill: parent
              radius: Style.cornerRadius
              color: Util.alpha(root.bar.foreground, typingCardArea.containsMouse ? 0.12 : 0.06)
              border.width: Math.max(1, Style.space(1))
              border.color: Util.alpha(root.bar.foreground, 0.14)
            }

            MouseArea {
              id: typingCardArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: if (!typingToggleProcess.running) typingToggleProcess.running = true
            }

            Text {
              id: typingIcon
              anchors.left: parent.left
              anchors.leftMargin: root.cardPadding
              anchors.baseline: typingLabel.baseline
              anchors.baselineOffset: Style.space(2)
              text: String.fromCodePoint(0xF030C)
              textFormat: Text.PlainText
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              color: Commons.Color.accent
            }

            Text {
              id: typingLabel
              anchors.left: typingIcon.right
              anchors.leftMargin: Style.space(8)
              anchors.right: typingValue.left
              anchors.rightMargin: Style.space(10)
              anchors.top: parent.top
              anchors.topMargin: root.cardPadding
              text: strings.t("settings.typing")
              textFormat: Text.PlainText
              elide: Text.ElideRight
              maximumLineCount: 1
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.body
              font.bold: true
              color: root.bar.foreground
            }

            Text {
              anchors.left: parent.left
              anchors.leftMargin: root.cardPadding
              anchors.right: parent.right
              anchors.rightMargin: root.cardPadding
              anchors.top: typingLabel.bottom
              anchors.topMargin: Style.space(6)
              text: root.typingMethod === "stdin" ? strings.t("settings.typingHint") : strings.t("settings.typingHintArgv")
              textFormat: Text.PlainText
              wrapMode: Text.Wrap
              maximumLineCount: 2
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              color: Util.alpha(root.bar.foreground, 0.55)
            }

            Text {
              id: typingValue
              anchors.right: parent.right
              anchors.rightMargin: root.cardPadding
              anchors.top: parent.top
              anchors.topMargin: root.cardPadding
              text: root.typingMethod
              textFormat: Text.PlainText
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.body
              font.bold: true
              color: Commons.Color.accent
            }
          }
        }
      }

    }
  }

  FileView {
    id: settingsReader
    path: Quickshell.env("HOME") + "/.config/freewhisper/settings.json"
    printErrors: false
    preload: false
    blockAllReads: true
  }

  FileView {
    id: settingsWatcher
    path: Quickshell.env("HOME") + "/.config/freewhisper/settings.json"
    watchChanges: true
    printErrors: false
    preload: false
    onFileChanged: {
      settingsWatcher.reload()
      settingsReader.reload()
      root.rereadSettings()
    }
  }

  Process {
    id: micQueryProcess
    command: ["pactl", "get-source-mute", "@DEFAULT_SOURCE@"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.micMuted = text.indexOf("yes") >= 0
    }
  }

  Process {
    id: micToggleProcess
    command: ["pactl", "set-source-mute", "@DEFAULT_SOURCE@", "toggle"]
    onExited: root.refreshMic()
  }

  Process {
    id: clipboardToggleProcess
    command: [root.scriptPath, "toggle-clipboard"]
  }

  Process {
    id: modelCycleProcess
    command: [root.scriptPath, "cycle-model"]
  }

  Process {
    id: baseInstalledProcess
    command: [root.scriptPath, "model-installed", "base"]
    onExited: function(code) { root.baseInstalled = code === 0 }
  }

  Process {
    id: smallInstalledProcess
    command: [root.scriptPath, "model-installed", "small"]
    onExited: function(code) { root.smallInstalled = code === 0 }
  }

  Process {
    id: installModelProcess
    command: [root.scriptPath, "install-model", root.modelName]
    onExited: function(code) { root.refreshModels() }
  }

  Process {
    id: typingToggleProcess
    command: [root.scriptPath, "toggle-typing"]
  }

  Process {
    id: resetProcess
    command: [root.scriptPath, "reset-settings"]
  }
}
