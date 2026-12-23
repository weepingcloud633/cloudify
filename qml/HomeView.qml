import QtQuick
import QtQuick.Controls.Basic

Item {
    id: r
    required property var app
    readonly property string greeting: {
        var h = new Date().getHours()
        return h < 5 ? Tr.t("Up late…") : h < 12 ? Tr.t("Good morning") : h < 18 ? Tr.t("Good afternoon") : Tr.t("Good evening")
    }
    readonly property var playlists: app.pinnedList.concat(app.lib.playlists.filter(function(p) { return p.pinned !== true }))
    readonly property var tiles: {
        var out = [{t: Tr.t("Liked songs"), go: "liked"}]
        for (var i = 0; i < playlists.length && out.length < 6; i++) out.push({t: playlists[i].name, pl: playlists[i]})
        for (var m = 0; m < app.mixes.length && out.length < 6; m++) out.push({t: app.mixes[m].name, mix: app.mixes[m]})
        for (var k = 0; k < app.recent.length && out.length < 6; k++) out.push({t: app.recent[k].title, song: app.recent[k]})
        return out
    }
    function count(n) { return n + " " + (n === 1 ? Tr.t("song") : Tr.t("songs")) }

    Rectangle {
        width: parent.width; height: 320; topLeftRadius: Theme.cardRadius; topRightRadius: Theme.cardRadius
        opacity: Math.max(0, 1 - view.contentY / 260)
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.mixc(Theme.primary, Theme.surface, 0.62) }
            GradientStop { position: 1; color: Theme.surface }
        }
    }

    Flickable {
        id: view
        anchors.fill: parent
        contentHeight: col.height + 40
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { contentItem: Rectangle { implicitWidth: 6; radius: 3; color: Theme.outline; opacity: 0.6 } }

        Column {
            id: col
            x: 12; y: 20
            width: r.width - 24
            spacing: 24

            Txt { x: 12; width: parent.width - 24; elide: Text.ElideRight; text: r.greeting + (r.app.profile ? ", " + r.app.profile.name : ""); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 30; font.weight: Font.Bold; font.letterSpacing: -0.4 }

            // update
            Rectangle {
                visible: r.app.update.available === true
                x: 12; width: parent.width - 24; height: 64; radius: Theme.radiusPanel; color: Theme.primaryContainer
                Txt { id: upI; x: 16; anchors.verticalCenter: parent.verticalCenter; text: "system_update"; color: Theme.fgPrimaryContainer; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 28 }
                Column {
                    anchors.left: upI.right; anchors.leftMargin: 14; anchors.right: upB.left; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                    Txt { text: "Cloudify " + (r.app.update.latest || "") + " " + Tr.t("is available"); color: Theme.fgPrimaryContainer; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.DemiBold; elide: Text.ElideRight; width: parent.width }
                    Txt { text: r.app.updatePct >= 0 ? Tr.t("Downloading… ") + r.app.updatePct + "%" : (r.app.updateMsg !== "" ? r.app.updateMsg : (r.app.update.notes ? r.app.update.notes.split("\n")[0] : (r.app.update.current || ""))); color: Theme.fgPrimaryContainer; opacity: 0.8; font.family: Theme.bodyFont; font.pixelSize: 13; elide: Text.ElideRight; width: parent.width }
                }
                PillButton {
                    id: upB
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    variant: "filled"; enabled: r.app.updatePct < 0
                    text: r.app.update.installable ? Tr.t("Update now") : Tr.t("Open download page"); icon: r.app.update.installable ? "download" : "open_in_new"
                    onClicked: r.app.update.installable ? r.app.installUpdate() : Qt.openUrlExternally(r.app.update.page)
                }
            }

            // quick tiles
            Grid {
                x: 12
                width: parent.width - 24
                columns: width > 720 ? 3 : 2; spacing: 8
                Repeater {
                    model: r.tiles
                    delegate: Rectangle {
                        id: tile
                        required property var modelData
                        readonly property string ctx: modelData.go ? modelData.go : (modelData.pl ? "playlist:" + modelData.pl.id : (modelData.mix ? "mix:" + modelData.mix.name : ""))
                        readonly property bool live: modelData.song ? r.app.cur !== null && r.app.cur.id === modelData.song.id : (r.app.cur !== null && r.app.context === ctx)
                        readonly property bool hot: tma.containsMouse || tpb.hovered
                        readonly property var songs: modelData.go ? r.app.lib.liked : (modelData.pl ? modelData.pl.tracks : (modelData.mix ? modelData.mix.tracks : [modelData.song]))
                        width: (parent.width - 8 * (parent.columns - 1)) / parent.columns; height: 60; radius: 6
                        color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, tma.pressed ? 0.2 : (hot ? 0.16 : 0.08))
                        Behavior on color { ColorAnimation { duration: Theme.quick } }
                        MouseArea {
                            id: tma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: m => {
                                var d = tile.modelData, p = tma.mapToItem(null, m.x, m.y)
                                if (m.button === Qt.RightButton) { if (d.pl) r.app.playlistMenuFor(d.pl, p); else if (d.song) r.app.songMenuFor(d.song, p) }
                                else if (d.go) r.app.page = d.go
                                else if (d.pl) r.app.openPlaylist(d.pl)
                                else if (d.mix) r.app.openMix(d.mix)
                                else r.app.playList([d.song], 0)
                            }
                        }
                        Loader {
                            width: 60; height: 60
                            sourceComponent: tile.modelData.go ? heartC : (tile.modelData.song ? coverC : artC)
                            Component { id: heartC; Rectangle { radius: 6; gradient: Gradient { GradientStop { position: 0; color: Theme.primary } GradientStop { position: 1; color: Theme.primaryContainer } } Txt { anchors.centerIn: parent; text: "favorite"; color: Theme.fgPrimary; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 26 } } }
                            Component { id: coverC; Cover { radius: 6; source: tile.modelData.song.thumb || "" } }
                            Component { id: artC; PlaylistArt { radius: 6; pl: tile.modelData.pl || tile.modelData.mix } }
                        }
                        Txt { x: 72; width: parent.width - 72 - (tile.hot || tile.live ? 52 : 10); anchors.verticalCenter: parent.verticalCenter; text: tile.modelData.t; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.Bold; elide: Text.ElideRight; wrapMode: Text.Wrap; maximumLineCount: 2 }
                        PlayingBars { visible: tile.live && !tile.hot; running: visible && r.app.playing; anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter }
                        PlayButton {
                            id: tpb
                            visible: opacity > 0 && tile.songs.length > 0; opacity: tile.hot ? 1 : 0
                            width: 36; height: 36; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                            playing: tile.live && r.app.playing
                            Behavior on opacity { NumberAnimation { duration: Theme.quick } }
                            onClicked: tile.live ? r.app.toggle() : r.app.playAll(tile.songs, tile.ctx)
                        }
                    }
                }
            }

            Shelf {
                width: parent.width
                title: Tr.t("Daily mixes"); items: r.app.mixes
                action: r.app.mixBusy ? Tr.t("Mixing…") : Tr.t("Remix")
                describe: function(m) { return {title: m.name, sub: m.desc, pl: m, playing: r.app.playing && r.app.context === "mix:" + m.name} }
                onActed: if (!r.app.mixBusy) r.app.remix(true)
                onOpened: m => r.app.openMix(m)
                onPlayed: m => r.app.context === "mix:" + m.name ? r.app.toggle() : r.app.playAll(m.tracks, "mix:" + m.name)
            }
            Txt { visible: r.app.mixes.length === 0 && r.app.mixNote !== ""; x: 12; width: parent.width - 24; wrapMode: Text.Wrap; text: r.app.mixNote; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14 }

            SongShelf { title: Tr.t("Recently played"); items: r.app.recent }
            SongShelf { title: Tr.t("Because you listened to ") + r.app.similarArtist; items: r.app.similarItems }

            Shelf {
                width: parent.width
                title: Tr.t("Your playlists"); items: r.playlists; action: Tr.t("See All")
                describe: function(p) { return {title: p.name, sub: r.count(p.tracks.length), pl: p, playable: p.tracks.length > 0, playing: r.app.playing && r.app.context === "playlist:" + p.id} }
                onActed: r.app.page = "playlists"
                onOpened: p => r.app.openPlaylist(p)
                onPlayed: p => r.app.context === "playlist:" + p.id ? r.app.toggle() : r.app.playAll(p.tracks, "playlist:" + p.id)
                onMenu: (p, pos) => r.app.playlistMenuFor(p, pos)
            }

            // first run
            Column {
                visible: r.app.recent.length === 0 && r.app.lib.playlists.length === 0
                x: 12; spacing: 12
                Txt { text: Tr.t("Search for a song, or bring your playlists with you"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 15 }
                Row { spacing: 8
                    PillButton { variant: "filled"; text: Tr.t("Browse categories"); icon: "search"; onClicked: r.app.page = "search" }
                    PillButton { text: Tr.t("Import playlist"); icon: "file_download"; onClicked: r.app.openImport() }
                }
            }
        }
    }

    component SongShelf: Shelf {
        id: ss
        width: parent ? parent.width : 0
        describe: function(t) { return {title: t.title, sub: t.artist, thumb: t.thumb, playing: r.app.playing && r.app.cur !== null && r.app.cur.id === t.id} }
        onOpened: (t, i) => play(t, i)
        onPlayed: (t, i) => play(t, i)
        onMenu: (t, pos) => r.app.songMenuFor(t, pos)
        function play(t, i) { if (r.app.cur && r.app.cur.id === t.id) r.app.toggle(); else r.app.playList(ss.items, i) }
    }
}
