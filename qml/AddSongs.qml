import QtQuick
import QtQuick.Controls.Basic

// Search at the end of a playlist.
Column {
    id: r
    required property var app
    required property var pl
    readonly property var has: { var o = {}; if (pl) pl.tracks.forEach(function(t) { o[t.id] = true }); return o }
    spacing: 8

    // songs like the ones in here
    Column {
        visible: r.app.recItems.length > 0
        width: parent.width; bottomPadding: 24
        Txt { x: 8; width: parent.width - 16; elide: Text.ElideRight; text: Tr.t("Recommended"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 22; font.weight: Font.Bold }
        Item {
            width: parent.width; height: 32
            Txt { x: 8; anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Based on what is in this playlist"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13 }
            IconButton { anchors.right: parent.right; anchors.rightMargin: 8; size: 32; iconSize: 20; icon: "refresh"; tip: Tr.t("Other songs"); onClicked: r.app.loadRecs(r.pl) }
        }
        Repeater { model: r.app.recItems.filter(function(t) { return !r.has[t.id] }).slice(0, 6); delegate: Found {} }
    }

    component Found: Item {
        id: row
        required property var modelData
        readonly property bool there: r.has[modelData.id] === true
        width: parent.width; height: 56
        Rectangle { anchors.fill: parent; radius: 6; color: Theme.fg; opacity: hh.hovered ? 0.08 : 0; Behavior on opacity { NumberAnimation { duration: Theme.quick } } }
        HoverHandler { id: hh }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => m.button === Qt.RightButton ? r.app.songMenuFor(row.modelData, mapToItem(null, m.x, m.y)) : r.app.playList([row.modelData], 0) }
        Cover { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40; radius: 4; source: row.modelData.thumb || "" }
        Column {
            anchors.left: parent.left; anchors.leftMargin: 60; anchors.right: addB.left; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 1
            Txt { width: parent.width; text: row.modelData.title; elide: Text.ElideRight; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.Medium }
            Artists { width: parent.width; app: r.app; song: row.modelData }
        }
        PillButton { id: addB; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; implicitHeight: 34; text: row.there ? Tr.t("Added") : Tr.t("Add"); enabled: !row.there; onClicked: r.app.addFoundTo(r.pl, row.modelData) }
    }

    Txt { x: 8; width: parent.width - 16; wrapMode: Text.Wrap; text: Tr.t("Find songs for this playlist"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 22; font.weight: Font.Bold }
    TextField {
        id: f
        x: 8; width: Math.min(420, parent.width - 16); height: 42
        placeholderText: Tr.t("Search for songs"); color: Theme.fg; placeholderTextColor: Theme.fgVariant; selectByMouse: true
        font.family: Theme.bodyFont; font.pixelSize: 14; leftPadding: 40; rightPadding: 40; maximumLength: 200
        text: r.app.addQuery
        background: Rectangle { radius: 6; color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.1); border.width: f.activeFocus ? 2 : 0; border.color: Theme.primary
            Txt { x: 11; anchors.verticalCenter: parent.verticalCenter; text: "search"; color: Theme.fgVariant; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 20 } }
        onTextEdited: wait.restart()
        onAccepted: { wait.stop(); r.app.searchToAdd(text) }
        Keys.onEscapePressed: focus = false
        Timer { id: wait; interval: 350; onTriggered: r.app.searchToAdd(f.text) }
        IconButton { visible: f.text !== ""; anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; size: 34; iconSize: 18; icon: "close"; tip: Tr.t("Clear"); onClicked: { f.clear(); r.app.searchToAdd("") } }
    }
    Column {
        width: parent.width
        Repeater {
            model: r.app.addFound
            delegate: Found {}
        }
    }
}
