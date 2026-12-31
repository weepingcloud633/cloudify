import QtQuick
import QtQuick.Layouts

Item {
    id: r
    required property var app
    signal expand()

    height: 76

    Rectangle {
        id: bar
        anchors.fill: parent
        radius: 30
        color: Theme.containerHigh
        border.width: 1
        border.color: Theme.outlineVariant
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 16
        spacing: 4

        IconButton { visible: r.width > 640; icon: r.app.shuffleIcon; iconSize: 20; dot: true; tip: r.app.shuffleTip; active: r.app.shuffle; onClicked: r.app.cycleShuffle() }
        IconButton { icon: Theme.prev; iconSize: 22; tip: Tr.t("Previous"); onClicked: r.app.prev() }
        WavyButton { Layout.preferredWidth: 52; Layout.preferredHeight: 52; icon: r.app.playing ? Theme.pause : Theme.play; onClicked: r.app.toggle() }
        IconButton { icon: Theme.next; iconSize: 22; tip: Tr.t("Next"); onClicked: r.app.next() }
        IconButton { visible: r.width > 640; icon: r.app.repeat === 2 ? "repeat_one" : "repeat"; iconSize: 20; dot: true; active: r.app.repeat > 0; tip: r.app.repeat === 2 ? Tr.t("Repeating this song") : (r.app.repeat === 1 ? Tr.t("Repeating all") : Tr.t("Repeat")); onClicked: r.app.repeat = (r.app.repeat + 1) % 3 }
        Item { visible: r.width > 560; Layout.preferredWidth: 10 }

        Item {
            Layout.preferredWidth: Math.max(190, Math.min(300, r.width * 0.26))
            Layout.minimumWidth: 110
            Layout.fillHeight: true
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => { if (m.button !== Qt.RightButton) r.expand(); else if (r.app.cur) r.app.songMenuFor(r.app.cur, mapToItem(null, m.x, m.y)) } }
            RowLayout {
                anchors.fill: parent
                spacing: 12
                Cover { Layout.preferredWidth: 48; Layout.preferredHeight: 48; radius: 14; source: r.app.cur ? r.app.cur.thumb : "" }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Txt { Layout.fillWidth: true; text: r.app.cur ? r.app.cur.title : Tr.t("Nothing playing"); color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    Artists { visible: !r.app.loading; Layout.fillWidth: true; app: r.app; song: r.app.cur }
                    Txt { visible: r.app.loading; text: Tr.t("Loading…"); color: Theme.primary; font.family: Theme.bodyFont; font.pixelSize: 13 }
                }
            }
        }

        Txt { visible: r.width > 560; text: r.app.fmt(r.app.position / 1000); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12; Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight }
        WaveSeek {
            Layout.fillWidth: true
            Layout.minimumWidth: 60
            position: r.app.position; duration: r.app.duration; playing: r.app.playing
            onSeeked: ms => r.app.seek(ms)
        }
        Txt { visible: r.width > 560; text: r.app.endText; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12; Layout.preferredWidth: 36
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: r.app.timeLeft = !r.app.timeLeft } }

        IconButton {
            readonly property bool liked: r.app.cur !== null && r.app.isLiked(r.app.cur.id)
            icon: liked ? Theme.heartFill : Theme.heart
            active: liked; pop: true
            tip: liked ? Tr.t("Remove from Liked songs") : Tr.t("Save to Liked songs")
            onClicked: if (r.app.cur) r.app.toggleLike(r.app.cur)
        }
        IconButton { visible: r.width > 760; icon: "slideshow"; iconSize: 22; dot: true; tip: Tr.t("Now playing view"); active: r.app.panel === "now"; onClicked: r.app.setPanel(active ? "" : "now") }
        IconButton { visible: r.width > 760; icon: "lyrics"; tip: Tr.t("Lyrics"); onClicked: r.app.openPanel("lyrics") }
        IconButton { visible: r.width > 700; icon: "queue_music"; dot: true; tip: Tr.t("Queue"); active: r.app.panel === "queue"; onClicked: r.app.setPanel(active ? "" : "queue") }
        IconButton { visible: r.width > 760; icon: "bedtime"; tip: Tr.t("Sleep timer"); active: r.app.sleepOn; onClicked: r.app.openSleep() }

        RowLayout {
            visible: r.width > 860
            Layout.preferredWidth: 96
            spacing: 6
            IconButton { size: 30; iconSize: 18; icon: r.app.volume < 0.01 ? Theme.volumeMute : Theme.volume; tip: r.app.volume < 0.01 ? Tr.t("Unmute") : Tr.t("Mute"); onClicked: r.app.toggleMute() }
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                Rectangle {
                    y: parent.height / 2 - 2; width: parent.width; height: 4; radius: 2; color: Theme.secondaryContainer
                    Rectangle { width: parent.width * r.app.volume; height: parent.height; radius: 2; color: Theme.primary }
                }
                Rectangle { x: Math.min(parent.width - 4, Math.max(0, parent.width * r.app.volume - 2)); y: parent.height / 2 - 9; width: 4; height: 18; radius: 2; color: Theme.primary }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onWheel: w => r.app.volume = Math.min(1, Math.max(0, r.app.volume + (w.angleDelta.y > 0 ? 0.05 : -0.05)))
                    onPressed: m => r.app.volume = Math.min(1, Math.max(0, m.x / width))
                    onPositionChanged: m => { if (pressed) r.app.volume = Math.min(1, Math.max(0, m.x / width)) }
                }
            }
        }
        IconButton { visible: r.width > 760; icon: "fullscreen"; tip: Tr.t("Full screen") + " (F11)"; onClicked: r.app.toggleFull() }
    }
}
