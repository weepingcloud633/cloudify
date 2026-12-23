import QtQuick
import QtQuick.Controls.Basic

Item {
    id: r
    property string icon
    property string tip: ""
    property bool active: false
    property bool dot: false // mark under a switched-on control
    property bool pop: false // bounce on press
    property color ink: active ? Theme.primary : (ma.containsMouse ? Theme.fg : Theme.fgVariant)
    property int size: 40
    property int iconSize: 24
    property string fontFamily: Theme.iconFont
    readonly property bool hovered: ma.containsMouse
    // hugs the icon, so near misses do nothing
    readonly property int hit: Math.min(size, iconSize + 10)
    signal clicked()

    width: size
    height: size
    scale: ma.pressed ? 0.94 : 1
    Behavior on scale { NumberAnimation { duration: Theme.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
    Accessible.role: Accessible.Button
    Accessible.name: tip !== "" ? tip : icon
    Accessible.onPressAction: r.clicked()

    Rectangle {
        anchors.centerIn: parent
        width: r.hit; height: r.hit
        radius: width / 2
        color: Theme.fg
        opacity: ma.pressed ? 0.14 : (ma.containsMouse ? 0.08 : 0)
        Behavior on opacity { NumberAnimation { duration: Theme.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
    }
    Txt {
        id: glyph
        anchors.centerIn: parent
        text: r.icon
        color: r.ink
        font.family: r.fontFamily; renderType: Text.NativeRendering
        font.pixelSize: r.iconSize
        Behavior on color { ColorAnimation { duration: Theme.quick } }
        SequentialAnimation {
            id: popAnim
            NumberAnimation { target: glyph; property: "scale"; to: 1.3; duration: 90; easing.type: Easing.OutQuad }
            NumberAnimation { target: glyph; property: "scale"; to: 1; duration: 150; easing.type: Easing.OutBack }
        }
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter; y: parent.height / 2 + r.iconSize / 2 + 2
        width: 4; height: 4; radius: 2; color: Theme.primary
        scale: r.dot && r.active ? 1 : 0
        Behavior on scale { NumberAnimation { duration: Theme.quick; easing.type: Easing.OutBack } }
    }
    MouseArea {
        id: ma; anchors.centerIn: parent; width: r.hit; height: r.hit; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: { if (r.pop && Theme.motion) popAnim.restart(); r.clicked() }
    }
    // only while hovered: lists have hundreds of these
    Loader {
        active: r.tip !== "" && ma.containsMouse
        sourceComponent: Component {
            ToolTip {
                parent: r; visible: true; delay: 600; text: r.tip
                contentItem: Txt { text: r.tip; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 13 }
                background: Rectangle { radius: 6; color: Theme.containerHighest }
            }
        }
    }
}
