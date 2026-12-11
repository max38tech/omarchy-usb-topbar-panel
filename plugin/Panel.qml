import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Panel {
  id: root
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property color surface: Commons.Color.popups.background
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  property var devices: []
  property bool showHubs: false
  property bool refreshing: false

  readonly property string pluginDir: Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "").replace(/\/$/, "")
  readonly property string scriptPath: pluginDir + "/usb-list.py"
  readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
  readonly property string cachePath: runtimeDir + "/omarchy-usb-devices.json"

  FileView {
    id: cacheFile
    path: root.cachePath
    watchChanges: true
    printErrors: false
    onLoaded: root.loadFromText(text())
    onFileChanged: reload()
  }

  function loadFromText(rawText) {
    if (!rawText) return
    try {
      root.devices = JSON.parse(rawText)
    } catch (e) {
      console.error("JSON parse error:", e)
    }
  }

  readonly property var userDevices: {
    var list = []
    for (var i = 0; i < devices.length; i++) {
      if (!devices[i].is_root_hub) list.push(devices[i])
    }
    return list
  }

  readonly property var displayedDevices: showHubs ? devices : userDevices

  readonly property bool hasStorageDevice: {
    for (var i = 0; i < devices.length; i++) {
      if (devices[i].category === "storage") return true
    }
    return false
  }

  readonly property string tooltipStatus: {
    var count = userDevices.length
    var ports = []
    for (var i = 0; i < userDevices.length; i++) {
      if (userDevices[i].serial_port_str) {
        ports.push(userDevices[i].serial_port_str)
      }
    }
    var status = count + " USB device" + (count === 1 ? "" : "s") + " connected"
    if (ports.length > 0) {
      status += " (" + ports.join(", ") + ")"
    }
    return status
  }

  function open() {
    root.controller.show()
    refresh()
  }

  function close() {
    root.controller.hide()
  }

  function toggle() {
    if (opened) close()
    else open()
  }

  function refresh() {
    refreshing = true
    fetchProc.running = true
  }

  function eject(devicePath) {
    if (ejectProc.running) return
    ejectProc.command = [root.scriptPath, "eject", devicePath]
    ejectProc.running = true
  }

  Process {
    id: fetchProc
    command: [root.scriptPath]
    stdout: StdioCollector {
      onStreamFinished: {
        root.refreshing = false
        if (text) root.loadFromText(text)
      }
    }
    onExited: root.refreshing = false
  }

  Process {
    id: ejectProc
    stdout: StdioCollector {
      onStreamFinished: root.refresh()
    }
  }

  Process {
    id: monitorProc
    command: ["udevadm", "monitor", "--udev", "--subsystem-match=usb"]
    running: true
    stdout: SplitParser {
      onRead: function(line) {
        udevTimer.restart()
      }
    }
  }

  Timer {
    id: udevTimer
    interval: 350
    repeat: false
    onTriggered: root.refresh()
  }

  Timer {
    interval: 8000
    repeat: true
    running: true
    onTriggered: root.refresh()
  }

  Component.onCompleted: {
    if (cacheFile.text()) root.loadFromText(cacheFile.text())
    refresh()
  }

  onOpenedChanged: {
    if (opened) {
      refresh()
      Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(440))
    contentHeight: panel.fittedContentHeight(mainColumn.implicitHeight + Style.space(24), Style.space(560))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent

      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        if (t === "r" || t === "R") root.refresh()
        else if (t === "h" || t === "H") root.showHubs = !root.showHubs
      }

      Flickable {
        id: panelFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: mainColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: mainColumn
          width: panelFlick.width
          spacing: Style.space(12)

          // Header Bar
          RowLayout {
            width: parent.width
            spacing: Style.space(10)

            ColumnLayout {
              Layout.fillWidth: true
              spacing: Style.space(2)

              Text {
                text: "USB Devices"
                font.family: root.fontFamily
                font.pixelSize: Style.font.title
                font.bold: true
                color: root.foreground
              }

              Text {
                text: root.tooltipStatus.toUpperCase()
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
                font.letterSpacing: 1.1
                color: root.dim
              }
            }

            PanelActionButton {
              iconText: root.showHubs ? "󰘦" : "󱊞"
              tooltipText: root.showHubs ? "Hide Root Hubs (H)" : "Show Root Hubs (H)"
              foreground: root.foreground
              fontFamily: root.fontFamily
              bordered: true
              onClicked: root.showHubs = !root.showHubs
            }

            PanelActionButton {
              iconText: "󰑐"
              tooltipText: root.refreshing ? "Scanning…" : "Refresh (R)"
              enabled: !root.refreshing
              foreground: root.foreground
              fontFamily: root.fontFamily
              bordered: true
              onClicked: root.refresh()
            }
          }

          PanelSeparator {
            width: parent.width
            foreground: root.foreground
          }

          Item {
            width: parent.width
            height: Style.space(80)
            visible: root.displayedDevices.length === 0

            Column {
              anchors.centerIn: parent
              spacing: Style.space(6)
              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "󱊞"
                font.family: root.fontFamily
                font.pixelSize: Style.font.display
                color: root.dim
              }
              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "No external USB devices detected"
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                color: root.dim
              }
            }
          }

          Repeater {
            model: root.displayedDevices

            delegate: Item {
              id: deviceRow
              width: mainColumn.width
              implicitHeight: rowLayout.implicitHeight + Style.space(14)

              readonly property var dev: modelData

              Rectangle {
                anchors.fill: parent
                radius: Style.cornerRadius
                color: mouseArea.containsMouse ? root.alpha(root.foreground, 0.08) : root.alpha(root.foreground, 0.03)
                border.width: 1
                border.color: root.alpha(root.foreground, 0.08)

                Behavior on color {
                  ColorAnimation { duration: 120 }
                }
              }

              MouseArea {
                id: mouseArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
              }

              RowLayout {
                id: rowLayout
                anchors.fill: parent
                anchors.margins: Style.space(10)
                spacing: Style.space(12)

                Rectangle {
                  Layout.preferredWidth: Style.space(40)
                  Layout.preferredHeight: Style.space(40)
                  Layout.alignment: Qt.AlignVCenter
                  radius: Style.cornerRadius
                  color: {
                    if (dev.serial_port_str) return root.alpha(Commons.Color.accent, 0.25)
                    if (dev.is_root_hub) return root.alpha(root.foreground, 0.05)
                    return root.alpha(Commons.Color.accent, 0.15)
                  }

                  Text {
                    anchors.centerIn: parent
                    text: dev.icon || "󱊞"
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.heading
                    color: dev.is_root_hub ? root.dim : Commons.Color.accent
                  }
                }

                ColumnLayout {
                  Layout.fillWidth: true
                  spacing: Style.space(3)

                  Text {
                    Layout.fillWidth: true
                    text: dev.product || "Unknown Device"
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    font.bold: true
                    color: root.foreground
                    elide: Text.ElideRight
                  }

                  RowLayout {
                    visible: !!dev.serial_port_str
                    spacing: Style.space(6)

                    Rectangle {
                      Layout.preferredHeight: Style.space(22)
                      Layout.preferredWidth: serialBadgeText.implicitWidth + Style.space(14)
                      radius: Style.cornerRadius
                      color: "transparent"
                      border.width: 1
                      border.color: Commons.Color.accent

                      Text {
                        id: serialBadgeText
                        anchors.centerIn: parent
                        text: "󱤚 " + dev.serial_port_str
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.bodySmall
                        font.bold: true
                        color: Commons.Color.accent
                      }
                    }

                    Text {
                      Layout.fillWidth: true
                      text: "Serial COM Port"
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.caption
                      color: Commons.Color.accent
                      font.bold: true
                    }
                  }

                  Text {
                    Layout.fillWidth: true
                    text: {
                      var parts = []
                      if (dev.busnum && dev.devnum) {
                        parts.push("Bus " + dev.busnum + " · Dev " + dev.devnum)
                      }
                      if (dev.id) parts.push("ID " + dev.id)
                      if (dev.manufacturer) parts.push(dev.manufacturer)
                      if (dev.serial) parts.push("S/N: " + dev.serial)
                      return parts.join("  |  ")
                    }
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    color: root.dim
                    elide: Text.ElideRight
                  }

                  Text {
                    Layout.fillWidth: true
                    visible: dev.mountpoints && dev.mountpoints.length > 0
                    text: {
                      if (!dev.mountpoints || dev.mountpoints.length === 0) return ""
                      return "Mounted: " + dev.mountpoints[0].mountpoint
                    }
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                    color: Commons.Color.accent
                    elide: Text.ElideRight
                  }
                }

                Rectangle {
                  visible: !!dev.speed
                  Layout.alignment: Qt.AlignVCenter
                  Layout.preferredHeight: Style.space(20)
                  Layout.preferredWidth: speedText.implicitWidth + Style.space(10)
                  radius: Style.cornerRadius
                  color: root.alpha(root.foreground, 0.08)

                  Text {
                    id: speedText
                    anchors.centerIn: parent
                    text: dev.speed
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                    font.bold: true
                    color: root.dim
                  }
                }

                PanelActionButton {
                  visible: dev.category === "storage" && dev.block_devices && dev.block_devices.length > 0
                  Layout.alignment: Qt.AlignVCenter
                  iconText: "󰅖"
                  tooltipText: "Eject Drive (/dev/" + (dev.block_devices[0] || "") + ")"
                  foreground: Commons.Color.urgent
                  fontFamily: root.fontFamily
                  bordered: true
                  onClicked: {
                    if (dev.block_devices && dev.block_devices.length > 0) {
                      root.eject("/dev/" + dev.block_devices[0])
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
}
