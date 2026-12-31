import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtCore

// Sections on the left, the chosen one on the right.
Item {
    id: r
    required property var app
    property string section: "profile"
    function showPlugins() { section = "plugins" } // for the self-test
    readonly property var sections: [
        {k: "profile", t: Tr.t("Profile"), i: "person", c: profileS}, {k: "look", t: Tr.t("Appearance"), i: "palette", c: lookS},
        {k: "immersive", t: Tr.t("Immersive player"), i: "open_in_full", c: immersiveS}, {k: "playback", t: Tr.t("Playback"), i: "play_circle_outline", c: playbackS},
        {k: "library", t: Tr.t("Library and storage"), i: "folder_open", c: libraryS}, {k: "accounts", t: Tr.t("Connections"), i: "link", c: accountsS},
        {k: "plugins", t: Tr.t("Plugins"), i: "extension", c: pluginsS}, {k: "system", t: Tr.t("Windows"), i: "desktop_windows", c: systemS},
        {k: "keys", t: Tr.t("Shortcuts"), i: "keyboard", c: keysS}, {k: "about", t: Tr.t("Updates and about"), i: "info", c: aboutS}
    ]
    readonly property var now: sections.filter(function(s) { return s.k === section })[0]
    property var cache: ({bytes: 0, files: 0})
    function refreshCache() { cache = JSON.parse(app.api.cacheInfo()) }
    function size(b) { return b > 1073741824 ? (b / 1073741824).toFixed(1) + " GB" : Math.round(b / 1048576) + " MB" }

    component Card: Column {
        default property alias content: inner.data
        property string heading
        width: parent ? parent.width : 0; spacing: 8
        Txt { visible: text !== ""; text: parent.heading; color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 18; font.weight: Font.DemiBold }
        Rectangle {
            width: parent.width; height: inner.implicitHeight + 32; radius: 12; color: Theme.container
            Column { id: inner; x: 20; y: 16; width: parent.width - 40; spacing: 16 }
        }
    }

    component Row2: Item {
        default property alias control: slot.data
        property string title
        property string hint
        width: parent.width
        height: Math.max(44, txt.implicitHeight)
        Column {
            id: txt
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - slot.width - 20
            spacing: 2
            Txt { text: title; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.DemiBold }
            Txt { visible: hint !== ""; text: hint; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13; wrapMode: Text.Wrap; width: parent.width }
        }
        Item { id: slot; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: childrenRect.width; height: childrenRect.height }
    }

    component Toggle: Item {
        id: t
        property bool on: false
        signal flipped(bool value)
        width: 56; height: 32
        Rectangle { anchors.fill: parent; radius: 16; color: t.on ? Theme.primary : Theme.containerHighest; border.width: t.on ? 0 : 2; border.color: Theme.outline
            Behavior on color { ColorAnimation { duration: Theme.quick } } }
        Rectangle {
            width: t.on ? 24 : 16; height: width; radius: width / 2
            x: t.on ? parent.width - width - 4 : 8; anchors.verticalCenter: parent.verticalCenter
            color: t.on ? Theme.fgPrimary : Theme.outline
            Behavior on x { NumberAnimation { duration: Theme.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
            Behavior on width { NumberAnimation { duration: Theme.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: t.flipped(!t.on) }
    }

    property var devices: []
    Sheet {
        id: langMenu
        padding: 12; width: 320
        contentItem: Column {
            spacing: 2
            Txt { text: Tr.t("Language"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 18; font.weight: Font.Bold; leftPadding: 8; topPadding: 4; bottomPadding: 8 }
            NavItem { width: 300; icon: "translate"; text: Tr.t("Automatic"); selected: r.app.settings.language === "auto"; onClicked: { r.app.setSetting("language", "auto"); langMenu.close() } }
            Repeater {
                model: Tr.names
                delegate: NavItem {
                    required property var modelData
                    width: 300; icon: "translate"; text: modelData.name; selected: r.app.settings.language === modelData.code
                    onClicked: { r.app.setSetting("language", modelData.code); langMenu.close() }
                }
            }
        }
    }
    Sheet {
        id: devMenu
        padding: 12; width: 360
        contentItem: Column {
            spacing: 2
            Txt { text: Tr.t("Output device"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 18; font.weight: Font.Bold; leftPadding: 8; topPadding: 4; bottomPadding: 8 }
            Repeater {
                model: r.devices
                delegate: NavItem {
                    required property var modelData
                    required property int index
                    width: 340; icon: "speaker"; text: index === 0 ? modelData + " (default)" : modelData
                    selected: (r.app.settings.outputDevice === "" && index === 0) || r.app.settings.outputDevice === modelData
                    onClicked: { r.app.setSetting("outputDevice", index === 0 ? "" : modelData); r.app.api.audioDevice(index === 0 ? "" : modelData); devMenu.close() }
                }
            }
        }
    }

    component Segmented: Row {
        id: s
        property var options: [] // [{v, t}]
        property var current
        signal picked(var value)
        spacing: 4
        Repeater {
            model: s.options
            delegate: Item {
                required property var modelData
                width: lbl.implicitWidth + 28; height: 36
                scale: sma.pressed ? 0.97 : 1
                Behavior on scale { NumberAnimation { duration: Theme.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
                Rectangle { anchors.fill: parent; radius: 18; color: s.current === modelData.v ? Theme.primaryContainer : Theme.containerHighest }
                Txt { id: lbl; anchors.centerIn: parent; text: modelData.t; color: s.current === modelData.v ? Theme.fgPrimaryContainer : Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold }
                MouseArea { id: sma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: s.picked(parent.modelData.v) }
            }
        }
    }

    Component.onCompleted: refreshCache()

    Flickable {
        x: 16; width: 232; height: parent.height
        contentHeight: side.height + 32 + r.app.bottomPad
        interactive: contentHeight > height
        clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: side
            y: 24; width: 232; spacing: 2
            Item {
                width: parent.width; height: 40
                activeFocusOnTab: true
                Keys.onReturnPressed: r.app.leaveSettings()
                Keys.onSpacePressed: r.app.leaveSettings()
                Accessible.role: Accessible.Button
                Accessible.name: Tr.t("Back")
                Accessible.onPressAction: r.app.leaveSettings()
                Rectangle { anchors.fill: parent; radius: 8; color: Theme.fg; opacity: backMa.containsMouse || parent.activeFocus ? 0.06 : 0; Behavior on opacity { NumberAnimation { duration: Theme.quick } } }
                Txt { x: 12; width: 20; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignHCenter; text: "arrow_back"; color: Theme.fg; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 20 }
                Txt { x: 44; anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Back"); color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold }
                Txt { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: "Esc"; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12 }
                MouseArea { id: backMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.app.leaveSettings() }
            }
            Txt { x: 12; height: 52; topPadding: 8; text: Tr.t("Settings"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 28; font.weight: Font.Bold }
            Repeater {
                model: r.sections
                delegate: Item {
                    id: it
                    required property var modelData
                    readonly property bool on: r.section === modelData.k
                    width: side.width; height: 40
                    activeFocusOnTab: true
                    Keys.onReturnPressed: r.section = modelData.k
                    Keys.onSpacePressed: r.section = modelData.k
                    Accessible.role: Accessible.PageTab
                    Accessible.name: modelData.t
                    Accessible.onPressAction: r.section = modelData.k
                    Rectangle { anchors.fill: parent; radius: 8; color: Theme.fg; opacity: it.on ? 0.12 : (sm.containsMouse || it.activeFocus ? 0.06 : 0); Behavior on opacity { NumberAnimation { duration: Theme.quick } } }
                    Txt { x: 12; width: 20; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignHCenter; text: it.modelData.i; color: it.on ? Theme.primary : Theme.fgVariant; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 20 }
                    Txt { x: 44; width: parent.width - 56; anchors.verticalCenter: parent.verticalCenter; text: it.modelData.t; elide: Text.ElideRight; color: it.on ? Theme.fg : Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: it.on ? Font.DemiBold : Font.Medium }
                    MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.section = it.modelData.k }
                }
            }
        }
    }
    Rectangle { x: 264; y: 24; width: 1; height: parent.height - 48; color: Theme.fg; opacity: 0.08 }
    Flickable {
        id: view
        x: 265; width: parent.width - x; height: parent.height
        contentHeight: page.height + 32 + r.app.bottomPad
        clip: true; boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: Bar { }
        Column {
            id: page
            x: 32; y: 24; width: Math.min(view.width - 64, 760); spacing: 16
            Txt { height: 36; text: r.now.t; color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 24; font.weight: Font.Bold }
            Loader { width: parent.width; sourceComponent: r.now.c; onLoaded: view.contentY = 0 }
        }
    }

    Component {
        id: profileS
        Column {
            spacing: 24
            Card {
                heading: ""
                Row {
                    spacing: 18
                    Item {
                        width: 84; height: 84
                        Rectangle { anchors.fill: parent; radius: 42; color: r.app.profile ? r.app.profile.color : Theme.primary
                            Txt { anchors.centerIn: parent; text: r.app.profile ? r.app.profile.name.charAt(0).toUpperCase() : "?"; color: "#141414"; font.family: Theme.headFont; font.pixelSize: 36; font.weight: Font.Bold } }
                        Cover { anchors.fill: parent; radius: 42; visible: r.app.profile !== null && r.app.profile.avatar !== ""; source: r.app.profile ? r.app.profile.avatar : "" }
                    }
                    Column {
                        spacing: 10
                        TextField {
                            id: nameEdit
                            width: 260; height: 46
                            text: r.app.profile ? r.app.profile.name : ""
                            placeholderText: Tr.t("Your name"); color: Theme.fg; placeholderTextColor: Theme.fgVariant
                            font.family: Theme.bodyFont; font.pixelSize: 16; leftPadding: 18; maximumLength: 24
                            background: Rectangle { radius: 23; color: Theme.containerHigh; border.width: nameEdit.activeFocus ? 2 : 0; border.color: Theme.primary }
                            onEditingFinished: r.app.saveProfile(text, r.app.profile.color)
                        }
                        Row {
                            spacing: 8
                            PillButton { text: Tr.t("Choose picture"); icon: "image"; onClicked: r.app.pickImage() }
                            PillButton { text: Tr.t("Remove"); variant: "text"; visible: r.app.profile !== null && r.app.profile.avatar !== ""; onClicked: r.app.clearAvatar() }
                        }
                    }
                }
                Row2 {
                    title: Tr.t("Profile color"); hint: Tr.t("Used when you have no picture.")
                    Row {
                        spacing: 8
                        Repeater {
                            model: ["#8fb8ff", "#b69df8", "#f29fc8", "#f4a98a", "#e6c35c", "#7fd6a7"]
                            delegate: Rectangle {
                                required property string modelData
                                width: 30; height: 30; radius: 15; color: modelData
                                border.width: r.app.profile && r.app.profile.color === modelData ? 3 : 0; border.color: Theme.fg
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: r.app.saveProfile(nameEdit.text, parent.modelData) }
                            }
                        }
                    }
                }
            }
        }
    }
    Component {
        id: lookS
        Column {
            spacing: 24
            Card {
                heading: Tr.t("Layout and language")
                Row2 {
                    title: Tr.t("Layout"); hint: Tr.t("Spotify: library on the left, player along the bottom. Cloudify: the original home page, sidebar and floating player.")
                    Segmented { options: [{v: "spotify", t: "Spotify"}, {v: "cloudify", t: "Cloudify"}]; current: r.app.classic ? "cloudify" : "spotify"; onPicked: v => r.app.saveUi("layout", v) }
                }
                Row2 {
                    title: Tr.t("Language"); hint: r.app.settings.language === "auto" ? Tr.t("Automatic") : (Tr.names.filter(function(n) { return n.code === r.app.settings.language })[0] || {name: "English"}).name
                    PillButton { text: Tr.t("Choose"); icon: "translate"; onClicked: langMenu.open() }
                }
            }
            Card {
                heading: Tr.t("Colors")
                Row2 {
                    title: Tr.t("Mode")
                    Segmented { options: [{v: "dark", t: Tr.t("Dark")}, {v: "light", t: Tr.t("Light")}, {v: "amoled", t: Tr.t("AMOLED")}]; current: r.app.settings.themeMode; onPicked: v => r.app.setSetting("themeMode", v) }
                }
                MoreFlow {
                    width: parent.width; title: Tr.t("Color themes"); rowHeight: 104
                    Repeater {
                        model: Themes.families
                        delegate: Item {
                            id: th
                            required property var modelData
                            readonly property var p: Theme.dark ? modelData.dark : modelData.light
                            width: 120; height: 104
                            scale: thma.pressed ? 0.98 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
                            Rectangle {
                                width: parent.width; height: 76; radius: 12; color: th.p[0]
                                border.width: r.app.settings.themeId === th.modelData.id ? 2 : 1; border.color: r.app.settings.themeId === th.modelData.id ? th.p[9] : Qt.rgba(1, 1, 1, 0.15)
                                Rectangle { x: 10; y: 10; width: parent.width - 20; height: 34; radius: 6; color: th.p[2]
                                    Rectangle { x: 8; y: 9; width: 40; height: 6; radius: 3; color: th.p[6] }
                                    Rectangle { x: 8; y: 20; width: 26; height: 5; radius: 2.5; color: th.p[7] } }
                                Row { x: 12; y: 52; spacing: 6
                                    Repeater { model: [9, 10, 11]; delegate: Rectangle { required property int modelData; width: 14; height: 14; radius: 7; color: th.p[modelData] } } }
                            }
                            Txt { y: 82; width: parent.width; text: th.modelData.name; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13 }
                            MouseArea { id: thma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.app.setSetting("themeId", th.modelData.id) }
                        }
                    }
                }
                Row2 {
                    title: Tr.t("Accent color"); hint: Tr.t("Pick one, or let the colors follow the playing album art.")
                    PillButton { text: Tr.t("Follow album art"); variant: r.app.settings.accent === "" ? "filled" : "tonal"; onClicked: { r.app.setSetting("themeId", ""); r.app.setSetting("accent", "") } }
                }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: [["Lavender", "#b8a4f0"], ["Ocean", "#6cb4ff"], ["Mint", "#6fd6a8"], ["Rose", "#f48fb1"], ["Amber", "#f2b45c"], ["Coral", "#ff8a6b"], ["Slate", "#9fb3c8"], ["Lime", "#b5d96a"]]
                        delegate: Item {
                            required property var modelData
                            width: 80; height: 64
                            scale: tma.pressed ? 0.96 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.quick } }
                            Rectangle { x: 12; width: 56; height: 40; radius: 12; color: modelData[1]
                                border.width: r.app.settings.accent === modelData[1] ? 3 : 0; border.color: Theme.fg }
                            Txt { y: 44; width: parent.width; text: modelData[0]; horizontalAlignment: Text.AlignHCenter; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12 }
                            MouseArea { id: tma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { r.app.setSetting("themeId", ""); r.app.setSetting("accent", parent.modelData[1]) } }
                        }
                    }
                }
                Row2 {
                    title: Tr.t("Colors follow the album art"); hint: Tr.t("Off keeps the default lavender theme.")
                    Toggle { on: r.app.settings.dynamicColor; onFlipped: v => r.app.setSetting("dynamicColor", v) }
                }
            }
            Card {
                heading: Tr.t("Motion")
                Row2 {
                    title: Tr.t("Reduce motion"); hint: Tr.t("Stops the waves, the scallops that turn and the flowing backdrop. Presses and fades stay.")
                    Toggle { on: r.app.settings.reduceMotion; onFlipped: v => r.app.setSetting("reduceMotion", v) }
                }
            }
        }
    }
    Component {
        id: immersiveS
        Column {
            spacing: 24
            Card {
                heading: ""
                LookPanel { width: parent.width; app: r.app }
            }
        }
    }
    Component {
        id: playbackS
        Column {
            spacing: 24
            Card {
                heading: Tr.t("Sound")
                Row2 {
                    title: Tr.t("Audio quality"); hint: Tr.t("Data saver streams about 70 kbps. Songs already cached keep their quality; clear the cache to re-fetch.")
                    Segmented { options: [{v: "high", t: Tr.t("High")}, {v: "low", t: Tr.t("Data saver")}]; current: r.app.settings.quality; onPicked: v => r.app.setSetting("quality", v) }
                }
                Row2 {
                    title: Tr.t("Normalize volume"); hint: Tr.t("Evens out loud and quiet songs.")
                    Toggle { on: r.app.settings.normalize === true; onFlipped: v => r.app.setSetting("normalize", v) }
                }
                Row2 {
                    title: Tr.t("Output device"); hint: r.app.settings.outputDevice !== "" ? r.app.settings.outputDevice : Tr.t("System default")
                    PillButton { text: Tr.t("Choose"); icon: "speaker"; onClicked: { r.devices = JSON.parse(r.app.api.audioDevices()); devMenu.open() } }
                }
            }
            Card {
                heading: Tr.t("Between songs")
                Row2 {
                    title: Tr.t("Crossfade"); hint: Tr.t("Songs fade into each other. Off still plays them back to back with no gap.")
                    Segmented { options: [{v: 0, t: Tr.t("Off")}, {v: 3, t: "3 s"}, {v: 6, t: "6 s"}, {v: 9, t: "9 s"}, {v: 12, t: "12 s"}]; current: r.app.settings.crossfade; onPicked: v => r.app.setSetting("crossfade", v) }
                }
                Row2 {
                    title: Tr.t("Keep the music going"); hint: Tr.t("When the queue ends, start a radio from the last song.")
                    Toggle { on: r.app.settings.autoRadio; onFlipped: v => r.app.setSetting("autoRadio", v) }
                }
            }
        }
    }
    Component {
        id: libraryS
        Column {
            spacing: 24
            Card {
                heading: Tr.t("Storage")
                Row2 {
                    title: Tr.t("Song cache"); hint: r.size(r.cache.bytes) + " in " + r.cache.files + " files. The oldest songs go first when the limit is reached."
                    PillButton { text: Tr.t("Clear"); onClicked: { var c = JSON.parse(r.app.api.clearCache()); r.cache = c; r.app.note = Tr.t("Freed ") + r.size(c.freed) } }
                }
                Row2 {
                    title: Tr.t("Cache limit")
                    Segmented { options: [{v: 1024, t: Tr.t("1 GB")}, {v: 2048, t: Tr.t("2 GB")}, {v: 5120, t: Tr.t("5 GB")}, {v: 10240, t: Tr.t("10 GB")}]; current: r.app.settings.cacheLimitMB; onPicked: v => r.app.setSetting("cacheLimitMB", v) }
                }
                Row2 {
                    title: Tr.t("Downloads"); hint: "Music\\Cloudify, with title, artist and album tags."
                    PillButton { text: Tr.t("Open folder"); onClicked: Qt.openUrlExternally(StandardPaths.writableLocation(StandardPaths.MusicLocation) + "/Cloudify") }
                }
                Row2 {
                    title: Tr.t("Offline mode"); hint: Tr.t("Plays only songs that are downloaded or on this computer, and turns search off.")
                    Toggle { on: r.app.settings.offline === true; onFlipped: v => { r.app.setSetting("offline", v); if (v) r.app.refreshCached() } }
                }
            }
            Card {
                heading: Tr.t("Your taste")
                Row2 {
                    title: Tr.t("Disliked songs"); hint: (r.app.lib.disliked || []).length + " songs are never recommended or put in your daily mixes."
                    PillButton { text: Tr.t("Clear"); enabled: (r.app.lib.disliked || []).length > 0; onClicked: r.app.clearFlags("disliked") }
                }
                Row2 {
                    title: Tr.t("Excluded from taste"); hint: (r.app.lib.excluded || []).length + " songs do not count when Cloudify works out what you like."
                    PillButton { text: Tr.t("Clear"); enabled: (r.app.lib.excluded || []).length > 0; onClicked: r.app.clearFlags("excluded") }
                }
            }
        }
    }
    Component {
        id: accountsS
        Column {
            spacing: 24
            Card {
                heading: Tr.t("Discord")
                Row2 {
                    title: Tr.t("Show what I'm listening to"); hint: "Rich Presence on your Discord profile. You need your own Discord application (discord.com/developers): paste its Application ID below and upload an image named cloudify."
                    Toggle { on: r.app.settings.discordPresence === true; onFlipped: v => { r.app.setSetting("discordPresence", v); r.app.pushPresence() } }
                }
                TextField {
                    id: discordId
                    width: parent.width; height: 46
                    placeholderText: Tr.t("Application ID (numbers)"); color: Theme.fg; placeholderTextColor: Theme.fgVariant
                    font.family: Theme.bodyFont; font.pixelSize: 14; leftPadding: 18; maximumLength: 24
                    text: r.app.settings.discordAppId
                    inputMethodHints: Qt.ImhDigitsOnly
                    background: Rectangle { radius: 23; color: Theme.container; border.width: discordId.activeFocus ? 2 : 0; border.color: Theme.primary }
                    onEditingFinished: { r.app.setSetting("discordAppId", text.trim()); r.app.pushPresence() }
                }
            }
            Card {
                heading: Tr.t("Spotify search")
                Row2 {
                    title: Tr.t("Developer keys"); hint: "Optional. Create a free app at developer.spotify.com, then paste its Client ID and Secret to show Spotify results in search. Songs still play from YouTube Music."
                    Item { width: 1; height: 1 }
                }
                TextField {
                    id: spId; width: parent.width; height: 44; text: r.app.settings.spotifyId; placeholderText: Tr.t("Client ID"); color: Theme.fg; placeholderTextColor: Theme.fgVariant
                    font.family: Theme.bodyFont; font.pixelSize: 14; leftPadding: 18
                    background: Rectangle { radius: 22; color: Theme.containerHigh; border.width: spId.activeFocus ? 2 : 0; border.color: Theme.primary }
                    onEditingFinished: r.app.setSetting("spotifyId", text.trim())
                }
                TextField {
                    id: spSecret; width: parent.width; height: 44; maximumLength: 200; placeholderText: r.app.settings.spotifySecretSet === true ? Tr.t("Saved and encrypted. Type a new one to replace it") : Tr.t("Client Secret"); echoMode: TextInput.Password; color: Theme.fg; placeholderTextColor: Theme.fgVariant
                    font.family: Theme.bodyFont; font.pixelSize: 14; leftPadding: 18
                    background: Rectangle { radius: 22; color: Theme.containerHigh; border.width: spSecret.activeFocus ? 2 : 0; border.color: Theme.primary }
                    onEditingFinished: { var s = text.trim(); if (s !== "") { r.app.setSetting("spotifySecret", s); clear() } }
                }
                PillButton { visible: r.app.settings.spotifySecretSet === true; text: Tr.t("Forget the secret"); variant: "text"; onClicked: r.app.setSetting("spotifySecret", "") }
            }
        }
    }
    Component {
        id: pluginsS
        Column {
            spacing: 24
            Card {
                heading: ""
                Row2 {
                    title: Tr.t("Allow plugins"); hint: Tr.t("Small scripts that add to Cloudify. They cannot reach your files, the internet, other apps or your settings, and they only get the permissions you approve.")
                    Toggle { on: r.app.settings.plugins === true; onFlipped: v => { r.app.setSetting("plugins", v); r.app.api.pluginsReload(); r.app.refreshPlugins() } }
                }
                PluginsCard { width: parent.width; app: r.app }
            }
        }
    }
    Component {
        id: systemS
        Column {
            spacing: 24
            Card {
                heading: Tr.t("Starting and closing")
                Row2 {
                    title: Tr.t("Open when Windows starts"); hint: Tr.t("Starts Cloudify in the notification area so the music is ready.")
                    Toggle { on: r.app.settings.autostart === true; onFlipped: v => { r.app.setSetting("autostart", v); r.app.api.setAutostart(v) } }
                }
                Row2 {
                    title: Tr.t("Keep playing in the tray"); hint: Tr.t("The close button hides Cloudify to the notification area. Quit is in the tray menu.")
                    Toggle { on: r.app.settings.closeToTray === true; onFlipped: v => r.app.setSetting("closeToTray", v) }
                }
            }
            Card {
                heading: Tr.t("Graphics")
                Row2 {
                    title: Tr.t("Graphics API"); hint: Tr.t("If the mouse pointer stutters over the app, try another one. Restart the app after changing.")
                    Segmented { options: [{v: "auto", t: Tr.t("Auto")}, {v: "d3d12", t: Tr.t("Direct3D 12")}, {v: "opengl", t: Tr.t("OpenGL")}]; current: r.app.settings.graphics; onPicked: v => r.app.setSetting("graphics", v) }
                }
            }
        }
    }
    Component {
        id: keysS
        Column {
            spacing: 24
            Card {
                heading: ""
                KeyList { width: parent.width; rows: r.app.shortcuts }
            }
        }
    }
    Component {
        id: aboutS
        Column {
            spacing: 24
            Card {
                heading: Tr.t("Updates")
                Row2 {
                    title: "Cloudify " + r.app.version
                    hint: r.app.updatePct >= 0 ? Tr.t("Downloading… ") + r.app.updatePct + "%" : (r.app.update.available === true ? Tr.t("Version ") + r.app.update.latest + " is available" : (r.app.updateMsg !== "" ? r.app.updateMsg : Tr.t("Updates come from GitHub releases")))
                    PillButton { visible: r.app.update.available === true && r.app.update.installable === true; enabled: r.app.updatePct < 0; text: Tr.t("Update now"); variant: "filled"; icon: "download"; onClicked: r.app.installUpdate() }
                    PillButton { visible: !(r.app.update.available === true && r.app.update.installable === true); text: Tr.t("Check for updates"); onClicked: r.app.checkUpdate(true) }
                }
                Column {
                    visible: r.app.update.available === true && (r.app.update.notes || "") !== ""
                    width: parent.width; spacing: 6
                    Txt { text: Tr.t("What's new in ") + (r.app.update.latest || ""); color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Txt { width: parent.width; text: r.app.update.notes || ""; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13; wrapMode: Text.Wrap; maximumLineCount: 12; elide: Text.ElideRight }
                }
                Row2 {
                    title: Tr.t("Check automatically"); hint: Tr.t("Looks for a new version when Cloudify starts.")
                    Toggle { on: r.app.settings.autoUpdate === true; onFlipped: v => r.app.setSetting("autoUpdate", v) }
                }
            }
            Card {
                heading: Tr.t("Song downloads")
                Row2 {
                    title: Tr.t("yt-dlp"); hint: (r.app.engine.version ? Tr.t("Version ") + r.app.engine.version + ". " : "") + (r.app.engine.message || Tr.t("Checking…"))
                    PillButton { text: Tr.t("Check for updates"); onClicked: { r.app.engine = {version: r.app.engine.version, message: "Checking…"}; r.app.api.checkEngine(true) } }
                }
            }
            Card {
                heading: Tr.t("About")
                Txt { text: "Cloudify " + r.app.version + ", by weepingcloud"; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.DemiBold }
                Txt {
                    width: parent.width; wrapMode: Text.Wrap; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13
                    text: "Free software under the GPL-3.0. The design and shaders come from Swiftify by shred0s (GPL-3.0). Songs come from YouTube Music through yt-dlp; lyrics from lrclib.net."
                }
            }
        }
    }
}
