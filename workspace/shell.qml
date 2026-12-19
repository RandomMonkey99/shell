import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "Colors.qml"

ShellRoot {
  id: root

  property int workspaceCount: 6
  property int columns: 3

  property color bgColor: Colors.md3.surface_container ? Colors.md3.surface_container : "#1e1e2e"
  property color cardColor: Colors.md3.surface_container_high ? Colors.md3.surface_container_high : "#2a2b3c"
  property color tileColor: Colors.md3.secondary_container ? Colors.md3.secondary_container : "#313244"
  property color activeBorderColor: Colors.md3.primary ? Colors.md3.primary : "#cba6f7"
  property color dropHighlightColor: Colors.md3.tertiary ? Colors.md3.tertiary : "#89b4fa"
  property color textColor: Colors.md3.on_surface ? Colors.md3.on_surface : "#cdd6f4"
  property color subtextColor: Colors.md3.on_surface_variant ? Colors.md3.on_surface_variant : "#a6adc8"

  // Active drag state
  property bool isDragging: false
  property string dragAddress: ""
  property string dragTitle: ""
  property var dragToplevelHandle: null
  property real dragX: 0
  property real dragY: 0
  property real dragW: 140
  property real dragH: 85

  Component.onCompleted: {
    Hyprland.refreshToplevels()
    Hyprland.refreshWorkspaces()
    Hyprland.refreshMonitors()
  }

  Timer {
    interval: 1500
    running: true
    repeat: true
    onTriggered: Hyprland.refreshToplevels()
  }

  function windowsForWorkspace(wsId) {
    var wsList = Hyprland.workspaces.values
    for (var i = 0; i < wsList.length; i++) {
      if (wsList[i].id === wsId) {
        return wsList[i].toplevels.values
      }
    }
    return []
  }

  function isWorkspaceActive(wsId) {
    return Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id === wsId
  }

  function getToplevelHandle(hlWin) {
    if (!hlWin) return null
    if (hlWin.wayland) return hlWin.wayland
    if (hlWin.handle) return hlWin.handle
    return null
  }

  function getAddress(hlWin) {
    if (!hlWin) return ""
    if (hlWin.address && hlWin.address !== "") return hlWin.address
    if (hlWin.lastIpcObject && hlWin.lastIpcObject.address) return hlWin.lastIpcObject.address
    return ""
  }

  function getTitle(hlWin) {
    if (!hlWin) return "Window"
    if (hlWin.title && hlWin.title !== "") return hlWin.title
    if (hlWin.lastIpcObject && hlWin.lastIpcObject.class) return hlWin.lastIpcObject.class
    return "Window"
  }

  // Extract [x, y] and [width, height] from Hyprland IPC data with safe fallbacks
  function getWinRect(hlWin, index, total) {
    var ipc = hlWin && hlWin.lastIpcObject ? hlWin.lastIpcObject : null
    if (ipc && ipc.at && ipc.size && ipc.at.length >= 2 && ipc.size.length >= 2) {
      return {
        x: ipc.at[0],
        y: ipc.at[1],
        w: Math.max(40, ipc.size[0]),
        h: Math.max(40, ipc.size[1])
      }
    }
    // Fallback split grid if IPC geometry isn't available yet
    var cols = Math.max(1, Math.ceil(Math.sqrt(Math.max(1, total))))
    var rows = Math.max(1, Math.ceil(Math.max(1, total) / cols))
    var c = index % cols
    var r = Math.floor(index / cols)
    return {
      x: c * (1920 / cols),
      y: r * (1080 / rows),
      w: 1920 / cols,
      h: 1080 / rows
    }
  }

  // Compute screen/workspace bounding box so tiled/floating positions map proportionally
  function getLayoutBounds(wsWindows) {
    var minX = 0
    var minY = 0
    var maxX = 1920
    var maxY = 1080

    var mon = Hyprland.focusedMonitor
    if (mon && mon.lastIpcObject) {
      var m = mon.lastIpcObject
      if (m.x !== undefined && m.width) {
        minX = m.x
        maxX = m.x + m.width
      }
      if (m.y !== undefined && m.height) {
        minY = m.y
        maxY = m.y + m.height
      }
    }

    for (var i = 0; i < wsWindows.length; i++) {
      var rect = getWinRect(wsWindows[i], i, wsWindows.length)
      if (rect.x < minX) minX = rect.x
      if (rect.y < minY) minY = rect.y
      if (rect.x + rect.w > maxX) maxX = rect.x + rect.w
      if (rect.y + rect.h > maxY) maxY = rect.y + rect.h
    }

    return {
      x: minX,
      y: minY,
      w: Math.max(1, maxX - minX),
      h: Math.max(1, maxY - minY)
    }
  }

  function moveWindowToWorkspace(address, targetWsId) {
    if (!address || address === "") return
    Hyprland.dispatch("movetoworkspacesilent " + targetWsId + ", address:" + address)
    Hyprland.refreshToplevels()
  }

  PanelWindow {
    id: overviewWindow
    anchors: {
        top: true
    }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    implicitWidth: grid.implicitWidth + 36
    implicitHeight: grid.implicitHeight + 36
    color: "transparent"

    Rectangle {
      anchors.fill: parent
      radius: 16
      color: root.bgColor
      border.width: 1
      border.color: root.tileColor
    }

    GridLayout {
      id: grid
      anchors.centerIn: parent
      columns: root.columns
      rowSpacing: 14
      columnSpacing: 14

      Repeater {
        model: root.workspaceCount

        delegate: Rectangle {
          id: wsCard
          required property int index
          readonly property int wsId: index + 1
          readonly property var wsWindows: root.windowsForWorkspace(wsId)
          readonly property bool isActive: root.isWorkspaceActive(wsId)
          readonly property var bounds: root.getLayoutBounds(wsWindows)

          Layout.preferredWidth: 260
          Layout.preferredHeight: 175
          radius: 12
          color: root.cardColor
          border.width: isHoveredDrop ? 2 : (isActive ? 2 : 1)
          border.color: isHoveredDrop
            ? root.dropHighlightColor
            : (isActive ? root.activeBorderColor : root.tileColor)

          readonly property bool isHoveredDrop: root.isDragging &&
            dropMouse.containsMouse

          Behavior on border.color { ColorAnimation { duration: 100 } }

          ColumnLayout {
            anchors {
              fill: parent
              margins: 10
            }
            spacing: 6

            RowLayout {
              Layout.fillWidth: true

              Text {
                text: "Workspace " + wsCard.wsId
                font.pixelSize: 12
                font.bold: wsCard.isActive
                color: wsCard.isActive ? root.activeBorderColor : root.textColor
              }

              Item { Layout.fillWidth: true }

              Text {
                text: wsCard.wsWindows.length + (wsCard.wsWindows.length === 1 ? " win" : " wins")
                font.pixelSize: 11
                color: root.subtextColor
              }

              MouseArea {
                Layout.preferredWidth: 42
                Layout.preferredHeight: 18
                cursorShape: Qt.PointingHandCursor
                onClicked: Hyprland.dispatch("workspace " + wsCard.wsId)

                Rectangle {
                  anchors.fill: parent
                  radius: 6
                  color: parent.containsMouse ? root.tileColor : "transparent"
                }

                Text {
                  anchors.centerIn: parent
                  text: "Focus"
                  font.pixelSize: 10
                  color: root.subtextColor
                }
              }
            }

            // Proportional layout stage matching Hyprland geometry
            Item {
              id: layoutStage
              Layout.fillWidth: true
              Layout.fillHeight: true

              readonly property real scaleX: width / wsCard.bounds.w
              readonly property real scaleY: height / wsCard.bounds.h

              Repeater {
                model: wsCard.wsWindows

                delegate: Rectangle {
                  id: winPreviewBox
                  required property var modelData
                  required property int index

                  readonly property var winRect: root.getWinRect(modelData, index, wsCard.wsWindows.length)
                  readonly property string addr: root.getAddress(modelData)
                  readonly property string titleText: root.getTitle(modelData)
                  readonly property var tlHandle: root.getToplevelHandle(modelData)
                  readonly property bool beingDraggedThis: root.isDragging && root.dragAddress === addr

                  readonly property real gap: 2
                  x: Math.max(0, (winRect.x - wsCard.bounds.x) * layoutStage.scaleX + gap)
                  y: Math.max(0, (winRect.y - wsCard.bounds.y) * layoutStage.scaleY + gap)
                  width: Math.max(24, winRect.w * layoutStage.scaleX - gap * 2)
                  height: Math.max(20, winRect.h * layoutStage.scaleY - gap * 2)

                  radius: 6
                  color: root.tileColor
                  border.width: 1
                  border.color: winDragArea.containsMouse ? root.activeBorderColor : root.subtextColor
                  opacity: beingDraggedThis ? 0.35 : 1.0
                  clip: true

                  ScreencopyView {
                    anchors.fill: parent
                    captureSource: winPreviewBox.tlHandle
                    live: true
                    constraintSize: Qt.size(Math.max(1, Math.floor(winPreviewBox.width)), Math.max(1, Math.floor(winPreviewBox.height)))
                  }

                  // Subtle title bar overlay so windows stay identifiable
                  Rectangle {
                    anchors {
                      left: parent.left
                      right: parent.right
                      bottom: parent.bottom
                    }
                    height: 16
                    color: "#cc1e1e2e"

                    Text {
                      anchors {
                        fill: parent
                        leftMargin: 4
                        rightMargin: 4
                      }
                      verticalAlignment: Text.AlignVCenter
                      elide: Text.ElideRight
                      font.pixelSize: 9
                      color: root.textColor
                      text: winPreviewBox.titleText
                    }
                  }

                  MouseArea {
                    id: winDragArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: root.isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                    onPressed: (mouse) => {
                      var pt = mapToItem(overviewWindow.contentItem, mouse.x, mouse.y)
                      root.isDragging = true
                      root.dragAddress = winPreviewBox.addr
                      root.dragTitle = winPreviewBox.titleText
                      root.dragToplevelHandle = winPreviewBox.tlHandle
                      root.dragW = Math.max(110, winPreviewBox.width)
                      root.dragH = Math.max(70, winPreviewBox.height)
                      root.dragX = pt.x - root.dragW / 2
                      root.dragY = pt.y - root.dragH / 2
                    }

                    onPositionChanged: (mouse) => {
                      if (!root.isDragging) return
                      var pt = mapToItem(overviewWindow.contentItem, mouse.x, mouse.y)
                      root.dragX = pt.x - root.dragW / 2
                      root.dragY = pt.y - root.dragH / 2
                    }

                    onReleased: (mouse) => {
                      if (!root.isDragging) return
                      var pt = mapToItem(overviewWindow.contentItem, mouse.x, mouse.y)
                      // Find which workspace card contains the release point
                      for (var i = 0; i < grid.children.length; i++) {
                        var child = grid.children[i]
                        if (child && child.wsId !== undefined) {
                          var cardPt = overviewWindow.contentItem.mapToItem(child, pt.x, pt.y)
                          if (cardPt.x >= 0 && cardPt.y >= 0 && cardPt.x <= child.width && cardPt.y <= child.height) {
                            if (child.wsId !== wsCard.wsId) {
                              root.moveWindowToWorkspace(root.dragAddress, child.wsId)
                            }
                            break
                          }
                        }
                      }
                      root.isDragging = false
                      root.dragAddress = ""
                      root.dragTitle = ""
                      root.dragToplevelHandle = null
                    }

                    onCanceled: {
                      root.isDragging = false
                      root.dragAddress = ""
                      root.dragTitle = ""
                      root.dragToplevelHandle = null
                    }
                  }
                }
              }
            }
          }

          // Hover indicator while dragging over this workspace card
          MouseArea {
            id: dropMouse
            anchors.fill: parent
            enabled: false
            hoverEnabled: true
          }
        }
      }
    }

    // Floating dragged preview over the whole overview window
    Rectangle {
      id: floatingDragCard
      visible: root.isDragging
      x: root.dragX
      y: root.dragY
      width: root.dragW
      height: root.dragH
      radius: 8
      color: root.tileColor
      border.width: 2
      border.color: root.dropHighlightColor
      opacity: 0.92
      clip: true
      z: 999

      ScreencopyView {
        anchors.fill: parent
        captureSource: root.dragToplevelHandle
        live: true
        constraintSize: Qt.size(Math.max(1, Math.floor(parent.width)), Math.max(1, Math.floor(parent.height)))
      }

      Rectangle {
        anchors {
          left: parent.left
          right: parent.right
          bottom: parent.bottom
        }
        height: 18
        color: "#e61e1e2e"

        Text {
          anchors {
            fill: parent
            leftMargin: 6
            rightMargin: 6
          }
          verticalAlignment: Text.AlignVCenter
          elide: Text.ElideRight
          font.pixelSize: 10
          font.bold: true
          color: root.dropHighlightColor
          text: "Move: " + root.dragTitle
        }
      }
    }
  }
}
