import QtQuick

Item {
    id: r
    required property var app
    signal expand()
    height: 80
    readonly property bool roomy: width > 1180
    readonly property real side: Math.max(extras.width + 16, width * 0.3)

    // song
    Item {
        id: info
        width: r.side - 12; height: parent.height
        property string shownId: ""
        Connections {
            target: r.app
            function onCurChanged() {
                var id = r.app.cur ? r.app.cur.id : ""
                if (id !== info.shownId && Theme.motion) songIn.restart()
                info.shownId = id
            }
        }
        ParallelAnimation {
            id: songIn
            NumberAnimation { target: song; property: "opacity"; from: 0; to: 1; duration: Theme.normal }
            NumberAnimation { target: song; property: "x"; from: -14; to: 0; duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve }
        }
        Item {
            id: song
            width: parent.width; height: parent.height
            Cover {
                id: art
                visible: r.app.cur !== null
                x: 12; anchors.verticalCenter: parent.verticalCenter; width: 56; height: 56; radius: 4; source: r.app.cur ? r.app.cur.thumb : ""
                MouseArea { id: artMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.expand() }
                Rectangle {
                    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 4; width: 22; height: 22; radius: 11; color: "#b3000000"
                    opacity: artMa.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.quick } }
                    Txt { anchors.centerIn: parent; text: "expand_less"; color: "white"; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 18 }
                }
            }
            Column {
                id: words
                x: 80; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                width: Math.min(Math.max(ti.implicitWidth, ar.implicitWidth), parent.width - 80 - 40)
                Txt { id: ti; width: parent.width; text: r.app.cur ? r.app.cur.title : ""; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold; elide: Text.ElideRight
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: r.expand() } }
                Txt { id: ar; width: parent.width; text: r.app.loading ? Tr.t("Loading…") : (r.app.cur ? r.app.cur.artist : ""); color: r.app.loading ? Theme.primary : (arMa.containsMouse ? Theme.fg : Theme.fgVariant); font.underline: arMa.containsMouse; font.family: Theme.bodyFont; font.pixelSize: 12; elide: Text.ElideRight
                    MouseArea { id: arMa; anchors.fill: parent; enabled: !r.app.loading && r.app.cur !== null && r.app.cur.id.indexOf("local:") !== 0; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.app.goToArtist(r.app.cur.artist) } }
            }
            IconButton {
                readonly property bool liked: r.app.cur !== null && r.app.isLiked(r.app.cur.id)
                visible: r.app.cur !== null
                anchors.left: words.right; anchors.leftMargin: 6; anchors.verticalCenter: parent.verticalCenter
                size: 34; iconSize: 19; pop: true
                icon: liked ? Theme.heartFill : Theme.heart; active: liked
                tip: liked ? Tr.t("Remove from Liked songs") : Tr.t("Save to Liked songs")
                onClicked: r.app.toggleLike(r.app.cur)
            }
        }
    }

    // controls
    Column {
        x: r.side; width: r.width - 2 * r.side; anchors.verticalCenter: parent.verticalCenter; spacing: 2
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
            IconButton { anchors.verticalCenter: parent.verticalCenter; icon: "shuffle"; iconSize: 20; dot: true; active: r.app.shuffle; tip: Tr.t("Shuffle"); onClicked: r.app.shuffle = !r.app.shuffle }
            IconButton { anchors.verticalCenter: parent.verticalCenter; icon: Theme.prev; iconSize: 26; tip: Tr.t("Previous"); onClicked: r.app.prev() }
            Item { width: 44; height: 40; PlayButton { anchors.centerIn: parent; width: 36; height: 36; fill: Theme.fg; ink: Theme.background; playing: r.app.playing; enabled: r.app.cur !== null; onClicked: r.app.toggle() } }
            IconButton { anchors.verticalCenter: parent.verticalCenter; icon: Theme.next; iconSize: 26; tip: Tr.t("Next"); onClicked: r.app.next() }
            IconButton { anchors.verticalCenter: parent.verticalCenter; icon: r.app.repeat === 2 ? "repeat_one" : "repeat"; iconSize: 20; dot: true; active: r.app.repeat > 0; tip: r.app.repeat === 2 ? Tr.t("Repeating this song") : (r.app.repeat === 1 ? Tr.t("Repeating all") : Tr.t("Repeat")); onClicked: r.app.repeat = (r.app.repeat + 1) % 3 }
        }
        Item {
            width: parent.width; height: 20
            Txt { width: 40; anchors.verticalCenter: parent.verticalCenter; text: r.app.fmt((seek.scrubbing ? seek.scrubFraction * r.app.duration : r.app.position) / 1000); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12; horizontalAlignment: Text.AlignRight }
            WaveSeek {
                id: seek
                x: 48; width: parent.width - 96; height: 20; wavy: false; enabled: r.app.cur !== null
                activeColor: expanded ? Theme.primary : Theme.fg; trackColor: Theme.containerHighest
                position: r.app.position; duration: r.app.duration; playing: r.app.playing
                onSeeked: ms => r.app.seek(ms)
            }
            Txt { x: parent.width - 40; width: 40; anchors.verticalCenter: parent.verticalCenter; text: r.app.fmt(r.app.duration / 1000); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12 }
        }
    }

    // extras
    Row {
        id: extras
        anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 0
        IconButton { anchors.verticalCenter: parent.verticalCenter; size: 34; iconSize: 20; dot: true; icon: "slideshow"; tip: Tr.t("Now playing view"); active: r.app.panel === "now"; onClicked: r.app.setPanel(active ? "" : "now") }
        IconButton { anchors.verticalCenter: parent.verticalCenter; size: 34; iconSize: 20; icon: "lyrics"; tip: Tr.t("Lyrics"); onClicked: r.app.openPanel("lyrics") }
        IconButton { anchors.verticalCenter: parent.verticalCenter; size: 34; iconSize: 20; dot: true; icon: "queue_music"; tip: Tr.t("Queue"); active: r.app.panel === "queue"; onClicked: r.app.setPanel(active ? "" : "queue") }
        IconButton { visible: r.roomy || r.app.sleepOn; anchors.verticalCenter: parent.verticalCenter; size: 34; iconSize: 20; dot: true; icon: "bedtime"; tip: Tr.t("Sleep timer"); active: r.app.sleepOn; onClicked: r.app.openSleep() }
        IconButton { id: plugB; visible: r.app.pluginCommands.length > 0; anchors.verticalCenter: parent.verticalCenter; size: 34; iconSize: 19; icon: "extension"; tip: Tr.t("Plugins"); onClicked: r.app.openPluginMenu(plugB.mapToItem(null, 0, 0)) }
        IconButton { visible: r.roomy; anchors.verticalCenter: parent.verticalCenter; size: 34; iconSize: 20; icon: "tune"; tip: Tr.t("Sound"); onClicked: r.app.openPanel("sound") }
        IconButton { anchors.verticalCenter: parent.verticalCenter; size: 34; iconSize: 20; icon: r.app.volume < 0.01 ? Theme.volumeMute : (r.app.volume < 0.5 ? "volume_down" : Theme.volume); tip: r.app.volume < 0.01 ? Tr.t("Unmute") : Tr.t("Mute"); onClicked: r.app.toggleMute() }
        Item {
            id: vol
            anchors.verticalCenter: parent.verticalCenter
            width: r.roomy ? 96 : 60; height: 34
            readonly property bool hot: vma.containsMouse || vma.pressed
            Rectangle {
                y: parent.height / 2 - 2; width: parent.width; height: 4; radius: 2; color: Theme.containerHighest
                Rectangle { width: parent.width * r.app.volume; height: 4; radius: 2; color: vol.hot ? Theme.primary : Theme.fg }
            }
            Rectangle { width: 12; height: 12; radius: 6; color: Theme.fg; x: (parent.width - 12) * r.app.volume; y: parent.height / 2 - 6; scale: vol.hot ? 1 : 0; Behavior on scale { NumberAnimation { duration: Theme.quick } } }
            MouseArea {
                id: vma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onPressed: m => r.app.volume = Math.min(1, Math.max(0, m.x / width))
                onPositionChanged: m => { if (pressed) r.app.volume = Math.min(1, Math.max(0, m.x / width)) }
                onWheel: w => r.app.volume = Math.min(1, Math.max(0, r.app.volume + (w.angleDelta.y > 0 ? 0.05 : -0.05)))
            }
        }
        IconButton { visible: r.roomy; anchors.verticalCenter: parent.verticalCenter; size: 34; iconSize: 18; icon: "picture_in_picture_alt"; tip: Tr.t("Mini player") + " (Ctrl+M)"; onClicked: r.app.openMini() }
        IconButton { anchors.verticalCenter: parent.verticalCenter; size: 34; iconSize: 19; icon: Theme.expand; tip: Tr.t("Full screen"); onClicked: r.expand() }
    }
}
