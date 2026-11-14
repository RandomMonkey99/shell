import QtQuick
import Quickshell
import QtQuick.Controls

Canvas {
    id: root
    x: 100; y: 100 - 15 
    width: 15; height: 15
    property color fill: "#00ff00"
    onFillChanged: requestPaint()
    onPaint: {
        const r = 15 
        const ctx = getContext("2d")
        ctx.reset()
        ctx.fillStyle = fill
        ctx.beginPath()
        ctx.moveTo(0, r)
        ctx.lineTo(r, r)
        ctx.arc(r, 0, r, Math.PI / 2, Math.PI, false)
        ctx.closePath()
        ctx.fill()
    }
} 

