import QtQuick
import QtQuick.Controls.Basic

Item {
    id: r
    required property var app
    property bool shown: false
    property alias panelHost: host
    signal close()
    Component.onCompleted: { shown = true; if (app.wantPanel !== "") { swapPanel(app.wantPanel); app.wantPanel = "" } }

    // layout, from Swiftify's ImmersivePlayer.qml
    readonly property real topBarH: 84
    readonly property real bottomPad: 18
    readonly property real contentH: Math.max(0, height - topBarH - bottomPad)
    readonly property bool compact: contentH < 460
    readonly property real contentSpacing: compact ? 12 : 20
    readonly property real grow: Math.max(1, Math.min(1.5, contentH / 1000)) // big screens get a bigger player
    readonly property real titleH: compact ? 64 : Math.round(72 * grow)
    readonly property real titleSize: compact ? 26 : Math.round(30 * grow)
    readonly property real chrome: compact ? 274 : 246 + titleH

    property string panel: "" // "" | lyrics | queue | sleep
    property string shownPanel: "" // also the one sliding away
    property real panelOpacity: 1
    property real panelShift: 0
    property bool layoutMoving: false
    readonly property var panels: ["", "lyrics", "queue", "sleep", "sound", "look"]
    // chosen in the look panel
    readonly property string look: r.app.settings.immTheme || "liquid"
    readonly property string shape: look === "vinyl" ? "record" : (r.app.settings.immShape || "wavy")
    readonly property string bars: r.app.settings.immBars || "bars"
    readonly property string wanted: r.app.settings.immLayout || "center"
    readonly property string mode: panel !== "" || width < 900 || (wanted === "lyrics" && r.app.lyr.state !== "ready") ? "center" : wanted
    readonly property bool paper: look === "paper" && mode !== "poster"
    readonly property color ink: paper ? "#1d1a16" : "#ffffff"
    function w(a) { return Qt.rgba(ink.r, ink.g, ink.b, a) }

    readonly property real metadataWidth: Math.max(300, Math.min(400, width * 0.32))
    readonly property real hPad: Math.max(28, Math.min(64, width * 0.05))
    readonly property real rowSpace: Math.min(1250, width - 2 * hPad)
    readonly property real gap: Math.max(32, Math.min(72, width * 0.055))
    readonly property bool sideBySide: panel !== "" && rowSpace >= 900
    readonly property bool panelOnly: panel !== "" && !sideBySide
    readonly property real panelWidth: sideBySide ? Math.min(540, (rowSpace - gap) / 2) : rowSpace
    readonly property real nowWidth: sideBySide ? Math.min(500 * grow, rowSpace - gap - panelWidth) : Math.min(620 * grow, rowSpace)
    readonly property real rowWidth: sideBySide ? nowWidth + gap + panelWidth : nowWidth
    readonly property real panelHeight: Math.min(520, contentH)
    readonly property real panelX: sideBySide ? (width - rowWidth) / 2 + nowWidth + gap : (width - panelWidth) / 2
    readonly property real panelSlide: Math.min(140, panelWidth * 0.3)
    readonly property real artSize: Math.max(0, Math.min(500 * grow, width * (sideBySide ? 0.34 : 0.48), height * (sideBySide ? 0.42 : 0.5), contentH - chrome))

    readonly property bool grey: Theme.neutralSeed
    readonly property color accent: paper ? Qt.hsla(Theme.hue, grey ? 0 : 0.6, 0.34, 1) : grey ? Qt.rgba(0.92, 0.92, 0.92, 1) : Qt.hsla(Theme.hue, 0.72, 0.82, 1)
    // fullscreen: controls hide after five quiet seconds
    readonly property bool fullscreen: r.app.nativeFull
    property bool chromeHidden: false
    property real chromeA: chromeHidden && fullscreen ? 0 : 1
    Behavior on chromeA { NumberAnimation { duration: chromeHidden ? 400 : 180; easing.type: Easing.OutCubic } }
    Timer { id: idle; interval: 5000; running: r.fullscreen && !r.chromeHidden; onTriggered: r.chromeHidden = true }
    onFullscreenChanged: { chromeHidden = false; idle.restart() }
    property real lastX: -1
    property real lastY: -1
    HoverHandler {
        cursorShape: r.fullscreen && r.chromeHidden ? Qt.BlankCursor : Qt.ArrowCursor
        onPointChanged: {
            var x = point.position.x, y = point.position.y
            if (Math.abs(x - r.lastX) > 2 || Math.abs(y - r.lastY) > 2) { r.lastX = x; r.lastY = y; r.chromeHidden = false; idle.restart() }
        }
    }
    readonly property color faint: w(0.66)

    component Move: NumberAnimation { duration: r.mo(500); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve }
    function mo(ms) { return Theme.motion ? ms : 0 }

    function swapPanel(next) {
        if (next === panel) return
        swap.stop(); enterPanel.stop(); leavePanel.stop()
        pendingPanel = next
        if (next !== "" && panel === "") {
            layoutMoving = true; settle.restart()
            panel = next; shownPanel = next; panelOpacity = 0; panelShift = 1
            enterPanel.start()
        } else if (next === "") {
            layoutMoving = true; settle.restart()
            panel = ""
            leavePanel.start()
        } else swap.start()
    }
    property string pendingPanel: ""
    ParallelAnimation {
        id: enterPanel
        Move { target: r; property: "panelShift"; to: 0 }
        NumberAnimation { target: r; property: "panelOpacity"; to: 1; duration: r.mo(320); easing.type: Easing.OutCubic }
    }
    SequentialAnimation {
        id: leavePanel
        ParallelAnimation {
            Move { target: r; property: "panelShift"; to: 1 }
            NumberAnimation { target: r; property: "panelOpacity"; to: 0; duration: r.mo(260); easing.type: Easing.OutQuad }
        }
        ScriptAction { script: if (r.panel === "") r.shownPanel = "" }
    }
    SequentialAnimation {
        id: swap
        NumberAnimation { target: r; property: "panelOpacity"; to: 0; duration: r.mo(160); easing.type: Easing.OutQuad }
        ScriptAction { script: { r.panel = r.pendingPanel; r.shownPanel = r.pendingPanel; r.panelShift = 0 } }
        NumberAnimation { target: r; property: "panelOpacity"; to: 1; duration: r.mo(380); easing.type: Easing.OutCubic }
    }
    Timer { id: settle; interval: 520; onTriggered: r.layoutMoving = false }

    ImmBackdrop { anchors.fill: parent; kind: r.mode === "poster" ? "" : r.look; cover: r.app.cur ? r.app.cur.thumb : ""; energy: r.app.energy }
    Loader {
        anchors.fill: parent
        active: r.mode === "poster"
        sourceComponent: Component {
            Item {
                clip: true
                Cover { anchors.centerIn: parent; width: Math.max(parent.width, parent.height); height: width; radius: 0; source: r.app.cur ? r.app.cur.thumb : "" }
                Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "#80000000" } GradientStop { position: 0.3; color: "#1a000000" } GradientStop { position: 1; color: "#eb000000" } } }
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.RightButton; onClicked: m => { if (r.app.cur) r.app.songMenuFor(r.app.cur, mapToItem(null, m.x, m.y)) } }
            }
        }
    }

    // top bar
    component Glass: Item {
        id: g
        property string icon
        property bool on: false
        property int size: 34
        signal clicked()
        width: size; height: size
        scale: gma.pressed ? 0.92 : 1
        Behavior on scale { NumberAnimation { duration: Theme.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
        Rectangle {
            anchors.fill: parent; radius: width / 2
            color: r.w(g.on ? 0.24 : (gma.containsMouse ? 0.2 : 0.12))
            border.width: 1; border.color: r.w(0.14)
            Behavior on color { ColorAnimation { duration: Theme.quick } }
        }
        Txt { anchors.centerIn: parent; text: g.icon; color: r.ink; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 18 }
        MouseArea { id: gma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: g.clicked() }
    }
    Glass { x: 24; y: 44; icon: "close"; opacity: r.chromeA; enabled: r.chromeA > 0.5; onClicked: r.close() }
    Glass {
        x: 66; y: 44; opacity: r.chromeA; enabled: r.chromeA > 0.5
        icon: r.app.nativeFull ? "fullscreen_exit" : "fullscreen"
        on: r.app.nativeFull
        onClicked: r.app.toggleFull()
    }

    Item {
        id: sw
        readonly property var icons: ["image", "lyrics", "queue_music", "bedtime", "tune", "palette"]
        readonly property real segW: 19 + 24
        anchors.right: parent.right; anchors.rightMargin: 24; y: 44; opacity: r.chromeA; enabled: r.chromeA > 0.5
        width: segW * icons.length + 8; height: 34
        Rectangle { anchors.fill: parent; radius: height / 2; color: r.w(0.12); border.width: 1; border.color: r.w(0.1) }
        Rectangle {
            id: ind
            y: 2; height: parent.height - 4; width: sw.segW; radius: height / 2
            color: r.w(0.92)
            x: 4 + Math.max(0, r.panels.indexOf(r.panel)) * sw.segW
            Behavior on x { NumberAnimation { duration: r.mo(220); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
        }
        Repeater {
            model: sw.icons
            delegate: Item {
                required property string modelData
                required property int index
                x: 4 + index * sw.segW; width: sw.segW; height: sw.height
                enabled: index !== 1 || r.app.lyr.state !== "none"
                opacity: enabled ? 1 : 0.35
                Txt {
                    anchors.centerIn: parent; text: modelData; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 19
                    color: r.panels.indexOf(r.panel) === index ? (r.paper ? "#f4f0e7" : "#141414") : r.w(0.86)
                    Behavior on color { ColorAnimation { duration: Theme.quick } }
                }
                MouseArea { id: segMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.swapPanel(r.panels[index]) }
                Accessible.role: Accessible.Button
                Accessible.name: [Tr.t("Album art"), Tr.t("Lyrics"), Tr.t("Queue"), Tr.t("Sleep timer"), Tr.t("Sound"), Tr.t("Look")][index]
                Loader { active: segMa.containsMouse; sourceComponent: Component { ToolTip { parent: segMa; visible: true; delay: 500; text: segMa.parent.Accessible.name; contentItem: Txt { text: segMa.parent.Accessible.name; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 13 } background: Rectangle { radius: 6; color: Theme.containerHighest } } } }
            }
        }
    }

    // the pieces every layout is made of
    component Titles: Column {
        id: ti
        property int align: Text.AlignLeft
        property int size: 30
        property int lines: 2
        spacing: 4
        Txt {
            width: parent.width; text: r.app.cur ? r.app.cur.title : Tr.t("Nothing playing")
            horizontalAlignment: ti.align; wrapMode: Text.WordWrap; maximumLineCount: ti.lines; elide: Text.ElideRight
            color: r.ink; font.family: Theme.headFont; font.pixelSize: ti.size; font.weight: Font.Bold; font.letterSpacing: ti.size > 28 ? -0.4 : 0
        }
        Artists { width: parent.width; app: r.app; song: r.app.cur; horizontalAlignment: ti.align; ink: r.faint; hotInk: r.ink; font.pixelSize: Math.max(15, Math.min(22, ti.size * 0.55)); font.weight: Font.Medium }
        Txt {
            id: al
            readonly property bool goes: r.app.cur !== null && (r.app.cur.albumId || "") !== ""
            width: parent.width; visible: text !== ""; text: r.app.cur ? (r.app.cur.album || "") : ""
            horizontalAlignment: ti.align; elide: Text.ElideRight
            color: alm.containsMouse ? r.ink : r.w(0.5); font.underline: alm.containsMouse; font.family: Theme.bodyFont; font.pixelSize: 14
            MouseArea {
                id: alm
                enabled: al.goes; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                width: Math.min(al.implicitWidth, al.width); height: parent.height
                x: ti.align === Text.AlignHCenter ? (al.width - width) / 2 : 0
                onClicked: r.app.goToAlbum(r.app.cur)
            }
        }
    }
    component Seek: Item {
        height: 20; opacity: r.chromeA
        Txt { id: el; width: 40; anchors.verticalCenter: parent.verticalCenter; text: r.app.fmt(r.app.position / 1000); color: r.w(0.78); font.family: Theme.bodyFont; font.pixelSize: 12; font.weight: Font.Medium }
        WaveSeek {
            anchors.left: el.right; anchors.right: rem.left; anchors.verticalCenter: parent.verticalCenter
            height: 20; activeColor: r.accent; trackColor: r.w(0.2)
            position: r.app.position; duration: r.app.duration; playing: r.app.playing
            onSeeked: ms => r.app.seek(ms)
        }
        Txt { id: rem; width: 48; horizontalAlignment: Text.AlignRight; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: "−" + r.app.fmt(Math.max(r.app.duration - r.app.position, 0) / 1000); color: r.w(0.78); font.family: Theme.bodyFont; font.pixelSize: 12; font.weight: Font.Medium }
    }
    component Buttons: Row {
        id: bs
        property int big: 60
        spacing: r.compact ? 12 : 20
        opacity: r.chromeA
        IconButton { anchors.verticalCenter: parent.verticalCenter; icon: r.app.shuffleIcon; tip: r.app.shuffleTip; ink: r.app.shuffle ? r.accent : r.ink; size: 40; iconSize: 24; onClicked: r.app.cycleShuffle() }
        IconButton { anchors.verticalCenter: parent.verticalCenter; icon: "skip_previous"; tip: Tr.t("Previous"); ink: r.ink; size: 40; iconSize: 30; onClicked: r.app.prev() }
        WavyButton { anchors.verticalCenter: parent.verticalCenter; width: bs.big; height: bs.big; fill: r.ink; ink: r.paper ? "#f4f0e7" : "black"; iconSize: bs.big * 0.54; icon: r.app.playing ? "pause" : "play_arrow"; onClicked: r.app.toggle() }
        IconButton { anchors.verticalCenter: parent.verticalCenter; icon: "skip_next"; tip: Tr.t("Next"); ink: r.ink; size: 40; iconSize: 30; onClicked: r.app.next() }
        IconButton { anchors.verticalCenter: parent.verticalCenter; icon: r.app.repeat === 2 ? "repeat_one" : "repeat"; tip: Tr.t("Repeat"); ink: r.app.repeat > 0 ? r.accent : r.ink; size: 40; iconSize: 24; onClicked: r.app.repeat = (r.app.repeat + 1) % 3 }
    }
    component Heart: IconButton {
        readonly property bool liked: r.app.cur !== null && r.app.isLiked(r.app.cur.id)
        visible: r.app.cur !== null; opacity: r.chromeA; size: 40; iconSize: 24; pop: true
        icon: liked ? Theme.heartFill : Theme.heart; ink: liked ? r.accent : r.ink
        tip: liked ? Tr.t("Remove from Liked songs") : Tr.t("Save to Liked songs"); onClicked: r.app.toggleLike(r.app.cur)
    }
    component Volume: Row {
        property real wide: 200
        spacing: 8; opacity: r.chromeA
        IconButton { anchors.verticalCenter: parent.verticalCenter; icon: r.app.volume <= 0.01 ? "volume_off" : (r.app.volume <= 0.5 ? "volume_down" : "volume_up"); tip: r.app.volume <= 0.01 ? Tr.t("Unmute") : Tr.t("Mute"); ink: r.w(0.78); size: 32; iconSize: 20; onClicked: r.app.toggleMute() }
        HSlider { anchors.verticalCenter: parent.verticalCenter; width: parent.wide; step: 0.01; value: r.app.volume; onMoved: v => r.app.volume = v }
    }

    // content
    Item {
        id: content
        y: r.topBarH; width: parent.width; height: r.contentH

        // centered, and beside a panel
        Item {
            id: now
            width: r.nowWidth
            x: (content.width - r.rowWidth) / 2
            height: art.height + r.contentSpacing + details.height
            anchors.verticalCenter: parent.verticalCenter
            opacity: r.panelOnly || r.mode !== "center" ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { enabled: r.panelOnly || r.sideBySide; NumberAnimation { duration: r.mo(220); easing.type: Easing.OutCubic } }
            Behavior on x { enabled: r.layoutMoving; Move {} }
            Behavior on width { enabled: r.layoutMoving; Move {} }

            Item {
                id: art
                width: now.width; height: r.artSize
                Behavior on height { enabled: r.layoutMoving; Move {} }
                Loader { active: now.visible; anchors.centerIn: parent; width: art.height; height: art.height; sourceComponent: artPiece }
            }
            Column {
                id: details
                y: art.height + r.contentSpacing
                width: now.width; spacing: r.contentSpacing
                Titles { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min((r.metadataWidth + 80) * r.grow, parent.width); align: Text.AlignHCenter; size: r.titleSize; lines: r.compact ? 1 : 2 }
                Seek { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(details.width, Math.max(320, r.artSize + 80)) }
                Buttons { anchors.horizontalCenter: parent.horizontalCenter; big: r.compact ? 52 : 60 }
                Volume { visible: !r.compact; anchors.horizontalCenter: parent.horizontalCenter; wide: 200 }
            }
        }
        Loader {
            anchors.fill: parent
            active: r.mode !== "center"
            sourceComponent: r.mode === "split" ? splitPage : r.mode === "poster" ? posterPage : r.mode === "lyrics" ? lyricsPage : null
        }

        // panel
        Loader {
            id: host
            x: r.panelX + r.panelShift * r.panelSlide
            width: r.panelWidth; height: r.panelHeight
            anchors.verticalCenter: parent.verticalCenter
            opacity: r.panelOpacity
            visible: r.shownPanel !== "" && opacity > 0
            active: r.shownPanel !== ""
            sourceComponent: r.shownPanel === "look" ? lookPanel : r.shownPanel === "lyrics" ? lyricsPanel : (r.shownPanel === "queue" ? queuePanel : (r.shownPanel === "sound" ? soundPanel : sleepPanel))
        }
    }

    Component {
        id: artPiece
        Item {
            id: ap
            property real pop: 1
            property string shownId: ""
            scale: pop
            NumberAnimation { id: popIn; target: ap; property: "pop"; from: 0.94; to: 1; duration: r.mo(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve }
            Connections { target: r.app; function onCurChanged() { var id = r.app.cur ? r.app.cur.id : ""; if (id !== ap.shownId) popIn.restart(); ap.shownId = id } }
            ShaderEffect {
                visible: !r.paper && r.look !== "ink"
                anchors.centerIn: parent; width: parent.width * 1.28; height: width
                property color color: r.accent
                property real intensity: 0.3 + r.app.energy.y * 0.25
                fragmentShader: "qrc:/shaders/glow.frag.qsb"
            }
            CoverRing { anchors.fill: parent; app: r.app; shape: r.shape; bars: r.bars; light: r.paper }
        }
    }

    Component {
        id: splitPage
        Item {
            id: sp
            readonly property real side: Math.min(height - 24, width * 0.42, 620)
            readonly property real textW: Math.min(480, width - side - 72 - 2 * r.hPad)
            Loader { id: big; x: (parent.width - sp.side - 72 - sp.textW) / 2; anchors.verticalCenter: parent.verticalCenter; width: sp.side; height: sp.side; sourceComponent: artPiece }
            Column {
                x: big.x + sp.side + 72; width: sp.textW; anchors.verticalCenter: parent.verticalCenter; spacing: 28
                Titles { width: parent.width; size: 44; lines: 3 }
                Seek { width: parent.width }
                Row { spacing: 20; Buttons { x: 0 } Heart { anchors.verticalCenter: parent.verticalCenter } }
                Volume { wide: 180 }
            }
        }
    }
    Component {
        id: posterPage
        Item {
            Column {
                x: r.hPad; width: parent.width - 2 * r.hPad; anchors.bottom: parent.bottom; anchors.bottomMargin: 16; spacing: 20
                Titles { width: Math.min(parent.width, 900); size: 64 }
                Row {
                    id: sky
                    visible: r.bars !== "off"
                    width: parent.width; height: 72; spacing: 4
                    readonly property int n: Math.max(24, Math.floor(width / 14))
                    Repeater {
                        model: sky.visible ? sky.n : 0
                        delegate: Rectangle {
                            required property int index
                            readonly property real v: r.app.bands.length === 48 ? r.app.bands[Math.min(47, Math.floor(index / sky.n * 48))] : 0
                            width: sky.width / sky.n - 4; radius: 2; height: 3 + v * 68; y: sky.height - height
                            color: Theme.around(index / sky.n, false); opacity: 0.6 + v * 0.4
                        }
                    }
                }
                Seek { width: parent.width }
                Item { width: parent.width; height: 60; Row { spacing: 20; Buttons { x: 0 } Heart { anchors.verticalCenter: parent.verticalCenter } } Volume { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; wide: 160 } }
            }
        }
    }
    Component {
        id: lyricsPage
        Item {
            id: ly
            Loader { x: (parent.width - width) / 2; width: Math.min(1040, parent.width - 2 * r.hPad); height: parent.height - 104; sourceComponent: lyricsPanel }
            Item {
                x: r.hPad; width: parent.width - 2 * r.hPad; height: 80; anchors.bottom: parent.bottom
                Cover {
                    id: small
                    anchors.verticalCenter: parent.verticalCenter; width: 72; height: 72; radius: r.shape === "rounded" ? 8 : 36
                    ringWaves: r.shape === "wavy" ? 12 : 0; ringAmplitude: ringWaves > 0 ? 1.6 : 0; source: r.app.cur ? r.app.cur.thumb : ""
                    MouseArea { anchors.fill: parent; acceptedButtons: Qt.RightButton; onClicked: m => { if (r.app.cur) r.app.songMenuFor(r.app.cur, mapToItem(null, m.x, m.y)) } }
                }
                Titles { x: 88; width: parent.width * 0.26 - 88; anchors.verticalCenter: parent.verticalCenter; size: 18; lines: 1 }
                Seek { x: parent.width * 0.28; width: parent.width - x - lyB.width - 24; anchors.verticalCenter: parent.verticalCenter }
                Buttons { id: lyB; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; big: 52; spacing: 8 }
            }
        }
    }
    Component {
        id: lookPanel
        Flickable { contentHeight: lkp.height + 48; clip: true; boundsBehavior: Flickable.StopAtBounds; LookPanel { id: lkp; y: 24; width: Math.min(parent.width, 480); app: r.app; ink: r.ink; mark: r.accent } }
    }

    // lyrics
    Component {
        id: lyricsPanel
        Item {
            id: lp
            readonly property int size: Math.round((r.mode === "lyrics" ? 40 : 30) * (r.app.settings.lyricsSize || 1))
            // early or late lyrics can be moved; it is remembered for the song
            Row {
                visible: r.app.lyr.state === "ready" && r.app.lyr.synced
                anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; height: 32; spacing: 4
                opacity: shiftH.hovered || r.app.lyr.offset ? 1 : 0.55
                Behavior on opacity { NumberAnimation { duration: Theme.quick } }
                HoverHandler { id: shiftH }
                IconButton { size: 32; iconSize: 20; icon: "remove"; ink: r.ink; tip: Tr.t("Lyrics are early: show them later"); onClicked: r.app.shiftLyrics(-250) }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: 128; horizontalAlignment: Text.AlignHCenter; readonly property real o: (r.app.lyr.offset || 0) / 1000; text: o === 0 ? Tr.t("Lyrics timing") : (o > 0 ? "+" : "−") + Math.abs(o).toFixed(2) + " s"; color: r.w(0.8); font.family: Theme.bodyFont; font.pixelSize: 13 }
                IconButton { size: 32; iconSize: 20; icon: "add"; ink: r.ink; tip: Tr.t("Lyrics are late: show them sooner"); onClicked: r.app.shiftLyrics(250) }
            }
            Txt {
                visible: r.app.lyr.state !== "ready"
                anchors.centerIn: parent
                text: !r.app.cur ? Tr.t("Play a song to see its lyrics") : r.app.lyr.state === "loading" ? Tr.t("Loading lyrics…") : Tr.t("Lyrics unavailable")
                color: r.w(0.7); font.family: Theme.bodyFont; font.pixelSize: 16
            }
            ListView {
                id: list
                visible: r.app.lyr.state === "ready"
                width: parent.width; height: parent.height - 40
                model: r.app.lyr.lines
                spacing: Math.round(lp.size * 0.3); topMargin: 30; bottomMargin: 30; leftMargin: 8; rightMargin: 8
                clip: true; cacheBuffer: 1200
                boundsBehavior: Flickable.DragAndOvershootBounds
                layer.enabled: visible
                layer.effect: ShaderEffect { property variant source; property real edge: 0.08; fragmentShader: "qrc:/shaders/edge_fade.frag.qsb" }
                signal stepped(real delta)
                function follow(animated) {
                    var index = r.app.lyrIdx
                    if (index < 0) return
                    var item = list.itemAtIndex(index)
                    if (!item) { list.positionViewAtIndex(index, ListView.Center); return }
                    var target = Math.max(list.originY - list.topMargin, Math.min(item.y + item.height / 2 - list.height / 2, list.contentHeight + list.originY - list.height + list.bottomMargin))
                    var delta = target - list.contentY
                    list.contentY = target
                    if (animated && Theme.motion) list.stepped(delta)
                }
                Connections { target: r.app; function onLyrIdxChanged() { list.follow(true) } }
                Component.onCompleted: Qt.callLater(list.follow, false)
                delegate: Item {
                    id: ln
                    required property var modelData
                    required property int index
                    readonly property bool active: !r.app.lyr.synced || r.app.lyrIdx === index
                    property bool flashed: false
                    width: list.width - list.leftMargin - list.rightMargin
                    height: lt.implicitHeight + 16
                    property real lag: 0
                    transform: Translate { y: ln.lag }
                    Connections { target: list; function onStepped(delta) { ln.lag += delta; rip.restart() } }
                    SequentialAnimation {
                        id: rip
                        PauseAnimation { duration: Math.min(Math.abs(ln.index - r.app.lyrIdx), 8) * 16 }
                        NumberAnimation { target: ln; property: "lag"; to: 0; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve }
                    }
                    property real springing: active ? 1 : 0.96
                    scale: springing
                    transformOrigin: Item.Left
                    Behavior on springing { NumberAnimation { duration: r.mo(220); easing.type: Easing.OutCubic } }
                    ShaderEffect {
                        anchors.fill: parent
                        property size itemSize: Qt.size(width, height)
                        property color color: r.w(ln.active && r.app.lyr.synced ? 0.07 : 0)
                        property real amplitude: 3
                        property real wavelength: 40
                        property real phase: 0
                        property real cornerRadius: 32
                        Behavior on color { ColorAnimation { duration: r.mo(320); easing.type: Easing.InOutQuad } }
                        fragmentShader: "qrc:/shaders/wavy_pill.frag.qsb"
                    }
                    Rectangle { anchors.fill: parent; radius: 20; color: r.w(ln.flashed ? 0.13 : 0); Behavior on color { ColorAnimation { duration: 180 } } }
                    Txt {
                        id: lt
                        y: 8; width: parent.width
                        leftPadding: 24; rightPadding: 24; topPadding: 6; bottomPadding: 6
                        text: ln.modelData.text === "" ? "♪" : ln.modelData.text
                        wrapMode: Text.Wrap; color: r.ink
                        font.family: Theme.headFont; font.pixelSize: lp.size; font.weight: Font.Bold
                        opacity: ln.active ? 1 : 0.28
                        Behavior on opacity { NumberAnimation { duration: r.mo(320); easing.type: Easing.InOutQuad } }
                    }
                    Timer { id: fl; interval: 80; onTriggered: ln.flashed = false }
                    MouseArea { anchors.fill: parent; enabled: r.app.lyr.synced; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: { ln.flashed = true; fl.restart(); r.app.seek(ln.modelData.t) } }
                }
                footer: Txt { leftPadding: 18; topPadding: 46; text: r.app.lyr.source ? Tr.t("Lyrics from ") + r.app.lyr.source : ""; color: r.w(0.4); font.family: Theme.bodyFont; font.pixelSize: 12 }
            }
        }
    }

    // up next
    Component {
        id: queuePanel
        Item {
            Txt { visible: !r.app.cur; anchors.horizontalCenter: parent.horizontalCenter; y: 80; text: Tr.t("Queue empty"); color: r.w(0.7); font.family: Theme.bodyFont; font.pixelSize: 16 }
            ListView {
                id: ql
                anchors.fill: parent
                visible: r.app.cur !== null
                model: r.app.queue.slice(r.app.qi + 1, r.app.qi + 101)
                spacing: 10; topMargin: 30; bottomMargin: 30; leftMargin: 8; rightMargin: 8
                clip: true; boundsBehavior: Flickable.StopAtBounds
                layer.enabled: visible
                layer.effect: ShaderEffect { property variant source; property real edge: 0.08; fragmentShader: "qrc:/shaders/edge_fade.frag.qsb" }
                header: Item {
                    width: ql.width - ql.leftMargin - ql.rightMargin
                    height: 70 + ql.spacing
                    QueueRow { width: parent.width; song: r.app.cur; current: true }
                }
                delegate: QueueRow {
                    required property var modelData
                    required property int index
                    width: ql.width - ql.leftMargin - ql.rightMargin
                    song: modelData
                    onClicked: r.app.jumpTo(r.app.qi + 1 + index)
                    onRemoved: r.app.removeFromQueue(r.app.qi + 1 + index)
                }
                displaced: Transition {
                    SequentialAnimation {
                        PauseAnimation { duration: Math.min(Math.max(ViewTransition.index, 0), 12) * 30 }
                        NumberAnimation { property: "y"; duration: r.mo(420); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve }
                    }
                }
                add: Transition {
                    SequentialAnimation {
                        PauseAnimation { duration: Math.min(Math.max(ViewTransition.index, 0), 12) * 30 }
                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: r.mo(420); easing.type: Easing.OutCubic }
                    }
                }
                remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 180; easing.type: Easing.OutCubic } }
            }
        }
    }
    component QueueRow: Item {
        id: qr
        property var song
        property bool current: false
        signal clicked()
        signal removed()
        height: 70
        Rectangle { anchors.fill: parent; radius: 14; color: r.w(qr.current ? 0.07 : (qma.pressed ? 0.08 : (qma.containsMouse ? 0.04 : 0))); Behavior on color { ColorAnimation { duration: Theme.quick } } }
        MouseArea { id: qma; anchors.fill: parent; hoverEnabled: true; enabled: !qr.current; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: qr.clicked() }
        Cover { id: qa; x: 12; anchors.verticalCenter: parent.verticalCenter; width: 54; height: 54; radius: 8; source: qr.song ? (qr.song.thumb || "") : "" }
        Column {
            anchors.left: qa.right; anchors.leftMargin: 13; anchors.right: parent.right; anchors.rightMargin: 44; anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            Txt { width: parent.width; text: qr.song ? qr.song.title : ""; elide: Text.ElideRight; color: qr.current ? r.ink : r.w(0.84); font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: qr.current ? Font.Bold : Font.DemiBold }
            Txt { width: parent.width; text: qr.song ? (qr.song.rec ? Tr.t("Recommended") + " • " : "") + qr.song.artist : ""; elide: Text.ElideRight; color: r.w(0.6); font.family: Theme.bodyFont; font.pixelSize: 13 }
        }
        Txt { visible: qr.current; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: "volume_up"; color: r.accent; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 20 }
        Txt {
            visible: !qr.current; opacity: qma.containsMouse ? 0.9 : 0
            anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
            text: "close"; color: r.ink; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 20
            Behavior on opacity { NumberAnimation { duration: Theme.quick } }
            MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: qr.removed() }
        }
    }

    component HSlider: Item {
        id: hs
        property real from: 0
        property real to: 1
        property real step: 0.1
        property real value: 0
        signal moved(real v)
        height: 30
        readonly property real frac: Math.max(0, Math.min(1, (value - from) / (to - from)))
        readonly property bool big: hma.pressed || hma.containsMouse
        Rectangle { y: parent.height / 2 - height / 2; width: parent.width; height: hs.big ? 10 : 8; radius: height / 2; color: r.w(0.16); Behavior on height { NumberAnimation { duration: Theme.quick } } }
        Rectangle { y: parent.height / 2 - height / 2; width: Math.max(height, parent.width * hs.frac); height: hs.big ? 10 : 8; radius: height / 2; color: r.accent; Behavior on height { NumberAnimation { duration: Theme.quick } } }
        Rectangle { x: Math.min(parent.width - 3, Math.max(0, parent.width * hs.frac - 1.5)); y: parent.height / 2 - 10; width: 4; height: 20; radius: 2; color: r.ink }
        MouseArea {
            id: hma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            function setFrom(mx) {
                var f = Math.max(0, Math.min(1, mx / width))
                var v = Math.round((hs.from + f * (hs.to - hs.from)) / hs.step) * hs.step
                hs.moved(Math.max(hs.from, Math.min(hs.to, v)))
            }
            onPressed: m => setFrom(m.x)
            onPositionChanged: m => { if (pressed) setFrom(m.x) }
        }
    }

    // equalizer
    Component {
        id: soundPanel
        Flickable {
            id: sf
            contentHeight: col.implicitHeight + 24
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            Column {
                id: col
                y: 12
                width: Math.min(sf.width, 460)
                spacing: 14

                Rectangle {
                    width: parent.width; radius: 20; color: r.w(0.07)
                    implicitHeight: card.implicitHeight + 30
                    height: implicitHeight
                    Column {
                        id: card
                        x: 16; y: 15; width: parent.width - 32; spacing: 14
                        Item {
                            width: parent.width; height: 40
                            Txt { anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Equalizer"); color: r.ink; font.family: Theme.headFont; font.pixelSize: 20; font.weight: Font.Bold }
                            Row {
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                                Item {
                                    id: presetBtn
                                    width: pl.implicitWidth + 52; height: 36
                                    scale: pma.pressed ? 0.97 : 1
                                    Behavior on scale { NumberAnimation { duration: Theme.quick } }
                                    Rectangle { anchors.fill: parent; radius: 18; color: r.w(pma.containsMouse ? 0.16 : 0.1); Behavior on color { ColorAnimation { duration: Theme.quick } } }
                                    Txt { id: pl; x: 16; anchors.verticalCenter: parent.verticalCenter; text: r.app.eqName; color: r.ink; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold }
                                    Txt { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: "expand_more"; color: r.ink; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 20 }
                                    MouseArea { id: pma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: presetMenu.open() }
                                }
                                Item {
                                    width: 36; height: 36
                                    opacity: r.app.eqName === "Custom" ? 1 : 0.4
                                    Rectangle { anchors.fill: parent; radius: 18; color: r.w(sma2.containsMouse ? 0.16 : 0.1) }
                                    Txt { anchors.centerIn: parent; text: "bookmark_add"; color: r.ink; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 20 }
                                    MouseArea { id: sma2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: r.app.eqName === "Custom"; onClicked: { presetName.text = ""; savePopup.open(); presetName.forceActiveFocus() } }
                                }
                                Item {
                                    width: 36; height: 36
                                    opacity: r.app.eqName === "Flat" ? 0.4 : 1
                                    Rectangle { anchors.fill: parent; radius: 18; color: r.w(rma.containsMouse ? 0.16 : 0.1) }
                                    Txt { anchors.centerIn: parent; text: "restart_alt"; color: r.ink; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 20 }
                                    MouseArea { id: rma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.app.setEq([0, 0, 0, 0, 0, 0]) }
                                }
                            }
                        }

                        // each band a gaussian bump, summed
                        Canvas {
                            id: curve
                            width: parent.width; height: 110
                            property var g: r.app.eqGains
                            onGChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            function level(p) {
                                var t = 0, sp = 1 / 5, w = sp * 0.85
                                for (var b = 0; b < 6; b++) { var d = (p - b * sp) / w; t += g[b] * Math.exp(-d * d) }
                                return t
                            }
                            onPaint: {
                                var c = getContext("2d"); c.reset()
                                var mid = height / 2, reach = height / 2 - 8
                                c.strokeStyle = "rgba(255,255,255,0.16)"; c.lineWidth = 1
                                c.beginPath(); c.moveTo(0, mid); c.lineTo(width, mid); c.stroke()
                                var pts = []
                                for (var p = 0; p <= 1.0001; p += 0.02) pts.push([p * width, mid - Math.max(-1, Math.min(1, level(p) / 16)) * reach])
                                c.beginPath(); c.moveTo(pts[0][0], mid)
                                for (var i = 0; i < pts.length; i++) c.lineTo(pts[i][0], pts[i][1])
                                c.lineTo(width, mid); c.closePath()
                                c.fillStyle = Qt.rgba(r.accent.r, r.accent.g, r.accent.b, 0.16); c.fill()
                                c.beginPath(); c.moveTo(pts[0][0], pts[0][1])
                                for (var j = 1; j < pts.length; j++) c.lineTo(pts[j][0], pts[j][1])
                                c.strokeStyle = Qt.rgba(r.accent.r, r.accent.g, r.accent.b, 1); c.lineWidth = 3; c.lineJoin = "round"; c.stroke()
                            }
                        }

                        Row {
                            width: parent.width
                            Repeater {
                                model: [{f: "60", i: 0}, {f: "150", i: 1}, {f: "400", i: 2}, {f: "1k", i: 3}, {f: "2.4k", i: 4}, {f: "15k", i: 5}]
                                delegate: Item {
                                    id: band
                                    required property var modelData
                                    width: card.width / 6; height: 190
                                    readonly property real gv: r.app.eqGains[modelData.i]
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter; y: 0; height: 34; radius: 17
                                        width: Math.max(42, pt.implicitWidth + 16)
                                        color: r.w(Math.abs(band.gv) > 0.05 ? 0.16 : 0.08)
                                        Txt { id: pt; anchors.centerIn: parent; text: (band.gv > 0 ? "+" : "") + band.gv.toFixed(1); color: r.ink; font.family: Theme.bodyFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                                    }
                                    Item {
                                        id: trackBox
                                        anchors.horizontalCenter: parent.horizontalCenter; y: 44; width: 30; height: 112
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 10; height: parent.height; radius: 5; color: r.w(0.16) }
                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter; width: 10; radius: 5; color: r.accent
                                            y: band.gv >= 0 ? handle.y + 4 : parent.height / 2
                                            height: Math.abs(handle.y + 4 - parent.height / 2)
                                        }
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height / 2 - 1; width: 18; height: 2; radius: 1; color: r.w(0.35) }
                                        Rectangle {
                                            id: handle
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: 28; height: 8; radius: 4; color: r.ink
                                            y: (1 - (band.gv + 12) / 24) * (parent.height - 8)
                                            scale: bma.pressed ? 1.12 : 1
                                            Behavior on scale { NumberAnimation { duration: Theme.quick } }
                                        }
                                        MouseArea {
                                            id: bma; anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor
                                            function setFrom(my) {
                                                var f = Math.max(0, Math.min(1, (my - 6 - 4) / (trackBox.height - 8)))
                                                var v = Math.round((12 - f * 24) * 2) / 2
                                                var g = r.app.eqGains.slice(); g[band.modelData.i] = v; r.app.setEq(g)
                                            }
                                            onPressed: m => setFrom(m.y)
                                            onPositionChanged: m => { if (pressed) setFrom(m.y) }
                                            onDoubleClicked: { var g = r.app.eqGains.slice(); g[band.modelData.i] = 0; r.app.setEq(g) }
                                        }
                                    }
                                    Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 166; text: modelData.f + (modelData.i < 5 ? " Hz" : " Hz"); color: r.w(0.6); font.family: Theme.bodyFont; font.pixelSize: 12 }
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    width: parent.width; radius: 20; color: r.w(0.07)
                    height: pbCol.implicitHeight + 30
                    Column {
                        id: pbCol
                        x: 16; y: 15; width: parent.width - 32; spacing: 12
                        Txt { text: Tr.t("Playback"); color: r.ink; font.family: Theme.headFont; font.pixelSize: 20; font.weight: Font.Bold }
                        Repeater {
                            model: [
                                {k: "preamp", t: Tr.t("Preamp"), from: -12, to: 12, step: 0.5, unit: " dB", def: 0},
                                {k: "speed", t: Tr.t("Speed"), from: 0.5, to: 2, step: 0.05, unit: "×", def: 1},
                                {k: "pitch", t: Tr.t("Pitch"), from: -12, to: 12, step: 1, unit: " st", def: 0}
                            ]
                            delegate: Item {
                                id: prow
                                required property var modelData
                                width: parent.width; height: 34
                                readonly property real val: r.app.settings[modelData.k]
                                Txt { id: pl2; width: 64; anchors.verticalCenter: parent.verticalCenter; text: modelData.t; color: r.w(0.75); font.family: Theme.bodyFont; font.pixelSize: 13 }
                                HSlider {
                                    anchors.left: pl2.right; anchors.right: pv.left; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                    from: modelData.from; to: modelData.to; step: modelData.step; value: prow.val
                                    onMoved: v => r.app.setSetting(modelData.k, v)
                                }
                                Rectangle {
                                    id: pv
                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    width: 64; height: 26; radius: 13; color: r.w(Math.abs(prow.val - modelData.def) > 0.001 ? 0.18 : 0.08)
                                    Txt { anchors.centerIn: parent; text: (prow.val > 0 && modelData.def === 0 ? "+" : "") + (modelData.k === "speed" ? prow.val.toFixed(2) : (modelData.k === "pitch" ? prow.val.toFixed(0) : prow.val.toFixed(1))) + modelData.unit; color: r.ink; font.family: Theme.bodyFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onDoubleClicked: r.app.setSetting(modelData.k, modelData.def) }
                                }
                            }
                        }
                        Item {
                            width: parent.width; height: 34
                            Txt { anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Normalize volume"); color: r.w(0.75); font.family: Theme.bodyFont; font.pixelSize: 13 }
                            Rectangle {
                                id: nt
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                width: 52; height: 30; radius: 15; color: r.app.settings.normalize === true ? r.accent : r.w(0.18)
                                Behavior on color { ColorAnimation { duration: Theme.quick } }
                                Rectangle { y: 3; x: r.app.settings.normalize === true ? parent.width - width - 3 : 3; width: 24; height: 24; radius: 12; color: r.app.settings.normalize === true ? "#141414" : r.ink; Behavior on x { NumberAnimation { duration: Theme.quick; easing.type: Easing.OutCubic } } }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: r.app.setSetting("normalize", !(r.app.settings.normalize === true)) }
                            }
                        }
                        Item {
                            width: parent.width; height: 34
                            Txt { id: cl; width: 64; anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Crossfade"); color: r.w(0.75); font.family: Theme.bodyFont; font.pixelSize: 13 }
                            HSlider {
                                anchors.left: cl.right; anchors.right: cv.left; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                from: 0; to: 12; step: 1; value: r.app.settings.crossfade
                                onMoved: v => r.app.setSetting("crossfade", v)
                            }
                            Rectangle { id: cv; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 64; height: 26; radius: 13; color: r.w(r.app.settings.crossfade > 0 ? 0.18 : 0.08)
                                Txt { anchors.centerIn: parent; text: r.app.settings.crossfade > 0 ? r.app.settings.crossfade + " s" : Tr.t("Off"); color: r.ink; font.family: Theme.bodyFont; font.pixelSize: 12; font.weight: Font.DemiBold } }
                        }
                    }
                }
                Txt { width: parent.width; wrapMode: Text.Wrap; text: Tr.t("Drag a band, or double-click it to reset. Changes apply to the song as it plays."); color: r.w(0.45); font.family: Theme.bodyFont; font.pixelSize: 12 }
            }
        }
    }
    readonly property bool popupOpen: presetMenu.opened || savePopup.opened
    Sheet {
        id: presetMenu
        padding: 12; width: 300; height: Math.min(460, r.height - 80)
        contentItem: ListView {
            clip: true; boundsBehavior: Flickable.StopAtBounds
            header: Txt { text: Tr.t("Presets"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 18; font.weight: Font.Bold; leftPadding: 8; topPadding: 4; bottomPadding: 8 }
            model: r.app.eqAll
            delegate: NavItem {
                required property var modelData
                required property int index
                width: ListView.view.width; height: 44
                icon: index >= r.app.eqPresets.length ? "bookmark" : "graphic_eq"; text: modelData.n; selected: r.app.eqName === modelData.n
                onClicked: { r.app.setEq(modelData.g); presetMenu.close() }
                onRightClicked: if (index >= r.app.eqPresets.length) r.app.deleteEqPreset(modelData.n)
            }
        }
    }

    Sheet {
        id: savePopup
        width: 360
        contentItem: Column {
            spacing: 14
            Txt { text: Tr.t("Save equalizer preset"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 20; font.weight: Font.Bold }
            TextField {
                id: presetName
                width: parent.width; height: 46
                placeholderText: Tr.t("Preset name"); color: Theme.fg; placeholderTextColor: Theme.fgVariant
                font.family: Theme.bodyFont; font.pixelSize: 15; leftPadding: 18; maximumLength: 30
                background: Rectangle { radius: 23; color: Theme.container; border.width: presetName.activeFocus ? 2 : 0; border.color: Theme.primary }
                onAccepted: { r.app.saveEqPreset(presetName.text); savePopup.close() }
            }
            Row {
                layoutDirection: Qt.RightToLeft; width: parent.width; spacing: 8
                PillButton { text: Tr.t("Save"); variant: "filled"; enabled: presetName.text.trim().length > 0; onClicked: { r.app.saveEqPreset(presetName.text); savePopup.close() } }
                PillButton { text: Tr.t("Cancel"); variant: "text"; onClicked: savePopup.close() }
            }
        }
    }

    // sleep timer
    Component {
        id: sleepPanel
        Item {
            Column {
                anchors.centerIn: parent
                width: Math.min(parent.width, 380); spacing: 10
                Txt { text: Tr.t("Sleep timer"); color: r.ink; font.family: Theme.headFont; font.pixelSize: 24; font.weight: Font.Bold }
                Txt { text: r.app.sleepAtSongEnd ? Tr.t("Stops after this song") : (r.app.sleepEnd > 0 ? Tr.t("Pauses in ") + r.app.fmt(r.app.sleepLeft) : Tr.t("Music fades out and pauses by itself")); color: r.app.sleepOn ? r.accent : r.w(0.6); font.family: Theme.bodyFont; font.pixelSize: 14; bottomPadding: 8 }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: [{t: Tr.t("15 min"), m: 15}, {t: Tr.t("30 min"), m: 30}, {t: Tr.t("45 min"), m: 45}, {t: Tr.t("1 hour"), m: 60}, {t: Tr.t("2 hours"), m: 120}, {t: Tr.t("End of song"), m: -1}]
                        delegate: Item {
                            required property var modelData
                            width: sl.implicitWidth + 36; height: 40
                            scale: sma.pressed ? 0.97 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.quick } }
                            Rectangle { anchors.fill: parent; radius: 20; color: r.w(sma.containsMouse ? 0.16 : 0.09); Behavior on color { ColorAnimation { duration: Theme.quick } } }
                            Txt { id: sl; anchors.centerIn: parent; text: modelData.t; color: r.ink; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold }
                            MouseArea { id: sma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: modelData.m < 0 ? r.app.sleepAfterSong() : r.app.setSleep(modelData.m) }
                        }
                    }
                }
                PillButton { visible: r.app.sleepOn; text: Tr.t("Turn off"); icon: "close"; onClicked: r.app.setSleep(0) }
            }
        }
    }
}
