import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: r
    required property var app
    readonly property string page: app.page
    readonly property bool isGrid: page === "playlists"
    readonly property bool isLiked: page === "liked"
    readonly property bool isArtist: page === "artist" && app.artist !== null
    readonly property bool isSongs: page === "songs"
    readonly property bool isLocal: page === "local"
    readonly property bool iconHero: isLiked || isSongs || isLocal
    readonly property var dupes: isPlaylist && livePl ? app.findDupes(livePl.tracks) : []
    readonly property string heroIcon: isLiked ? "favorite" : (isSongs ? "music_note" : "folder")
    readonly property bool isPlaylist: page === "playlist" && app.shownPlaylist !== null && !app.shownPlaylist.temp
    readonly property var livePl: {
        if (!isPlaylist) return null
        for (var i = 0; i < app.lib.playlists.length; i++) if (app.lib.playlists[i].id === app.shownPlaylist.id) return app.lib.playlists[i]
        return app.shownPlaylist
    }
    readonly property string context: isArtist ? "artist:" + app.artist.name : (isPlaylist ? "playlist:" + app.shownPlaylist.id : (page === "playlist" && app.shownPlaylist ? (app.shownPlaylist.kind || "album") + ":" + app.shownPlaylist.name : page))
    readonly property bool live: app.cur !== null && app.context === context
    property bool showHidden: true // greyed out, to bring them back
    readonly property var hiddenIds: isPlaylist && livePl ? (livePl.hidden || []) : []
    property string filterText: ""
    property string sortKey: "custom" // custom | title | artist | duration
    function listTools(list) {
        var l = list
        var f = filterText.trim().toLowerCase()
        if (f !== "") l = l.filter(function(x) { return ((x.title || "") + " " + (x.artist || "") + " " + (x.album || "")).toLowerCase().indexOf(f) >= 0 })
        if (sortKey !== "custom") {
            l = l.slice()
            l.sort(function(a, b) {
                if (sortKey === "duration") return (a.dur || 0) - (b.dur || 0)
                var x = (sortKey === "artist" ? a.artist : a.title) || "", y = (sortKey === "artist" ? b.artist : b.title) || ""
                return x.localeCompare(y)
            })
        }
        return l
    }
    onContextChanged: { filterText = ""; sortKey = "custom"; showHidden = true; Qt.callLater(suggest) }
    Component.onCompleted: Qt.callLater(suggest)
    function suggest() { if (isPlaylist && livePl) app.loadRecs(livePl) }
    readonly property var album: page === "playlist" && app.shownPlaylist && app.shownPlaylist.browseId ? app.shownPlaylist : null
    // what "Add to Your Library" keeps
    readonly property var keep: isArtist ? {browseId: app.artist.id, title: app.artist.name, sub: "", thumb: app.artist.thumb} : album ? {browseId: album.browseId, title: album.name, sub: (album.artists || []).map(function(a) { return a.name }).join(", "), thumb: album.thumb} : null
    readonly property bool kept: keep !== null && app.isSaved(keep.browseId)
    readonly property bool atTop: Math.abs(list.contentY - list.originY) < 1
    function toEnd() { list.positionViewAtEnd() }
    function scrollDown(px) { list.contentY = list.originY + px } // for the self-test
    function drag(i, y) { list.dragTo(i, y); list.dropIt() }
    readonly property var baseTracks: isGrid ? [] : isArtist ? app.artist.songs : isLiked ? app.lib.liked : isSongs ? app.allSongs : isLocal ? app.localTracks : (isPlaylist ? (livePl ? (showHidden || hiddenIds.length === 0 ? livePl.tracks : livePl.tracks.filter(function(x) { return hiddenIds.indexOf(x.id) < 0 })) : []) : (app.shownPlaylist ? app.shownPlaylist.tracks : []))
    readonly property var tracks: isArtist ? baseTracks : listTools(baseTracks)
    readonly property bool pinned: livePl !== null && livePl.pinned === true
    readonly property real totalSecs: { var t = 0; for (var i = 0; i < tracks.length; i++) t += tracks[i].dur || 0; return t }
    function durText(s) { var m = Math.round(s / 60); return m >= 60 ? Math.floor(m / 60) + " " + Tr.t("hr") + " " + (m % 60) + " " + Tr.t("min") : m + " " + Tr.t("min") }
    readonly property string heroTitle: isArtist ? app.artist.name : isLiked ? Tr.t("Liked songs") : isSongs ? Tr.t("Songs") : isLocal ? Tr.t("Local Files") : (app.shownPlaylist ? (livePl ? livePl.name : app.shownPlaylist.name) : "")
    readonly property string kind: isArtist ? Tr.t("Artist") : (page === "playlist" && !isPlaylist && !(app.shownPlaylist && app.shownPlaylist.kind === "mix") ? Tr.t("Album") : Tr.t("Playlist"))
    readonly property string desc: isArtist ? app.artist.desc : (livePl ? (livePl.desc || "") : (app.shownPlaylist && page === "playlist" ? (app.shownPlaylist.desc || "") : ""))
    function playAll() { if (live) app.toggle(); else app.playAll(tracks, context) }
    readonly property color wash: Theme.mixc(Theme.primary, Theme.surface, 0.5)

    // playlist grid
    GridView {
        id: grid
        visible: r.isGrid
        anchors.fill: parent
        readonly property real available: width - 24
        readonly property int columns: Math.max(1, Math.floor(available / 168))
        leftMargin: 12; rightMargin: 12; topMargin: 12; bottomMargin: r.app.bottomPad
        cellWidth: available / columns; cellHeight: cellWidth + 48
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        ScrollBar.vertical: Bar { }
        model: r.isGrid ? r.app.lib.playlists.length + 1 : 0
        header: Item {
            width: grid.available; height: 72
            Txt { x: 12; anchors.verticalCenter: parent.verticalCenter; text: Tr.t("My Playlists"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 32; font.weight: Font.Bold; font.letterSpacing: -0.5 }
            PillButton { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Import playlist"); icon: "file_download"; onClicked: r.app.openImport() }
        }
        delegate: Item {
            id: cell
            required property int index
            readonly property var pl: index === 0 ? null : (r.app.lib.playlists[index - 1] || null)
            readonly property string ctx: pl ? "playlist:" + pl.id : ""
            width: grid.cellWidth; height: grid.cellHeight
            Item {
                visible: cell.index === 0; anchors.fill: parent
                Rectangle { anchors.fill: parent; radius: Theme.radiusPanel; color: Theme.fg; opacity: nma.containsMouse ? 0.06 : 0; Behavior on opacity { NumberAnimation { duration: Theme.quick } } }
                Rectangle {
                    x: 12; y: 12; width: parent.width - 24; height: width; radius: 6; color: Theme.containerHigh
                    Txt { anchors.centerIn: parent; text: "add"; color: Theme.fgVariant; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 56 }
                }
                Txt { x: 12; y: parent.width - 4; text: Tr.t("New Playlist"); color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.DemiBold }
                MouseArea { id: nma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.app.openEditor(null) }
            }
            MediaCard {
                visible: cell.pl !== null; anchors.fill: parent
                pl: cell.pl; title: cell.pl ? cell.pl.name : ""; pinned: cell.pl !== null && cell.pl.pinned === true
                sub: cell.pl ? cell.pl.tracks.length + " " + (cell.pl.tracks.length === 1 ? Tr.t("song") : Tr.t("songs")) : ""
                playable: cell.pl !== null && cell.pl.tracks.length > 0
                playing: r.app.playing && cell.pl !== null && r.app.context === cell.ctx
                onOpened: r.app.openPlaylist(cell.pl)
                onPlayed: r.app.context === cell.ctx ? r.app.toggle() : r.app.playAll(cell.pl.tracks, cell.ctx)
                onMenu: pos => r.app.playlistMenuFor(cell.pl, pos)
            }
        }
    }

    // songs
    readonly property real scrolled: list.contentY - list.originY
    Rectangle {
        visible: !r.isGrid && opacity > 0
        width: parent.width; height: 460; topLeftRadius: Theme.cardRadius; topRightRadius: Theme.cardRadius
        opacity: Math.max(0, 1 - r.scrolled / 340)
        gradient: Gradient { GradientStop { position: 0; color: r.wash } GradientStop { position: 1; color: Theme.surface } }
    }
    TrackList {
        id: list
        visible: !r.isGrid
        anchors.fill: parent
        anchors.leftMargin: 16
        app: r.app
        tracks: r.tracks
        context: r.isGrid ? "" : r.context
        plays: r.isArtist
        plId: r.isPlaylist && r.livePl ? r.livePl.id : ""
        movable: r.isPlaylist && r.sortKey === "custom" && r.filterText === "" && (r.showHidden || r.hiddenIds.length === 0)
        onMoved: (from, to) => r.app.moveSong(r.livePl, from, to)
        header: heroComponent
        footer: footComponent
    }
    // sticky bar
    Rectangle {
        id: sticky
        readonly property bool on: !r.isGrid && list.headerItem !== null && r.scrolled > list.headerItem.height - 150
        visible: opacity > 0
        opacity: on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.quick } }
        width: parent.width; height: 100; topLeftRadius: Theme.cardRadius; topRightRadius: Theme.cardRadius
        color: Theme.surface
        Rectangle { width: parent.width; height: 64; topLeftRadius: Theme.cardRadius; topRightRadius: Theme.cardRadius; color: Theme.mixc(Theme.primary, Theme.surface, 0.7) }
        MouseArea { anchors.fill: parent }
        PlayButton { x: 24; y: 8; playing: r.live && r.app.playing; enabled: r.tracks.length > 0; onClicked: r.playAll() }
        Txt { x: 86; y: 32 - height / 2; width: parent.width - 110; text: r.heroTitle; elide: Text.ElideRight; color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 22; font.weight: Font.Bold }
        Columns { x: 16; y: 64; width: list.width - 12 }
    }

    // lined up with SongRow
    component Columns: Item {
        height: 36
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 12
            Txt { Layout.preferredWidth: 28; horizontalAlignment: Text.AlignHCenter; text: "#"; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14 }
            SortHead { Layout.fillWidth: true; key: "title"; label: Tr.t("Title") }
            Txt { visible: parent.width + 16 > (r.isArtist ? 480 : 700); Layout.preferredWidth: Math.round((parent.width + 16) * 0.28); text: r.isArtist ? Tr.t("Plays") : Tr.t("Album"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13; elide: Text.ElideRight }
            Item { visible: r.isPlaylist; Layout.preferredWidth: 32 }
            Item { Layout.preferredWidth: 32 }
            Item { Layout.preferredWidth: 44; Layout.fillHeight: true; opacity: r.isArtist ? 0 : 1; SortHead { anchors.fill: parent; key: "duration"; icon: "schedule" } }
            Item { Layout.preferredWidth: 32 }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.fg; opacity: 0.1 }
    }
    component SortHead: Item {
        id: sh
        property string key
        property string label: ""
        property string icon: ""
        Layout.fillHeight: true
        Row {
            anchors.verticalCenter: parent.verticalCenter; anchors.right: sh.icon !== "" ? parent.right : undefined; spacing: 4
            Txt { visible: sh.label !== ""; text: sh.label; color: shma.containsMouse || r.sortKey === sh.key ? Theme.fg : Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13 }
            Txt { visible: r.sortKey === sh.key; text: "arrow_drop_up"; color: Theme.primary; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 18; anchors.verticalCenter: parent.verticalCenter }
            Txt { visible: sh.icon !== ""; text: sh.icon; color: shma.containsMouse || r.sortKey === sh.key ? Theme.fg : Theme.fgVariant; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 17; anchors.verticalCenter: parent.verticalCenter }
        }
        MouseArea { id: shma; anchors.fill: parent; enabled: !r.isArtist; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.sortKey = r.sortKey === sh.key ? "custom" : sh.key }
    }

    Component {
        id: footComponent
        Item {
            width: list.width - 12
            height: foot.height + 20
            Column {
                id: foot
                y: 20; width: parent.width; spacing: 16
                Txt {
                    visible: r.tracks.length === 0
                    x: 8; width: parent.width - 16; wrapMode: Text.Wrap
                    color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 15
                    text: r.filterText.trim() !== "" ? Tr.t("Nothing found for “") + r.filterText.trim() + "”" : r.isLiked ? Tr.t("Tap ♥ on a song to keep it here") : r.isSongs ? Tr.t("Songs you like, record in playlists or play will show up here") : r.isLocal ? (r.app.scanning ? Tr.t("Looking for music files…") : Tr.t("No music files found. Use Add folder to point Cloudify at yours.")) : Tr.t("This playlist is empty")
                }
                Loader { width: parent.width; active: r.isPlaylist && r.filterText === "" && r.app.settings.offline !== true; visible: active; sourceComponent: Component { AddSongs { app: r.app; pl: r.livePl } } }
                Shelf {
                    width: parent.width
                    title: Tr.t("Albums"); items: r.isArtist ? r.app.artist.albums : []
                    describe: function(a) { return {title: a.title, sub: a.sub.replace(/^Album\s*•\s*/, ""), thumb: a.thumb, playable: false} }
                    onOpened: a => r.app.openAlbum(a)
                }
                Shelf {
                    width: parent.width
                    title: Tr.t("Fans also like"); items: r.isArtist ? (r.app.artist.fans || []) : []
                    describe: function(a) { return {title: a.title, sub: Tr.t("Artist"), thumb: a.thumb, round: true, playable: false} }
                    onOpened: a => r.app.openArtist(a)
                }
            }
        }
    }

    Component {
        id: heroComponent
        Item {
            id: hero
            width: list.width - 12
            opacity: list.shownPart(0)
            readonly property real art: Math.min(220, Math.max(132, width * 0.26))
            height: Math.max(art, words.height) + 40 + 96 + 36 + 8

            Item {
                id: artBox
                x: 8; y: 32 + Math.max(0, words.height - hero.art); width: hero.art; height: hero.art
                Cover { visible: r.isArtist || r.album !== null; anchors.fill: parent; radius: r.isArtist ? width / 2 : 6; source: r.isArtist ? r.app.artist.thumb : r.album ? r.album.thumb : "" }
                PlaylistArt { anchors.fill: parent; radius: 6; visible: !r.iconHero && !r.isArtist && r.album === null; pl: r.isPlaylist ? r.livePl : (visible ? r.app.shownPlaylist : null) }
                Rectangle {
                    visible: r.iconHero
                    anchors.fill: parent; radius: 6
                    gradient: Gradient { GradientStop { position: 0; color: Theme.primary } GradientStop { position: 1; color: Theme.primaryContainer } }
                    Txt { anchors.centerIn: parent; text: r.heroIcon; color: Theme.fgPrimary; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: hero.art * 0.42 }
                }
                Rectangle {
                    visible: r.isPlaylist; anchors.fill: parent; radius: 6; color: "#99000000"
                    opacity: ema.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.quick } }
                    Column {
                        anchors.centerIn: parent; spacing: 4
                        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "edit"; color: "white"; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 42 }
                        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.t("Edit"); color: "white"; font.family: Theme.bodyFont; font.pixelSize: 14 }
                    }
                }
                MouseArea { id: ema; anchors.fill: parent; enabled: r.isPlaylist; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.app.openEditor(r.livePl) }
            }
            Column {
                id: words
                x: artBox.x + artBox.width + 24; width: hero.width - x - 8
                anchors.bottom: artBox.bottom
                spacing: 6
                Txt { text: r.kind; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.Medium }
                Txt {
                    readonly property int n: r.heroTitle.length
                    width: parent.width; text: r.heroTitle; color: Theme.fg; font.family: Theme.headFont; font.weight: Font.Bold; font.letterSpacing: -1
                    font.pixelSize: Math.round(Math.min(n > 40 ? 32 : n > 24 ? 44 : n > 14 ? 58 : 76, Math.max(28, width / 7)))
                    wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; lineHeight: 0.95
                }
                Txt { visible: r.desc !== ""; width: parent.width; text: r.desc; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
                Artists { visible: r.album !== null && text !== ""; width: parent.width; app: r.app; song: r.album ? {id: "", artists: r.album.artists || []} : null; ink: Theme.fg; font.pixelSize: 15; font.weight: Font.DemiBold }
                Txt {
                    width: parent.width; elide: Text.ElideRight; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14
                    text: [r.isArtist ? (r.app.artist.listeners || "") : "", r.album ? ((/\b(19|20)\d\d\b/.exec(r.album.sub || "") || [""])[0]) : "", r.app.profile && (r.isPlaylist || r.isLiked) ? r.app.profile.name : "", r.baseTracks.length + " " + (r.baseTracks.length === 1 ? Tr.t("song") : Tr.t("songs")), r.totalSecs > 0 ? r.durText(r.totalSecs) : ""].filter(function(x) { return x !== "" }).join(" • ")
                }
            }

            // actions
            Row {
                id: acts
                x: 8; y: artBox.y + artBox.height + 24; spacing: 8; height: 56
                PlayButton { width: 56; height: 56; playing: r.live && r.app.playing; enabled: r.tracks.length > 0; onClicked: r.playAll() }
                Item { width: 4; height: 1 }
                IconButton { anchors.verticalCenter: parent.verticalCenter; size: 44; iconSize: 28; icon: r.app.shuffleIcon; dot: true; active: r.app.shuffle; tip: r.app.shuffleTip; onClicked: { r.app.cycleShuffle(); if (r.app.shuffle && !r.live) r.app.playAll(r.tracks, r.context) } }
                PillButton { visible: r.isArtist; anchors.verticalCenter: parent.verticalCenter; text: r.kept ? Tr.t("Following") : Tr.t("Follow"); onClicked: r.app.toggleSaved(r.keep) }
                IconButton { visible: r.album !== null; anchors.verticalCenter: parent.verticalCenter; size: 44; iconSize: 28; pop: true; active: r.kept; icon: r.kept ? "check_circle" : "add_circle_outline"; tip: r.kept ? Tr.t("Remove from Your Library") : Tr.t("Add to Your Library"); onClicked: r.app.toggleSaved(r.keep) }
                IconButton { visible: r.tracks.length > 0 && !r.isLocal; anchors.verticalCenter: parent.verticalCenter; size: 44; iconSize: 28; icon: Theme.download; tip: Tr.t("Download"); onClicked: r.app.download(r.tracks) }
                IconButton { visible: r.isArtist; anchors.verticalCenter: parent.verticalCenter; size: 44; iconSize: 28; icon: Theme.radio; tip: Tr.t("Radio"); onClicked: if (r.tracks.length) r.app.startRadio(r.tracks[0]) }
                IconButton { id: moreB; visible: r.isPlaylist; anchors.verticalCenter: parent.verticalCenter; size: 44; iconSize: 28; icon: "more_horiz"; tip: Tr.t("More options"); onClicked: r.app.playlistMenuFor(r.livePl, r.app.under(moreB)) }
                PillButton { visible: r.isLocal; anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Add folder"); icon: "create_new_folder"; onClicked: r.app.pickFolder() }
                PillButton { visible: r.isLocal; anchors.verticalCenter: parent.verticalCenter; text: r.app.scanning ? Tr.t("Scanning…") : Tr.t("Rescan"); icon: "refresh"; enabled: !r.app.scanning; onClicked: r.app.scanLocal() }
                IconButton { visible: r.isPlaylist && r.hiddenIds.length > 0; anchors.verticalCenter: parent.verticalCenter; size: 44; iconSize: 26; icon: r.showHidden ? "visibility" : "visibility_off"; tip: r.showHidden ? Tr.t("Hide hidden") : Tr.t("Show hidden (") + r.hiddenIds.length + ")"; onClicked: r.showHidden = !r.showHidden }
                IconButton { visible: r.isPlaylist && r.dupes.length > 0; anchors.verticalCenter: parent.verticalCenter; size: 44; iconSize: 26; icon: "content_copy"; tip: Tr.t("Duplicates (") + r.dupes.length + ")"; onClicked: r.app.openDupes(r.livePl) }
            }
            Row {
                visible: !r.isArtist && r.baseTracks.length > 6 && hero.width - acts.width > 260
                anchors.right: parent.right; anchors.rightMargin: 8; y: acts.y + 10; spacing: 8
                TextField {
                    id: ff
                    width: activeFocus || text !== "" ? 190 : 120; height: 36
                    Behavior on width { enabled: Theme.motion; NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
                    placeholderText: Tr.t("Filter"); color: Theme.fg; placeholderTextColor: Theme.fgVariant
                    font.family: Theme.bodyFont; font.pixelSize: 13; leftPadding: 34
                    text: r.filterText
                    background: Rectangle { radius: 4; color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.1); Txt { x: 9; anchors.verticalCenter: parent.verticalCenter; text: "search"; color: Theme.fgVariant; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 18 } }
                    onTextEdited: r.filterText = text
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: r.sortKey === "custom" ? Tr.t("Custom order") : (r.sortKey === "title" ? Tr.t("Title") : (r.sortKey === "artist" ? Tr.t("Artist") : Tr.t("Duration")))
                    color: soma.containsMouse ? Theme.fg : Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13
                    MouseArea { id: soma; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.sortKey = r.sortKey === "custom" ? "title" : (r.sortKey === "title" ? "artist" : (r.sortKey === "artist" ? "duration" : "custom")) }
                }
            }
            Columns { visible: r.tracks.length > 0; y: parent.height - 44; width: parent.width }
        }
    }
}
