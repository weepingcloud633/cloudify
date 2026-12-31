import QtQuick
import QtQuick.Controls.Basic

Rectangle {
    id: r
    required property var app
    property bool compact: false
    property bool canExpand: true
    property string filter: "" // "" | playlists | pinned | artists | albums
    property bool byName: false
    property bool finding: false
    readonly property bool menuOpen: addMenu.opened
    signal toggled()
    radius: Theme.radiusPanel
    color: Theme.surface
    clip: true

    readonly property bool hasArtists: (app.lib.saved || []).some(function(s) { return s.browseId.indexOf("UC") === 0 })
    readonly property bool hasAlbums: (app.lib.saved || []).some(function(s) { return s.browseId.indexOf("UC") !== 0 })
    property var rows: []
    property string rowsKey: ""
    function build() {
        var out = [], q = finding ? find.text.trim().toLowerCase() : ""
        if (filter === "") {
            out.push({page: "liked", icon: "favorite", name: Tr.t("Liked songs"), sub: Tr.t("Playlist") + " • " + app.lib.liked.length + " " + (app.lib.liked.length === 1 ? Tr.t("song") : Tr.t("songs")), pinned: true})
            out.push({page: "releases", icon: "new_releases", name: Tr.t("New releases"), sub: Tr.t("By artists you play")})
            out.push({page: "songs", icon: "music_note", name: Tr.t("Songs"), sub: Tr.t("Everything you like or play")})
            out.push({page: "local", icon: "folder_open", name: Tr.t("Local Files"), sub: Tr.t("On this computer")})
        }
        var pls = filter === "artists" || filter === "albums" ? [] : app.lib.playlists.slice()
        if (byName) pls.sort(function(a, b) { return a.name.localeCompare(b.name) })
        pls = pls.filter(function(p) { return p.pinned === true }).concat(filter === "pinned" ? [] : pls.filter(function(p) { return p.pinned !== true }))
        for (var i = 0; i < pls.length; i++) out.push({page: "playlist", pl: pls[i], name: pls[i].name, pinned: pls[i].pinned === true, sub: Tr.t("Playlist") + " • " + pls[i].tracks.length + " " + (pls[i].tracks.length === 1 ? Tr.t("song") : Tr.t("songs"))})
        ;(app.lib.saved || []).forEach(function(s) {
            var artist = s.browseId.indexOf("UC") === 0
            if (filter === "" || filter === (artist ? "artists" : "albums")) out.push({page: artist ? "artist" : "playlist", saved: s, name: s.title, sub: artist ? Tr.t("Artist") : Tr.t("Album") + (s.sub ? " • " + s.sub : "")})
        })
        if (q !== "") out = out.filter(function(x) { return x.name.toLowerCase().indexOf(q) >= 0 })
        // a like re-reads the library: keep the rows unless something shown changed
        var key = out.map(function(x) { return [x.page, x.name, x.sub, x.pinned, x.saved ? x.saved.browseId : "", x.pl ? x.pl.id + x.pl.cover + x.pl.tracks.slice(0, 40).map(function(t) { return t.thumb }).join() : ""].join("|") }).join("\n")
        if (key === rowsKey) return
        var y = list.contentY
        rowsKey = key; rows = out
        list.forceLayout(); list.contentY = y; list.returnToBounds()
    }
    onFilterChanged: build()
    onByNameChanged: build()
    onFindingChanged: { if (!finding) find.text = ""; build() }
    Component.onCompleted: build()
    Connections { target: r.app; function onLibChanged() { r.build() } }
    Connections { target: Tr; function onDictChanged() { r.build() } }

    Item {
        id: head
        width: parent.width; height: 56
        Item {
            x: r.compact ? (r.width - 40) / 2 : 12; anchors.verticalCenter: parent.verticalCenter; width: r.compact ? 40 : title.x + title.implicitWidth; height: 40
            Txt { width: 40; height: 40; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: Theme.library; color: hma.containsMouse ? Theme.fg : Theme.fgVariant; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 26; Behavior on color { ColorAnimation { duration: Theme.quick } } }
            Txt { id: title; visible: !r.compact; x: 44; anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Your Library"); color: hma.containsMouse ? Theme.fg : Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 16; font.weight: Font.Bold; Behavior on color { ColorAnimation { duration: Theme.quick } } }
            MouseArea { id: hma; anchors.fill: parent; hoverEnabled: true; enabled: r.canExpand; cursorShape: Qt.PointingHandCursor; onClicked: r.toggled() }
            Accessible.role: Accessible.Button
            Accessible.name: Tr.t("Your Library")
        }
        IconButton { id: addB; visible: !r.compact; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; size: 36; icon: Theme.add; tip: Tr.t("Create or import"); onClicked: addMenu.popup(r.app.under(addB)) }
    }
    PopMenu {
        id: addMenu
        width: 224
        MenuRow { icon: "playlist_add"; text: Tr.t("New Playlist"); onClicked: { addMenu.close(); r.app.openEditor(null) } }
        MenuRow { icon: Theme.import_; text: Tr.t("Import playlist"); onClicked: { addMenu.close(); r.app.openImport() } }
    }

    Row {
        id: chips
        visible: !r.compact
        x: 14; y: 58; spacing: 8
        Chip { visible: r.filter !== ""; text: "✕"; onClicked: r.filter = "" }
        Chip { visible: r.filter === "" || on; text: Tr.t("Playlists"); on: r.filter === "playlists"; onClicked: r.filter = on ? "" : "playlists" }
        Chip { visible: on || r.filter === "" && r.app.pinnedList.length > 0 && !r.hasArtists; text: Tr.t("Pinned"); on: r.filter === "pinned"; onClicked: r.filter = on ? "" : "pinned" }
        Chip { visible: on || r.filter === "" && r.hasArtists; text: Tr.t("Artists"); on: r.filter === "artists"; onClicked: r.filter = on ? "" : "artists" }
        Chip { visible: on || r.filter === "" && r.hasAlbums; text: Tr.t("Albums"); on: r.filter === "albums"; onClicked: r.filter = on ? "" : "albums" }
    }
    Item {
        id: tools
        visible: !r.compact
        x: 8; y: 98; width: parent.width - 16; height: 38
        IconButton { id: findB; size: 36; iconSize: 20; icon: "search"; tip: Tr.t("Search in Your Library"); active: r.finding; anchors.verticalCenter: parent.verticalCenter; onClicked: { r.finding = !r.finding; if (r.finding) find.forceActiveFocus() } }
        TextField {
            id: find
            x: 38; anchors.verticalCenter: parent.verticalCenter; height: 32; width: r.finding ? parent.width - 38 - sortT.width - 24 : 0
            Behavior on width { enabled: Theme.motion; NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
            visible: width > 1; clip: true
            placeholderText: Tr.t("Search"); color: Theme.fg; placeholderTextColor: Theme.fgVariant
            font.family: Theme.bodyFont; font.pixelSize: 13; leftPadding: 10
            background: Rectangle { radius: 4; color: Theme.containerHigh }
            onTextChanged: r.build()
            Keys.onEscapePressed: r.finding = false
        }
        Txt {
            id: sortT
            anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
            text: r.byName ? Tr.t("Alphabetical") : Tr.t("Custom order"); color: sma.containsMouse ? Theme.fg : Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13
            MouseArea { id: sma; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.byName = !r.byName }
        }
    }

    ListView {
        id: list
        x: r.compact ? 4 : 8; y: r.compact ? 56 : 140; width: parent.width - 2 * x; height: parent.height - y - 6
        clip: true; boundsBehavior: Flickable.StopAtBounds
        model: r.rows
        ScrollBar.vertical: Bar { visible: !r.compact; }
        footer: Item {
            width: list.width; height: r.app.lib.playlists.length === 0 && !r.compact ? 120 : 0; visible: height > 0
            Rectangle {
                anchors.fill: parent; anchors.margins: 6; radius: Theme.radiusPanel; color: Theme.container
                Txt { x: 14; y: 14; width: parent.width - 28; text: Tr.t("Create your first playlist"); elide: Text.ElideRight; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.Bold }
                PillButton { x: 14; y: 46; height: 36; variant: "filled"; text: Tr.t("New Playlist"); onClicked: r.app.openEditor(null) }
            }
        }
        delegate: Item {
            id: it
            required property var modelData
            readonly property bool here: !modelData.saved && r.app.page === modelData.page && (!modelData.pl || (r.app.shownPlaylist !== null && r.app.shownPlaylist.id === modelData.pl.id))
            readonly property bool source: r.app.cur !== null && !modelData.saved && r.app.context === (modelData.pl ? "playlist:" + modelData.pl.id : modelData.page)
            width: ListView.view.width; height: 64
            Accessible.role: Accessible.Button
            Accessible.name: modelData.name
            Rectangle {
                anchors.fill: parent; radius: 6; color: Theme.fg
                opacity: ma.pressed ? 0.14 : (it.here ? 0.1 : (ma.containsMouse ? 0.06 : 0))
                Behavior on opacity { NumberAnimation { duration: Theme.quick } }
            }
            Item {
                id: art
                x: 8; anchors.verticalCenter: parent.verticalCenter; width: 48; height: 48
                Loader { anchors.fill: parent; active: it.modelData.pl !== undefined; sourceComponent: Component { PlaylistArt { radius: 4; pl: it.modelData.pl } } }
                Loader { anchors.fill: parent; active: it.modelData.saved !== undefined; sourceComponent: Component { Cover { radius: it.modelData.page === "artist" ? 24 : 4; source: it.modelData.saved.thumb || "" } } }
                Rectangle {
                    visible: !it.modelData.pl && !it.modelData.saved; anchors.fill: parent; radius: 4
                    gradient: Gradient { GradientStop { position: 0; color: it.modelData.page === "liked" ? Theme.primary : Theme.containerHighest } GradientStop { position: 1; color: it.modelData.page === "liked" ? Theme.primaryContainer : Theme.containerHigh } }
                    Txt { anchors.centerIn: parent; text: it.modelData.icon || ""; color: it.modelData.page === "liked" ? Theme.fgPrimary : Theme.fgVariant; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 22 }
                }
            }
            Column {
                visible: !r.compact
                anchors.left: art.right; anchors.leftMargin: 12; anchors.right: parent.right; anchors.rightMargin: it.source ? 34 : 10; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                Txt { width: parent.width; text: it.modelData.name; elide: Text.ElideRight; color: it.source ? Theme.primary : Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.Medium }
                Row {
                    width: parent.width; spacing: 4
                    Txt { id: pin; visible: it.modelData.pinned === true; text: "push_pin"; color: Theme.primary; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                    Txt { width: parent.width - (pin.visible ? pin.width + 4 : 0); text: it.modelData.sub; elide: Text.ElideRight; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13 }
                }
            }
            Txt { visible: it.source && !r.compact; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: r.app.playing ? "volume_up" : "volume_mute"; color: Theme.primary; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 18 }
            MouseArea {
                id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: m => {
                    if (m.button === Qt.RightButton) { if (it.modelData.pl) r.app.playlistMenuFor(it.modelData.pl, ma.mapToItem(null, m.x, m.y)) }
                    else if (it.modelData.pl) r.app.openPlaylist(it.modelData.pl)
                    else if (it.modelData.saved) r.app.openSaved(it.modelData.saved)
                    else r.app.page = it.modelData.page
                }
            }
            Loader {
                active: r.compact && ma.containsMouse
                sourceComponent: Component { ToolTip { parent: it; visible: true; delay: 400; x: it.width + 6; y: 14; contentItem: Txt { text: it.modelData.name; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 13 } background: Rectangle { radius: 6; color: Theme.containerHighest } } }
            }
        }
    }
    Txt {
        visible: r.rows.length === 0 && !r.compact
        x: 20; y: 156; width: parent.width - 40; wrapMode: Text.Wrap
        text: r.filter === "pinned" && !r.finding ? Tr.t("Right-click a playlist to pin it") : Tr.t("Nothing here yet")
        color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14
    }
}
