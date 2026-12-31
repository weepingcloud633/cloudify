import QtQuick
import QtQuick.Window

// A small window above the others; the main one is minimized meanwhile.
Window {
    id: r
    required property var app
    signal expand()
    signal dismiss()
    width: 360; height: 124
    visible: true
    title: "Cloudify mini player"
    transientParent: null // Windows hides owned windows together with a minimized owner
    color: Theme.container
    flags: Qt.Window | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool
    onClosing: close => { close.accepted = false; r.dismiss() }
    readonly property alias content: body

    Item {
        id: body
        anchors.fill: parent
        Rectangle { anchors.fill: parent; color: Theme.container }
        MouseArea { anchors.fill: parent; onPressed: r.startSystemMove(); onDoubleClicked: r.expand() }
        Cover { x: 12; y: 12; width: 72; height: 72; radius: 8; source: r.app.cur ? r.app.cur.thumb : "" }
        Column {
            x: 96; y: 12; width: parent.width - x - 76; spacing: 1
            Txt { width: parent.width; text: r.app.cur ? r.app.cur.title : Tr.t("Nothing playing"); elide: Text.ElideRight; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold }
            Txt { width: parent.width; text: r.app.cur ? r.app.artistText(r.app.cur) : ""; elide: Text.ElideRight; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12 }
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 6; y: 6
            IconButton { size: 32; iconSize: 18; icon: "open_in_full"; tip: Tr.t("Open Cloudify"); onClicked: r.expand() }
            IconButton { size: 32; iconSize: 18; icon: "close"; tip: Tr.t("Close"); onClicked: r.dismiss() }
        }
        Row {
            x: 90; y: 52; spacing: 4
            IconButton { size: 38; iconSize: 24; icon: Theme.prev; tip: Tr.t("Previous"); onClicked: r.app.prev() }
            PlayButton { width: 38; height: 38; playing: r.app.playing; enabled: r.app.cur !== null; onClicked: r.app.toggle() }
            IconButton { size: 38; iconSize: 24; icon: Theme.next; tip: Tr.t("Next"); onClicked: r.app.next() }
            IconButton {
                readonly property bool liked: r.app.cur !== null && r.app.isLiked(r.app.cur.id)
                visible: r.app.cur !== null
                size: 38; iconSize: 19; pop: true; active: liked; icon: liked ? Theme.heartFill : Theme.heart
                tip: liked ? Tr.t("Remove from Liked songs") : Tr.t("Save to Liked songs"); onClicked: r.app.toggleLike(r.app.cur)
            }
        }
        WaveSeek {
            x: 12; y: 96; width: parent.width - 24; height: 20; wavy: false; enabled: r.app.cur !== null
            activeColor: Theme.primary; trackColor: Theme.containerHighest
            position: r.app.position; duration: r.app.duration; playing: r.app.playing
            onSeeked: ms => r.app.seek(ms)
        }
    }
}
