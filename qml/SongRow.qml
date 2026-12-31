import QtQuick
import QtQuick.Layouts

// `spotify` rows have no YouTube id yet: playing one finds a match first.
Item {
    id: row
    required property var app
    required property var song
    property var list: []
    property int idx: 0
    property string context: ""
    property bool spotify: false
    property bool numbered: true
    property bool showAlbum: width > (showPlays ? 480 : 700)
    property bool showPlays: false // instead of the album
    property string plId: "" // the user's own playlist it is shown in
    property bool movable: false
    signal dragged(real y) // in this row
    signal dropped()
    property bool faded: false
    readonly property bool current: app.cur !== null && song.id !== "" && app.cur.id === song.id
    readonly property bool liked: song.id !== "" && app.isLiked(song.id)
    readonly property bool hovered: ma.containsMouse || likeB.hovered || moreB.hovered || hideB.hovered || artistT.hovered || albMa.containsMouse
    height: 56

    function activate() {
        if (spotify) app.playSpotify(song)
        else if (current) app.toggle()
        else app.playList(list, idx, context)
    }

    Rectangle {
        anchors.fill: parent; radius: 6; color: Theme.fg
        opacity: ma.pressed ? 0.14 : (row.hovered ? 0.08 : 0)
        Behavior on opacity { NumberAnimation { duration: Theme.quick } }
    }
    MouseArea {
        id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property real downY: 0
        property bool moving: false
        preventStealing: row.movable
        onPressed: m => { downY = m.y; moving = false }
        onPositionChanged: m => { if (row.movable && (pressedButtons & Qt.LeftButton)) { if (Math.abs(m.y - downY) > 10) moving = true; if (moving) row.dragged(m.y) } }
        onReleased: if (moving) row.dropped()
        onCanceled: { moving = false; row.dropped() }
        onClicked: m => {
            if (moving) return
            if (m.button === Qt.RightButton) { if (!row.spotify) row.app.songMenuFor(row.song, ma.mapToItem(null, m.x, m.y)) }
            else row.activate()
        }
    }
    Timer { running: ma.containsMouse && !row.spotify && row.song.id.indexOf("local:") !== 0; interval: 250; onTriggered: row.app.api.prefetch(row.song.id) }

    RowLayout {
        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 12
        opacity: row.spotify || (row.app.canPlay(row.song) && !row.faded) ? 1 : 0.5
        Item {
            visible: row.numbered
            Layout.preferredWidth: 28; Layout.fillHeight: true
            PlayingBars { visible: row.current && row.app.playing && !row.hovered; anchors.centerIn: parent; running: visible }
            Txt {
                visible: !row.hovered && !(row.current && row.app.playing)
                anchors.centerIn: parent; text: row.idx + 1; color: row.current ? Theme.primary : Theme.fgVariant
                font.family: Theme.bodyFont; font.pixelSize: 15
            }
            Txt {
                visible: row.hovered
                anchors.centerIn: parent; text: row.current && row.app.playing ? Theme.pause : Theme.play; color: Theme.fg
                font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 22
            }
        }
        Cover { Layout.preferredWidth: 40; Layout.preferredHeight: 40; radius: 4; source: row.song.thumb || "" }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 1
            Txt { Layout.fillWidth: true; text: row.song.title; color: row.current ? Theme.primary : Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.Medium; elide: Text.ElideRight }
            Artists { id: artistT; Layout.fillWidth: true; app: row.app; song: row.song }
        }
        Txt {
            id: alb
            readonly property bool goes: !row.showPlays && !row.spotify && (row.song.albumId || "") !== ""
            visible: row.showAlbum; Layout.preferredWidth: Math.round(row.width * 0.28)
            text: row.showPlays ? (row.song.plays || "") : (row.song.album || ""); color: albMa.containsMouse ? Theme.fg : Theme.fgVariant; font.underline: albMa.containsMouse
            font.family: Theme.bodyFont; font.pixelSize: 13; elide: Text.ElideRight
            MouseArea { id: albMa; width: Math.min(alb.implicitWidth, alb.width); height: parent.height; enabled: alb.goes; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: row.app.goToAlbum(row.song) }
        }
        IconButton { id: hideB; visible: row.plId !== ""; Layout.preferredWidth: 32; opacity: row.faded || row.hovered ? 1 : 0; size: 32; iconSize: 18; icon: row.faded ? "visibility_off" : "remove_circle_outline"; tip: row.faded ? Tr.t("Show in this playlist") : Tr.t("Hide in this playlist"); onClicked: row.app.toggleHide(row.plId, row.song) }
        IconButton { id: likeB; Layout.preferredWidth: 32; opacity: row.liked || row.hovered ? 1 : 0; size: 32; iconSize: 18; pop: true; tip: row.liked ? Tr.t("Remove from Liked songs") : Tr.t("Save to Liked songs"); icon: row.liked ? Theme.heartFill : Theme.heart; active: row.liked; enabled: !row.spotify; onClicked: row.app.toggleLike(row.song) }
        Txt { text: row.song.dur > 0 ? row.app.fmt(row.song.dur) : ""; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13; Layout.preferredWidth: 44; horizontalAlignment: Text.AlignRight }
        IconButton { id: moreB; Layout.preferredWidth: 32; opacity: row.hovered && !row.spotify ? 1 : 0; size: 32; iconSize: 20; tip: Tr.t("More options"); icon: "more_horiz"; enabled: !row.spotify; onClicked: row.app.songMenuFor(row.song, row.app.under(moreB)) }
    }
}
