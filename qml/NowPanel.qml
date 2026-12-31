import QtQuick
import QtQuick.Controls.Basic

// `mode`: "now" or "queue"
Rectangle {
    id: r
    required property var app
    property string mode: "now"
    radius: Theme.radiusPanel
    color: Theme.surface
    clip: true
    readonly property var cur: app.cur
    readonly property var next: cur ? app.queue.slice(app.qi + 1, app.qi + 101) : []

    Item {
        id: head
        width: parent.width; height: 56
        Txt { x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 110; text: r.mode === "queue" ? Tr.t("Queue") : (r.app.contextName !== "" ? r.app.contextName : Tr.t("Now playing")); elide: Text.ElideRight; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 16; font.weight: Font.Bold }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
            IconButton { id: more; visible: r.mode === "now" && r.cur !== null; size: 36; iconSize: 20; icon: "more_horiz"; tip: Tr.t("More options"); onClicked: r.app.songMenuFor(r.cur, r.app.under(more)) }
            IconButton { visible: r.mode === "queue" && r.next.length > 0; size: 36; iconSize: 20; icon: "clear_all"; tip: Tr.t("Clear queue"); onClicked: r.app.clearUpNext() }
            IconButton { size: 36; iconSize: 20; icon: "close"; tip: Tr.t("Close"); onClicked: r.app.setPanel("") }
        }
    }

    component Row2: Item {
        id: q
        property var song: null
        property bool live: false
        property bool removable: true
        signal clicked()
        signal removed()
        width: parent ? parent.width : 0; height: 60
        Rectangle { anchors.fill: parent; radius: 6; color: Theme.fg; opacity: qma.containsMouse || rm.hovered ? 0.08 : 0; Behavior on opacity { NumberAnimation { duration: Theme.quick } } }
        MouseArea { id: qma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => m.button === Qt.RightButton ? r.app.songMenuFor(q.song, qma.mapToItem(null, m.x, m.y)) : q.clicked() }
        Cover { id: qc; x: 8; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44; radius: 4; source: q.song ? (q.song.thumb || "") : "" }
        Column {
            anchors.left: qc.right; anchors.leftMargin: 12; anchors.right: parent.right; anchors.rightMargin: 40; anchors.verticalCenter: parent.verticalCenter; spacing: 1
            Txt { width: parent.width; text: q.song ? q.song.title : ""; elide: Text.ElideRight; color: q.live ? Theme.primary : Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.Medium }
            Row {
                width: parent.width; spacing: 4
                Txt { id: recT; visible: q.song !== null && q.song !== undefined && q.song.rec === true; anchors.verticalCenter: parent.verticalCenter; text: "shuffle_on"; color: Theme.primary; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 14; Accessible.name: Tr.t("Recommended") }
                Artists { width: parent.width - (recT.visible ? 18 : 0); app: r.app; song: q.song }
            }
        }
        PlayingBars { visible: q.live; running: visible && r.app.playing; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter }
        IconButton { id: rm; visible: q.removable && !q.live; opacity: qma.containsMouse || hovered ? 1 : 0; anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; size: 32; iconSize: 18; icon: "close"; tip: Tr.t("Remove"); onClicked: q.removed() }
    }

    // queue
    ListView {
        id: ql
        visible: r.mode === "queue"
        x: 8; y: qh.y + qh.height; width: parent.width - 16; height: parent.height - y - 6
        clip: true; boundsBehavior: Flickable.StopAtBounds
        model: visible ? r.next : []
        ScrollBar.vertical: Bar { }
        delegate: Row2 {
            required property var modelData
            required property int index
            width: ListView.view.width
            song: modelData
            onClicked: r.app.jumpTo(r.app.qi + 1 + index)
            onRemoved: r.app.removeFromQueue(r.app.qi + 1 + index)
        }
    }

    Column {
        id: qh
        visible: r.mode === "queue"
        x: 8; y: 56; width: parent.width - 16
        Txt { visible: r.cur !== null; x: 8; text: Tr.t("Now playing"); color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.Bold; topPadding: 4; bottomPadding: 6 }
        Row2 { visible: r.cur !== null; song: r.cur; live: true; onClicked: r.app.toggle() }
        Txt { x: 8; width: parent.width - 16; wrapMode: Text.Wrap; text: r.next.length > 0 ? Tr.t("Next up") : (r.cur ? Tr.t("Nothing else in the queue") : Tr.t("Queue empty")); color: r.next.length > 0 ? Theme.fg : Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.Bold; topPadding: 18; bottomPadding: 6 }
    }

    // now playing
    Flickable {
        visible: r.mode !== "queue"
        y: 56; width: parent.width; height: parent.height - 56
        contentHeight: col.height + 24
        clip: true; boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: Bar { }
        Column {
            id: col
            x: 16; width: parent.width - 32; spacing: 16
            Cover {
                id: big
                width: parent.width; height: width; radius: Theme.radiusPanel; source: r.cur ? r.cur.thumb : ""
                MouseArea { anchors.fill: parent; enabled: r.cur !== null; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => { if (m.button === Qt.RightButton) r.app.songMenuFor(r.cur, mapToItem(null, m.x, m.y)); else r.app.immersive = true } }
                NumberAnimation on scale { id: bigIn; running: false; from: 0.96; to: 1; duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve }
            }
            Connections { target: r.app; property string was: ""; function onCurChanged() { var id = r.cur ? r.cur.id : ""; if (id !== was && Theme.motion && r.visible) bigIn.restart(); was = id } }
            Item {
                width: parent.width; height: 54
                Column {
                    width: parent.width - 44; spacing: 2
                    Txt { width: parent.width; text: r.cur ? r.cur.title : Tr.t("Nothing playing"); elide: Text.ElideRight; color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 22; font.weight: Font.Bold }
                    Artists { visible: r.cur !== null; width: parent.width; app: r.app; song: r.cur; font.pixelSize: 15 }
                    Txt { visible: r.cur === null; text: Tr.t("Search for a song"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 15 }
                }
                IconButton { readonly property bool liked: r.cur !== null && r.app.isLiked(r.cur.id); visible: r.cur !== null; anchors.right: parent.right; y: 4; pop: true; icon: liked ? Theme.heartFill : Theme.heart; active: liked; tip: liked ? Tr.t("Remove from Liked songs") : Tr.t("Save to Liked songs"); onClicked: r.app.toggleLike(r.cur) }
            }
            Rectangle {
                visible: r.app.lyr.state === "ready" && r.app.lyr.lines.length > 0
                width: parent.width; height: lc.height + 32; radius: Theme.radiusPanel; color: Theme.primaryContainer
                Column {
                    id: lc
                    x: 16; y: 16; width: parent.width - 32; spacing: 8
                    readonly property int from: Math.max(0, Math.min(r.app.lyr.lines.length - 4, r.app.lyrIdx - 1))
                    Txt { text: Tr.t("Lyrics"); color: Theme.fgPrimaryContainer; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.Bold; bottomPadding: 4 }
                    Repeater {
                        model: Math.min(4, r.app.lyr.lines.length)
                        delegate: Txt {
                            required property int index
                            readonly property int n: lc.from + index
                            width: lc.width; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                            text: n < r.app.lyr.lines.length ? (r.app.lyr.lines[n].text || "♪") : ""
                            color: Theme.fgPrimaryContainer; opacity: !r.app.lyr.synced || n === r.app.lyrIdx ? 1 : 0.5
                            Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                            font.family: Theme.headFont; font.pixelSize: 19; font.weight: Font.Bold
                        }
                    }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: r.app.openPanel("lyrics") }
            }
            Rectangle {
                visible: r.next.length > 0
                width: parent.width; height: 116; radius: Theme.radiusPanel; color: Theme.container
                Txt { x: 16; y: 14; text: Tr.t("Next in queue"); color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.Bold }
                Txt { anchors.right: parent.right; anchors.rightMargin: 16; y: 15; text: Tr.t("Open queue"); color: oma.containsMouse ? Theme.fg : Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13; font.weight: Font.DemiBold
                    MouseArea { id: oma; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.app.setPanel("queue") } }
                Item { x: 8; y: 46; width: parent.width - 16; height: 60; Row2 { song: r.next.length ? r.next[0] : null; removable: false; onClicked: r.app.jumpTo(r.app.qi + 1) } }
            }
        }
    }
}
