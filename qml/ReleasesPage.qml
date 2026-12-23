import QtQuick
import QtQuick.Controls.Basic

GridView {
    id: r
    required property var app
    readonly property real available: width - 24
    readonly property int columns: Math.max(1, Math.floor(available / 180))
    leftMargin: 12; rightMargin: 12; topMargin: 12; bottomMargin: app.bottomPad
    cellWidth: available / columns; cellHeight: cellWidth + 48
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    ScrollBar.vertical: ScrollBar { contentItem: Rectangle { implicitWidth: 6; radius: 3; color: Theme.outline; opacity: 0.6 } }
    model: app.releases
    header: Item {
        width: r.available; height: note.visible ? 140 : 92
        Txt { x: 12; y: 10; width: parent.width - 170; elide: Text.ElideRight; text: Tr.t("New releases"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 32; font.weight: Font.Bold; font.letterSpacing: -0.5 }
        Txt { x: 12; y: 52; width: parent.width - 170; elide: Text.ElideRight; text: Tr.t("New music by the artists you play most"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14 }
        PillButton { anchors.right: parent.right; anchors.rightMargin: 12; y: 16; text: r.app.releasesBusy ? Tr.t("Loading…") : Tr.t("Refresh"); icon: "refresh"; enabled: !r.app.releasesBusy; onClicked: r.app.loadReleases(true) }
        Txt {
            id: note
            visible: r.count === 0
            x: 12; y: 96; width: parent.width - 24; wrapMode: Text.Wrap; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 15
            text: r.app.releasesBusy ? Tr.t("Looking for new music…") : r.app.releasesNote !== "" ? r.app.releasesNote : Tr.t("Nothing new right now")
        }
    }
    delegate: MediaCard {
        required property var modelData
        width: r.cellWidth
        title: modelData.title; sub: modelData.sub; thumb: modelData.thumb; playable: false
        onOpened: r.app.openAlbum(modelData)
    }
}
