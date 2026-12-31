import QtQuick
import QtQuick.Controls.Basic

// A dialog in the middle of the window.
Popup {
    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true; padding: 24
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.quick }
        NumberAnimation { property: "scale"; from: Theme.motion ? 0.96 : 1; to: 1; duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve }
    }
    exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 100 } }
    background: Rectangle { color: Theme.containerHigh; radius: 16; border.width: 1; border.color: Qt.alpha(Theme.fg, 0.08) }
    Overlay.modal: Rectangle { color: "#99000000" }
}
