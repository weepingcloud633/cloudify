import QtQuick

// A row of tiles; the arrow opens the rest.
Column {
    id: r
    default property alias tiles: flow.data
    property string title
    property string more: Tr.t("More themes")
    property string less: Tr.t("Fewer themes")
    property real rowHeight: 104
    property bool open: false
    property color ink: Theme.fg
    property color soft: Theme.fgVariant
    spacing: 12
    Item {
        width: parent.width; height: 24
        Txt { anchors.verticalCenter: parent.verticalCenter; text: r.title; color: r.ink; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.DemiBold }
        Item {
            visible: flow.implicitHeight > r.rowHeight + 1
            anchors.right: parent.right; width: lab.implicitWidth + 24; height: parent.height
            Accessible.role: Accessible.Button
            Accessible.name: lab.text
            Txt { id: lab; anchors.verticalCenter: parent.verticalCenter; text: r.open ? r.less : r.more; color: ma.containsMouse ? r.ink : r.soft; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold }
            Txt { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: "expand_more"; rotation: r.open ? 180 : 0; color: lab.color; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 20; Behavior on rotation { NumberAnimation { duration: Theme.quick } } }
            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.open = !r.open }
        }
    }
    Item {
        width: parent.width; clip: true
        height: r.open ? flow.implicitHeight : r.rowHeight
        Behavior on height { enabled: Theme.motion; NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
        Flow { id: flow; width: parent.width; spacing: 12 }
    }
}
