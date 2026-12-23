import QtQuick

Rectangle {
    id: r
    property string text
    property bool on: false
    signal clicked()
    width: t.implicitWidth + 24; height: 32; radius: 16
    color: on ? Theme.fg : (ma.containsMouse ? Theme.containerHighest : Theme.containerHigh)
    scale: ma.pressed ? 0.96 : 1
    Behavior on color { ColorAnimation { duration: Theme.quick } }
    Behavior on scale { NumberAnimation { duration: Theme.quick } }
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: r.clicked()
    Txt { id: t; anchors.centerIn: parent; text: r.text; color: r.on ? Theme.background : Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 13; font.weight: Font.Medium }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.clicked() }
}
