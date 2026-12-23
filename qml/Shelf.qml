import QtQuick

Column {
    id: r
    property string title
    property string action: ""
    property var items: []
    property int cardWidth: 180
    property int artRadius: 6
    property bool bare: false // the page draws its own title
    // item -> {title, sub, thumb, pl, round, playable, playing}
    property var describe: function(it) { return {title: it.title, sub: it.artist, thumb: it.thumb || ""} }
    signal acted()
    signal opened(var item, int index)
    signal played(var item, int index)
    signal menu(var item, point pos)

    visible: items.length > 0
    spacing: 4

    Item {
        visible: !r.bare; width: parent.width; height: 36
        Txt { x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - tools.width - 32; text: r.title; elide: Text.ElideRight; color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 24; font.weight: Font.Bold; font.letterSpacing: -0.3 }
        Row {
            id: tools
            anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 2
            Txt {
                visible: r.action !== ""; anchors.verticalCenter: parent.verticalCenter; rightPadding: 8
                text: r.action; color: ama.containsMouse ? Theme.fg : Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold
                Behavior on color { ColorAnimation { duration: Theme.quick } }
                MouseArea { id: ama; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.acted() }
            }
            IconButton { visible: list.contentWidth > list.width; size: 34; icon: "chevron_left"; opacity: list.atXBeginning ? 0.35 : 1; onClicked: list.page(-1) }
            IconButton { visible: list.contentWidth > list.width; size: 34; icon: "chevron_right"; opacity: list.atXEnd ? 0.35 : 1; onClicked: list.page(1) }
        }
    }
    ListView {
        id: list
        width: parent.width; height: r.cardWidth + 48
        orientation: ListView.Horizontal; clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: r.items
        function page(d) {
            var step = Math.max(1, Math.floor(width / r.cardWidth)) * r.cardWidth
            slide.stop()
            slide.to = Math.max(0, Math.min(contentWidth - width, contentX + d * step))
            if (Theme.motion) slide.start(); else contentX = slide.to
        }
        NumberAnimation { id: slide; target: list; property: "contentX"; duration: 240; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve }
        delegate: MediaCard {
            required property var modelData
            required property int index
            readonly property var d: r.describe(modelData)
            width: r.cardWidth; artRadius: r.artRadius
            title: d.title; sub: d.sub || ""; thumb: d.thumb || ""; pl: d.pl || null; round: d.round === true
            playable: d.playable !== false; playing: d.playing === true
            onOpened: r.opened(modelData, index)
            onPlayed: r.played(modelData, index)
            onMenu: pos => r.menu(modelData, pos)
        }
    }
}
