import QtQuick
import QtQuick.Controls.Basic

Flickable {
    id: r
    required property var app
    contentHeight: col.height + 140
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar { contentItem: Rectangle { implicitWidth: 6; radius: 3; color: Theme.outline; opacity: 0.6 } }

    function playFrom(l, i) { if (r.app.cur && r.app.cur.id === l[i].id) r.app.toggle(); else r.app.playList(l, i) }
    readonly property string greetIcon: { var h = new Date().getHours(); return h < 5 ? "bedtime" : h < 12 ? "wb_twilight" : h < 18 ? "wb_sunny" : "nights_stay" }
    component SectionHead: Row {
        id: sh
        property string icon
        property string title
        property string button: ""
        property string buttonIcon: "arrow_forward"
        property string button2: ""
        property string button2Icon: "file_download"
        signal pressed()
        signal pressed2()
        width: parent.width; spacing: 14
        Item {
            width: 38; height: 38; anchors.verticalCenter: parent.verticalCenter
            ShaderEffect {
                anchors.fill: parent
                property size itemSize: Qt.size(width, height)
                property color color: Theme.primaryContainer
                property real amplitude: 2.2
                property real wavelength: 14
                property real phase: 0
                property real cornerRadius: 19
                fragmentShader: "qrc:/shaders/wavy_pill.frag.qsb"
            }
            Txt { anchors.centerIn: parent; text: sh.icon; color: Theme.fgPrimaryContainer; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 20 }
        }
        Txt { id: shT; text: sh.title; color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 24; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
        Squiggle { width: Math.max(0, sh.width - 38 - shT.width - (shB.visible ? shB.width + 14 : 0) - (shB2.visible ? shB2.width + 14 : 0) - 28); anchors.verticalCenter: parent.verticalCenter }
        PillButton { id: shB2; visible: sh.button2 !== ""; text: sh.button2; icon: sh.button2Icon; onClicked: sh.pressed2() }
        PillButton { id: shB; visible: sh.button !== ""; text: sh.button; icon: sh.buttonIcon; onClicked: sh.pressed() }
    }
    readonly property string greeting: {
        var h = new Date().getHours()
        return h < 5 ? Tr.t("Up late…") : h < 12 ? Tr.t("Good morning") : h < 18 ? Tr.t("Good afternoon") : Tr.t("Good evening")
    }

    // still, so an idle page draws nothing
    Repeater {
        model: [{x: 0.05, y: -90, s: 300, a: 0.07, p: 0.4}, {x: 0.55, y: -120, s: 340, a: 0.06, p: 2.0}, {x: 0.82, y: 40, s: 220, a: 0.05, p: 4.1}]
        delegate: ShaderEffect {
            required property var modelData
            x: r.width * modelData.x; y: modelData.y; width: modelData.s; height: modelData.s
            z: -1
            property size itemSize: Qt.size(width, height)
            property color color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, modelData.a)
            property real amplitude: 14
            property real wavelength: 64
            property real phase: modelData.p
            property real cornerRadius: width * 0.45
            fragmentShader: "qrc:/shaders/wavy_pill.frag.qsb"
        }
    }

    Column {
        id: col
        x: 28
        y: 26
        width: r.width - 56
        spacing: 22

        Column {
            spacing: 8
            Txt { text: Tr.t("Cloudify"); color: Theme.primary; font.family: Theme.headFont; font.pixelSize: 46; font.weight: Font.Bold; font.letterSpacing: -0.6 }
            Row {
                spacing: 12
                Rectangle {
                    width: 34; height: 34; radius: 17; color: Theme.secondaryContainer; anchors.verticalCenter: parent.verticalCenter
                    Txt { anchors.centerIn: parent; text: r.greetIcon; color: Theme.fgSecondaryContainer; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 20 }
                }
                Txt { text: r.greeting + (r.app.profile ? ", " + r.app.profile.name : ""); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 16; anchors.verticalCenter: parent.verticalCenter }
            }
        }

        // update
        Rectangle {
            visible: r.app.update.available === true
            width: parent.width; height: 64; radius: Theme.radiusNormal; color: Theme.primaryContainer
            Row {
                anchors.fill: parent; anchors.margins: 14; spacing: 14
                Txt { anchors.verticalCenter: parent.verticalCenter; text: "system_update"; color: Theme.fgPrimaryContainer; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 28 }
                Column {
                    anchors.verticalCenter: parent.verticalCenter; width: parent.width - 330
                    Txt { text: "Cloudify " + (r.app.update.latest || "") + " " + Tr.t("is available"); color: Theme.fgPrimaryContainer; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.DemiBold; elide: Text.ElideRight; width: parent.width }
                    Txt { text: r.app.updatePct >= 0 ? Tr.t("Downloading… ") + r.app.updatePct + "%" : (r.app.updateMsg !== "" ? r.app.updateMsg : (r.app.update.notes ? r.app.update.notes.split("\n")[0] : (r.app.update.current || ""))); color: Theme.fgPrimaryContainer; opacity: 0.8; font.family: Theme.bodyFont; font.pixelSize: 13; elide: Text.ElideRight; width: parent.width }
                }
            }
            PillButton {
                anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                variant: "filled"; enabled: r.app.updatePct < 0
                text: r.app.update.installable ? Tr.t("Update now") : Tr.t("Open download page"); icon: r.app.update.installable ? "download" : "open_in_new"
                onClicked: r.app.update.installable ? r.app.installUpdate() : Qt.openUrlExternally(r.app.update.page)
            }
        }

        // now playing
        Rectangle {
            width: parent.width
            height: 252
            radius: Theme.radiusLarge
            color: Theme.container
            border.width: 1
            border.color: Theme.outlineVariant
            clip: true
            Rectangle {
                anchors.fill: parent; radius: Theme.radiusLarge
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22) }
                    GradientStop { position: 0.7; color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.04) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            Row {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 24
                Cover {
                    width: parent.height; height: parent.height
                    radius: 22
                    source: r.app.cur ? r.app.cur.thumb : ""
                    MouseArea { anchors.fill: parent; enabled: r.app.cur !== null; cursorShape: Qt.PointingHandCursor; onClicked: r.app.immersive = true }
                }
                Column {
                    width: parent.width - parent.height - 24
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Txt { text: r.app.cur ? Tr.t("NOW PLAYING") : Tr.t("NOTHING PLAYING"); color: Theme.primary; font.family: Theme.bodyFont; font.pixelSize: 12; font.weight: Font.Bold; font.letterSpacing: 1.4 }
                    Txt {
                        text: r.app.cur ? r.app.cur.title : Tr.t("Search for a song")
                        color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 32; font.weight: Font.Bold
                        elide: Text.ElideRight; width: parent.width
                    }
                    Txt {
                        id: heroArtist
                        text: r.app.cur ? r.app.cur.artist : Tr.t("Your next favourite is a search away"); color: ham.containsMouse ? Theme.fg : Theme.fgVariant; font.underline: ham.containsMouse; font.family: Theme.bodyFont; font.pixelSize: 17; elide: Text.ElideRight; width: parent.width
                        MouseArea { id: ham; width: Math.min(heroArtist.implicitWidth, heroArtist.width); height: parent.height; enabled: r.app.cur !== null && r.app.cur.id.indexOf("local:") !== 0; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.app.goToArtist(r.app.cur.artist) }
                    }
                    Txt { visible: r.app.cur !== null && (r.app.cur.album || "") !== ""; text: r.app.cur && r.app.cur.album ? r.app.cur.album : ""; color: Qt.rgba(Theme.fgVariant.r, Theme.fgVariant.g, Theme.fgVariant.b, 0.6); font.family: Theme.bodyFont; font.pixelSize: 14; elide: Text.ElideRight; width: parent.width }
                    Item { width: 1; height: 8 }
                    Row {
                        spacing: 14
                        WavyButton {
                            width: 56; height: 56
                            icon: r.app.playing ? "pause" : "play_arrow"
                            onClicked: r.app.toggle()
                        }
                        Txt { text: r.app.loading ? Tr.t("Loading…") : (r.app.playing ? Tr.t("Pause") : Tr.t("Play")); color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; width: Math.min(implicitWidth, 260) }
                        PillButton { visible: r.app.cur !== null; text: Tr.t("Start radio"); icon: Theme.radio; anchors.verticalCenter: parent.verticalCenter; onClicked: r.app.startRadio(r.app.cur) }
                        IconButton { id: heroMore; visible: r.app.cur !== null; icon: "more_horiz"; tip: Tr.t("More options"); anchors.verticalCenter: parent.verticalCenter; onClicked: r.app.songMenuFor(r.app.cur, heroMore.mapToItem(null, 0, heroMore.height)) }
                    }
                    WaveSeek {
                        width: parent.width
                        position: r.app.position; duration: r.app.duration; playing: r.app.playing
                        onSeeked: ms => r.app.seek(ms)
                    }
                }
            }
        }

        // quick cards
        Row {
            width: parent.width
            spacing: 16
            Repeater {
                model: [
                    {t: Tr.t("Liked songs"), s: r.app.lib.liked.length + " " + Tr.t("liked"), i: "favorite", go: "liked"},
                    {t: Tr.t("Your playlists"), s: r.app.lib.playlists.length + (" " + (r.app.lib.playlists.length === 1 ? Tr.t("collection") : Tr.t("collections"))), i: "library_music", go: "playlists"}
                ]
                delegate: Item {
                    id: card
                    required property var modelData
                    width: (col.width - 16) / 2
                    height: 84
                    scale: ma.pressed ? 0.98 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
                    Rectangle { anchors.fill: parent; radius: Theme.radiusNormal; color: Theme.containerHigh; Rectangle { anchors.fill: parent; radius: parent.radius; color: Theme.fg; opacity: ma.containsMouse ? 0.06 : 0 } }
                    Row {
                        anchors.fill: parent; anchors.margins: 14; spacing: 14
                        Item {
                            width: 56; height: 56
                            Rectangle { anchors.fill: parent; radius: 18; color: Theme.primaryContainer }
                            Txt { anchors.centerIn: parent; text: card.modelData.i; color: Theme.fgPrimaryContainer; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 24 }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Txt { text: card.modelData.t; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 16; font.weight: Font.DemiBold }
                            Txt { text: card.modelData.s; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13 }
                        }
                    }
                    Txt { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; text: "chevron_right"; color: Theme.fgVariant; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 24; x: 0; opacity: ma.containsMouse ? 1 : 0.7 }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.app.openPage(card.modelData.go) }
                }
            }
        }

        // daily mixes
        Column {
            visible: r.app.mixes.length > 0 || r.app.mixNote !== ""
            width: parent.width; spacing: 12
            SectionHead { icon: "auto_awesome"; title: Tr.t("Daily mixes"); button: r.app.mixes.length > 0 ? (r.app.mixBusy ? Tr.t("Mixing…") : Tr.t("Remix")) : ""; buttonIcon: "shuffle"; onPressed: if (!r.app.mixBusy) r.app.remix(true) }
            Txt { visible: r.app.mixes.length === 0; text: r.app.mixNote; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14 }
            Shelf {
                bare: true; x: -12; width: parent.width + 24; items: r.app.mixes; cardWidth: 200; artRadius: 22
                describe: function(m) { return {title: m.name, sub: m.desc, pl: m, playing: r.app.playing && r.app.context === "mix:" + m.name} }
                onOpened: m => r.app.openMix(m)
                onPlayed: m => r.app.context === "mix:" + m.name ? r.app.toggle() : r.app.playAll(m.tracks, "mix:" + m.name)
            }
        }

        // because you listened to
        Column {
            visible: r.app.similarItems.length > 0
            width: parent.width; spacing: 12
            SectionHead { icon: "radio"; title: Tr.t("Because you listened to ") + r.app.similarArtist }
            Shelf {
                bare: true; x: -12; width: parent.width + 24; items: r.app.similarItems; cardWidth: 174; artRadius: 22
                describe: function(s) { return {title: s.title, sub: s.artist, thumb: s.thumb, playing: r.app.playing && r.app.cur !== null && r.app.cur.id === s.id} }
                onOpened: (s, i) => r.playFrom(items, i)
                onPlayed: (s, i) => r.playFrom(items, i)
                onMenu: (s, pos) => r.app.songMenuFor(s, pos)
            }
        }

        // recently played
        Column {
            visible: r.app.recent.length > 0
            width: parent.width; spacing: 12
            SectionHead { icon: "history"; title: Tr.t("Recently played") }
            Shelf {
                bare: true; x: -12; width: parent.width + 24; items: r.app.recent; cardWidth: 174; artRadius: 22
                describe: function(s) { return {title: s.title, sub: s.artist, thumb: s.thumb, playing: r.app.playing && r.app.cur !== null && r.app.cur.id === s.id} }
                onOpened: (s, i) => r.playFrom(items, i)
                onPlayed: (s, i) => r.playFrom(items, i)
                onMenu: (s, pos) => r.app.songMenuFor(s, pos)
            }
        }

        // playlists
        SectionHead {
            icon: r.app.pinnedList.length > 0 ? "push_pin" : "library_music"
            title: r.app.pinnedList.length > 0 ? Tr.t("Pinned playlists") : Tr.t("Playlists")
            button: r.app.lib.playlists.length > 0 ? Tr.t("See All") : Tr.t("Import")
            buttonIcon: r.app.lib.playlists.length > 0 ? "arrow_forward" : "file_download"
            button2: r.app.lib.playlists.length > 0 ? Tr.t("Import") : ""
            onPressed2: r.app.openImport()
            onPressed: r.app.lib.playlists.length > 0 ? r.app.openPage("playlists") : r.app.openImport()
        }
        Flow {
            x: -12; width: parent.width + 24
            Repeater {
                model: r.app.pinnedList.length > 0 ? r.app.pinnedList : r.app.lib.playlists
                delegate: MediaCard {
                    required property var modelData
                    readonly property string ctx: "playlist:" + modelData.id
                    width: 200; artRadius: 22
                    pl: modelData; title: modelData.name; sub: modelData.tracks.length + " " + (modelData.tracks.length === 1 ? Tr.t("song") : Tr.t("songs"))
                    playable: modelData.tracks.length > 0; playing: r.app.playing && r.app.context === ctx
                    onOpened: r.app.openPlaylist(modelData)
                    onPlayed: r.app.context === ctx ? r.app.toggle() : r.app.playAll(modelData.tracks, ctx)
                    onMenu: pos => r.app.playlistMenuFor(modelData, pos)
                }
            }
            Txt {
                visible: r.app.lib.playlists.length === 0; leftPadding: 12
                text: Tr.t("No playlists yet. Create one with ＋ in the sidebar, or import one.")
                color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14
            }
        }
    }
}
