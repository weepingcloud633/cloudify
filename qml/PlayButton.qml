import QtQuick

Item {
    id: r
    property bool playing: false
    property color fill: Theme.primary
    property color ink: Theme.fgPrimary
    readonly property bool hovered: ma.containsMouse
    signal clicked()

    width: 48; height: 48
    scale: ma.pressed ? 0.95 : (ma.containsMouse ? 1.05 : 1)
    Behavior on scale { NumberAnimation { duration: Theme.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
    Accessible.role: Accessible.Button
    Accessible.name: playing ? Tr.t("Pause") : Tr.t("Play")
    Accessible.onPressAction: r.clicked()

    Rectangle { anchors.fill: parent; radius: width / 2; color: r.fill; opacity: r.enabled ? 1 : 0.4 }
    Repeater {
        model: 2
        delegate: Txt {
            required property int index
            readonly property bool on: (index === 1) === r.playing
            anchors.centerIn: parent
            text: index === 1 ? Theme.pause : Theme.play
            color: r.ink; font.family: Theme.iconFont; renderType: Text.NativeRendering
            font.pixelSize: Math.round(r.height * 0.6)
            opacity: on ? 1 : 0
            scale: on ? 1 : 0.5
            Behavior on opacity { NumberAnimation { duration: Theme.quick } }
            Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
        }
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.clicked() }
}
