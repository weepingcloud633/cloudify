import QtQuick

Item {
    id: r
    property string title
    property string sub: ""
    property string thumb: ""
    property var pl: null // a playlist or mix draws its own art
    property bool round: false
    property int artRadius: 6
    property bool playable: true
    property bool playing: false
    property bool pinned: false
    readonly property bool hovered: ma.containsMouse || pb.hovered
    readonly property real art: width - 24
    signal opened()
    signal played()
    signal menu(point pos)

    width: 180; height: width + 48
    Accessible.role: Accessible.Button
    Accessible.name: title
    Accessible.onPressAction: r.opened()

    Rectangle {
        anchors.fill: parent; radius: Theme.radiusPanel; color: Theme.fg
        opacity: ma.pressed ? 0.1 : (r.hovered ? 0.06 : 0)
        Behavior on opacity { NumberAnimation { duration: Theme.quick } }
    }
    MouseArea {
        id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => m.button === Qt.RightButton ? r.menu(ma.mapToItem(null, m.x, m.y)) : r.opened()
    }
    Loader {
        x: 12; y: 12; width: r.art; height: r.art
        sourceComponent: r.pl ? plArt : cover
        Component { id: plArt; PlaylistArt { radius: r.artRadius; pl: r.pl } }
        Component { id: cover; Cover { radius: r.round ? width / 2 : r.artRadius; source: r.thumb } }
    }
    PlayButton {
        id: pb
        visible: r.playable && opacity > 0
        x: 12 + r.art - width - 8
        y: 12 + r.art - height - 8 + (r.hovered || r.playing || !Theme.motion ? 0 : 8)
        opacity: r.hovered || r.playing ? 1 : 0
        playing: r.playing
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        Behavior on y { NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
        onClicked: r.played()
    }
    Column {
        x: 12; y: r.art + 20; width: r.art; spacing: 2
        Row {
            width: parent.width; spacing: 4
            Txt { id: pin; visible: r.pinned; text: "push_pin"; color: Theme.primary; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
            Txt { width: parent.width - (pin.visible ? pin.width + 4 : 0); text: r.title; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.DemiBold; elide: Text.ElideRight }
        }
        Txt { width: parent.width; text: r.sub; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13; elide: Text.ElideRight }
    }
}
