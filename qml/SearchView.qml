import QtQuick
import QtQuick.Controls.Basic

Flickable {
    id: r
    required property var app
    readonly property string query: app.searchQuery
    readonly property bool hasResults: query !== "" && app.found !== null
    readonly property var found: hasResults ? app.found : ({songs: [], albums: [], artists: []})
    contentHeight: col.height + 16 + app.bottomPad
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar { contentItem: Rectangle { implicitWidth: 6; radius: 3; color: Theme.outline; opacity: 0.6 } }

    property string filter: "all" // all | songs | albums | artists
    onQueryChanged: { filter = "all"; contentY = 0 }
    function focusSearch() { if (own.item) own.item.focusSearch() }
    function run(q) { app.runSearch(q) }
    function albumSub(a) { return a.sub.replace(/^Album\s*•\s*/, "") }

    component Heading: Txt { x: 12; color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 24; font.weight: Font.Bold; font.letterSpacing: -0.3 }

    Column {
        id: col
        x: 12; y: 20
        width: r.width - 24
        spacing: 24

        Loader { id: own; z: 20; active: r.app.classic; visible: active; x: 12; width: parent.width - 24; height: active ? 50 : 0; sourceComponent: Component { SearchBox { host: r.app } } }

        // filters
        Row {
            visible: r.hasResults
            x: 12; spacing: 8
            Repeater {
                model: [{k: "all", t: Tr.t("All")}, {k: "songs", t: Tr.t("Songs")}, {k: "artists", t: Tr.t("Artists")}, {k: "albums", t: Tr.t("Albums")}]
                delegate: Chip { required property var modelData; text: modelData.t; on: r.filter === modelData.k; onClicked: r.filter = modelData.k }
            }
        }

        // recent
        Column {
            visible: r.query === "" && (r.app.settings.searchHistory || []).length > 0
            x: 12; width: parent.width - 24; spacing: 12
            Heading { x: 0; text: Tr.t("Recent searches") }
            Flow {
                width: parent.width; spacing: 8
                Repeater {
                    model: r.app.settings.searchHistory || []
                    delegate: Item {
                        id: hi
                        required property string modelData
                        width: Math.min(hl.implicitWidth + 50, parent.width); height: 36
                        Rectangle { anchors.fill: parent; radius: 18; color: hma.containsMouse ? Theme.containerHighest : Theme.containerHigh; Behavior on color { ColorAnimation { duration: Theme.quick } } }
                        Txt { id: hl; x: 16; width: parent.width - 50; anchors.verticalCenter: parent.verticalCenter; text: hi.modelData; elide: Text.ElideRight; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14 }
                        MouseArea { id: hma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.run(hi.modelData) }
                        IconButton { anchors.right: parent.right; anchors.rightMargin: 3; anchors.verticalCenter: parent.verticalCenter; size: 30; iconSize: 16; icon: "close"; tip: Tr.t("Remove"); onClicked: r.app.forgetSearch(hi.modelData) }
                    }
                }
            }
        }

        // browse
        Column {
            visible: r.query === ""
            x: 12; width: parent.width - 24; spacing: 14
            Heading { x: 0; text: Tr.t("Browse categories") }
            Grid {
                id: genres
                width: parent.width; spacing: 16
                columns: Math.max(2, Math.floor(width / 210))
                Repeater {
                    model: [
                        {n: Tr.t("Pop"), q: "pop hits", i: "music_note", a: "#ff4d6d", b: "#ffa63d"},
                        {n: Tr.t("Hip-Hop"), q: "hip hop hits", i: "headphones", a: "#6a5cf2", b: "#c777f2"},
                        {n: Tr.t("Electronic"), q: "electronic dance", i: "graphic_eq", a: "#5ecbf7", b: "#4bd67a"},
                        {n: Tr.t("Rock"), q: "rock classics", i: "electric_bolt", a: "#d9423c", b: "#f08a3c"},
                        {n: "R&B", q: "r&b soul", i: "mic", a: "#ff4a2e", b: "#ffa23d"},
                        {n: Tr.t("Indie"), q: "indie", i: "auto_awesome", a: "#5eeadb", b: "#3cc4e3"},
                        {n: Tr.t("Latin"), q: "latin hits", i: "local_fire_department", a: "#ff7a3d", b: "#f2c23d"},
                        {n: Tr.t("Chill"), q: "chill lofi", i: "spa", a: "#3cc4e3", b: "#3d8bff"},
                        {n: Tr.t("Dance"), q: "dance party", i: "bolt", a: "#2f7bff", b: "#7a7af0"},
                        {n: Tr.t("Jazz"), q: "jazz", i: "piano", a: "#8f5cf2", b: "#e0518f"},
                        {n: Tr.t("Classical"), q: "classical music", i: "library_music", a: "#46b58a", b: "#2f8fd9"},
                        {n: Tr.t("Workout"), q: "workout motivation", i: "fitness_center", a: "#e0412e", b: "#f2913d"}
                    ]
                    delegate: Rectangle {
                        id: tile
                        required property var modelData
                        width: (genres.width - genres.spacing * (genres.columns - 1)) / genres.columns; height: 120
                        radius: Theme.radiusPanel; clip: true
                        scale: tma.pressed ? 0.98 : (tma.containsMouse ? 1.02 : 1)
                        Behavior on scale { NumberAnimation { duration: Theme.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
                        gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: tile.modelData.a } GradientStop { position: 1; color: tile.modelData.b } }
                        Txt { x: parent.width - 78; y: parent.height - 84; text: tile.modelData.i; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 84; color: "#40ffffff"; rotation: 20 }
                        Txt { x: 16; y: 14; width: parent.width - 32; elide: Text.ElideRight; text: tile.modelData.n; color: "white"; font.family: Theme.headFont; font.pixelSize: 22; font.weight: Font.Bold }
                        MouseArea { id: tma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.run(tile.modelData.q) }
                    }
                }
            }
        }

        // loading
        Column {
            visible: r.app.searching
            x: 12; width: parent.width - 24; spacing: 8
            Txt { text: Tr.t("Searching…"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 15; bottomPadding: 8 }
            Repeater {
                model: 6
                delegate: Item {
                    width: parent.width; height: 48; opacity: 1 - index * 0.14
                    required property int index
                    Rectangle { width: 40; height: 40; radius: 4; color: Theme.container }
                    Rectangle { x: 52; y: 6; width: parent.width * 0.32; height: 10; radius: 5; color: Theme.container }
                    Rectangle { x: 52; y: 24; width: parent.width * 0.2; height: 10; radius: 5; color: Theme.container }
                }
            }
        }

        // results
        Row {
            id: topRow
            visible: r.filter === "all" && r.found.songs.length > 0
            width: parent.width; spacing: 16
            readonly property bool wide: width > 640
            readonly property var best: r.found.songs.length > 0 ? r.found.songs[0] : null
            Column {
                visible: topRow.wide
                width: topRow.width * 0.4; spacing: 10
                Heading { text: Tr.t("Top result") }
                Rectangle {
                    x: 12; width: parent.width - 12; height: 224; radius: Theme.radiusPanel
                    readonly property bool hot: bma.containsMouse || bpb.hovered
                    readonly property bool live: topRow.best !== null && r.app.cur !== null && r.app.cur.id === topRow.best.id
                    color: hot ? Theme.containerHigh : Theme.container
                    Behavior on color { ColorAnimation { duration: Theme.quick } }
                    function go() { live ? r.app.toggle() : r.app.playList(r.found.songs, 0) }
                    MouseArea { id: bma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => m.button === Qt.RightButton ? r.app.songMenuFor(topRow.best, bma.mapToItem(null, m.x, m.y)) : parent.go() }
                    Cover { x: 20; y: 20; width: 96; height: 96; radius: 6; source: topRow.best ? topRow.best.thumb : "" }
                    Txt { x: 20; y: 132; width: parent.width - 40; text: topRow.best ? topRow.best.title : ""; elide: Text.ElideRight; color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 28; font.weight: Font.Bold }
                    Txt { x: 20; y: 174; width: parent.width - 100; text: topRow.best ? Tr.t("Song") + " • " + topRow.best.artist : ""; elide: Text.ElideRight; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14 }
                    PlayButton {
                        id: bpb
                        anchors.right: parent.right; anchors.rightMargin: 20
                        visible: opacity > 0; opacity: parent.hot || parent.live ? 1 : 0; y: parent.height - 68 + (parent.hot || parent.live || !Theme.motion ? 0 : 8)
                        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                        Behavior on y { NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
                        playing: parent.live && r.app.playing; onClicked: parent.go()
                    }
                }
            }
            Column {
                width: topRow.wide ? topRow.width * 0.6 - 16 : topRow.width; spacing: 10
                Heading { text: Tr.t("Songs") }
                Column {
                    width: parent.width
                    Repeater {
                        model: r.found.songs.slice(0, 4)
                        delegate: SongRow { required property var modelData; required property int index; width: parent.width; app: r.app; song: modelData; list: r.found.songs; idx: index; numbered: false; showAlbum: false }
                    }
                }
            }
        }

        Column {
            visible: r.filter === "songs" && r.found.songs.length > 0
            width: parent.width
            Repeater {
                model: r.filter === "songs" ? r.found.songs.slice(0, 25) : []
                delegate: SongRow { required property var modelData; required property int index; width: col.width; app: r.app; song: modelData; list: r.found.songs; idx: index }
            }
        }

        Shelf {
            width: parent.width; cardWidth: 172
            visible: (r.filter === "all" || r.filter === "artists") && items.length > 0
            title: Tr.t("Artists"); items: r.found.artists
            describe: function(a) { return {title: a.title, sub: Tr.t("Artist"), thumb: a.thumb, round: true, playable: false} }
            onOpened: a => r.app.openArtist(a)
        }
        Shelf {
            width: parent.width
            visible: (r.filter === "all" || r.filter === "albums") && items.length > 0
            title: Tr.t("Albums"); items: r.found.albums
            describe: function(a) { return {title: a.title, sub: r.albumSub(a), thumb: a.thumb, playable: false} }
            onOpened: a => r.app.openAlbum(a)
        }

        Column {
            visible: r.filter === "all" && r.found.spotify !== undefined && r.found.spotify.length > 0
            width: parent.width; spacing: 10
            Heading { text: Tr.t("On Spotify") }
            Repeater {
                model: r.found.spotify ? r.found.spotify.slice(0, 6) : []
                delegate: SongRow { required property var modelData; width: col.width; app: r.app; song: modelData; spotify: true; numbered: false }
            }
        }
        Txt {
            visible: r.found.spotifyError !== undefined
            x: 12; text: r.found.spotifyError ? Tr.t("Spotify: ") + r.found.spotifyError : ""
            color: Theme.error; font.family: Theme.bodyFont; font.pixelSize: 13
        }
        Txt {
            visible: r.hasResults && !r.app.searching && r.found.songs.length === 0 && r.found.albums.length === 0 && r.found.artists.length === 0
            x: 12; width: parent.width - 24; wrapMode: Text.Wrap; text: Tr.t("Nothing found for “") + r.query + "”"; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 16
        }
    }
}
