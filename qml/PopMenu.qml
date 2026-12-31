import QtQuick
import QtQuick.Controls.Basic

// A menu at the pointer or under a button. Where there is no room it opens the other way.
Popup {
    id: r
    default property alias rows: col.data
    property var at: ({x: 0, y: 0, x2: 0, y2: 0}) // a point, or the button's corners
    readonly property real roomW: parent ? parent.width : 0
    readonly property real roomH: parent ? parent.height : 0
    readonly property bool toLeft: at.x + width > roomW - 8
    readonly property bool up: at.y2 + height > roomH - 8 && at.y - height >= 8
    function popup(pos) { at = {x: pos.x, y: pos.y, x2: pos.x2 === undefined ? pos.x : pos.x2, y2: pos.y2 === undefined ? pos.y : pos.y2}; open() }

    parent: Overlay.overlay
    x: Math.round(Math.max(8, Math.min(toLeft ? at.x2 - width : at.x, roomW - width - 8)))
    y: Math.round(Math.max(8, Math.min(up ? at.y - height : at.y2, roomH - height - 8)))
    width: 272; padding: 4
    modal: true; dim: false; focus: true
    transformOrigin: up ? (toLeft ? Popup.BottomRight : Popup.BottomLeft) : (toLeft ? Popup.TopRight : Popup.TopLeft)
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 90 }
        NumberAnimation { property: "scale"; from: Theme.motion ? 0.96 : 1; to: 1; duration: Theme.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve }
    }
    exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 80 } }
    background: Rectangle { color: Theme.containerHighest; radius: 8; border.width: 1; border.color: Qt.alpha(Theme.fg, 0.08) }
    contentItem: Flickable {
        implicitHeight: Math.min(col.implicitHeight, r.roomH - 24)
        contentHeight: col.implicitHeight; clip: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        focus: true
        Keys.onDownPressed: nextItemInFocusChain().forceActiveFocus()
        Column { id: col; width: parent.width }
    }
}
