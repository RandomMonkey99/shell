//@ pragma IconTheme Papirus

import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick
import QtQuick.Shapes

Row {
  id: root
  spacing: 8

  property int iconSize: 18
  property var openTrayItem: null
  property var barWindow: null

  property int popupTopMargin: 28
  property real cornerRadius: 12
  property color surfaceColor: Colors.md3.surface_container ? Colors.md3.surface_container : "#1e1e2e"
  property color hoverColor: "#313244"
  property color textColor: Colors.md3.primary
  readonly property int traycount: SystemTray.items.lenght

  Repeater {
    model: SystemTray.items

    delegate: Item {
      id: trayEntry
      required property SystemTrayItem modelData

      width: root.iconSize + 4
      height: root.iconSize + 4
      anchors.verticalCenter: parent.verticalCenter

      IconImage {
        anchors.centerIn: parent
        width: root.iconSize
        height: root.iconSize
        source: trayEntry.modelData.icon
        asynchronous: true
      }

      Timer {
        id: hideTimer
        interval: 140
        repeat: false
        onTriggered: {
          if (!iconMouse.containsMouse && !menuHover.containsMouse && root.openTrayItem === trayEntry.modelData) {
            root.openTrayItem = null
          }
        }
      }

      MouseArea {
        id: iconMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

        onEntered: {
          hideTimer.stop()
          if (trayEntry.modelData.hasMenu) {
            root.openTrayItem = trayEntry.modelData
          }
        }

        onExited: {
          hideTimer.restart()
        }

        onClicked: (mouse) => {
          if (mouse.button === Qt.LeftButton) {
            if (trayEntry.modelData.onlyMenu) {
              root.openTrayItem = (root.openTrayItem === trayEntry.modelData) ? null : trayEntry.modelData
            } else {
              root.openTrayItem = null
              trayEntry.modelData.activate()
            }
          } else if (mouse.button === Qt.MiddleButton) {
            root.openTrayItem = null
            trayEntry.modelData.secondaryActivate()
          } else if (mouse.button === Qt.RightButton && trayEntry.modelData.hasMenu) {
            root.openTrayItem = (root.openTrayItem === trayEntry.modelData) ? null : trayEntry.modelData
          }
        }
      }

      PopupWindow {
        id: dropdown
        visible: root.openTrayItem === trayEntry.modelData

        anchor.item: trayEntry
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: root.popupTopMargin

        implicitWidth: Math.max(300, menuCol.implicitWidth + (root.cornerRadius + 8) * 2)
        implicitHeight: menuCol.implicitHeight + 20
        color: "transparent"

        onVisibleChanged: {
          if (visible) {
            dropAnim.stop()
            menuPanel.y = -10
            menuPanel.opacity = 0
            dropAnim.start()
          }
        }

        QsMenuOpener {
          id: menuOpener
          menu: trayEntry.modelData.menu
        }

        Item {
          anchors.fill: parent

          HoverHandler {
            id: menuHover
            onHoveredChanged: {
              if (hovered) {
                hideTimer.stop()
              } else {
                hideTimer.restart()
              }
            }
          }

          Item {
            id: menuPanel
            width: parent.width
            height: parent.height
            y: 0
            opacity: 1

            ParallelAnimation {
              id: dropAnim
              NumberAnimation {
                target: menuPanel
                property: "y"
                from: -10
                to: 0
                duration: 160
                easing.type: Easing.OutCubic
              }
              NumberAnimation {
                target: menuPanel
                property: "opacity"
                from: 0
                to: 1
                duration: 140
                easing.type: Easing.OutCubic
              }
            }

            Shape {
              id: bgShape
              anchors.fill: parent
              antialiasing: true
              preferredRendererType: Shape.CurveRenderer

              property real r: Math.min(root.cornerRadius, width / 4, height / 3)

              ShapePath {
                strokeWidth: 0
                fillColor: root.surfaceColor

                startX: 0
                startY: 0

                PathLine { x: bgShape.width; y: 0 }

                PathArc {
                  x: bgShape.width - bgShape.r
                  y: bgShape.r
                  radiusX: bgShape.r
                  radiusY: bgShape.r
                  direction: PathArc.Counterclockwise
                }

                PathLine {
                  x: bgShape.width - bgShape.r
                  y: bgShape.height - bgShape.r
                }

                PathArc {
                  x: bgShape.width - bgShape.r * 2
                  y: bgShape.height
                  radiusX: bgShape.r
                  radiusY: bgShape.r
                  direction: PathArc.Clockwise
                }

                PathLine {
                  x: bgShape.r * 2
                  y: bgShape.height
                }

                PathArc {
                  x: bgShape.r
                  y: bgShape.height - bgShape.r
                  radiusX: bgShape.r
                  radiusY: bgShape.r
                  direction: PathArc.Clockwise
                }

                PathLine {
                  x: bgShape.r
                  y: bgShape.r
                }

                PathArc {
                  x: 0
                  y: 0
                  radiusX: bgShape.r
                  radiusY: bgShape.r
                  direction: PathArc.Counterclockwise
                }
              }
            }

            Column {
              id: menuCol
              anchors {
                fill: parent
                leftMargin: root.cornerRadius + 8
                rightMargin: root.cornerRadius + 8
                topMargin: 10
                bottomMargin: 10
              }
              spacing: 2

              Repeater {
                model: menuOpener.children

                delegate: Item {
                  id: entryItem
                  required property QsMenuEntry modelData

                  width: menuCol.width
                  height: modelData.isSeparator ? 9 : 26

                  Rectangle {
                    visible: entryItem.modelData.isSeparator
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 1
                    color: root.hoverColor
                  }

                  Rectangle {
                    visible: !entryItem.modelData.isSeparator
                    anchors.fill: parent
                    radius: 5
                    color: itemMouse.containsMouse && entryItem.modelData.enabled ? root.hoverColor : "transparent"

                    Row {
                      anchors {
                        fill: parent
                        leftMargin: 8
                        rightMargin: 8
                      }
                      spacing: 8

                      IconImage {
  property string resolvedIcon: {
    var raw = entryItem.modelData.icon
    if (!raw || raw === "") return ""
    if (raw.indexOf("/") === 0 || raw.indexOf("file://") === 0 || raw.indexOf("image://") === 0) {
      return raw
    }
    return Quickshell.iconPath(raw, true)
  }
  visible: resolvedIcon !== ""
  width: 14
  height: 14
  anchors.verticalCenter: parent.verticalCenter
  source: resolvedIcon
}

                      Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: entryItem.modelData.text
                        color: entryItem.modelData.enabled ? root.textColor : "#6c7086"
                        font.pixelSize: 12
                      }
                    }

                    MouseArea {
                      id: itemMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      enabled: entryItem.modelData.enabled
                      onClicked: {
                        entryItem.modelData.triggered()
                        root.openTrayItem = null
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
  }
}
