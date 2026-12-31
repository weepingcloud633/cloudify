import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import CloudMusic

ApplicationWindow {
    id: win
    // Windows startup: open in the tray
    readonly property bool trayStart: Qt.application.arguments.indexOf("--tray") >= 0
    visible: !trayStart
    width: Math.min(1360, Screen.desktopAvailableWidth * 0.92)
    height: Math.min(840, Screen.desktopAvailableHeight * 0.92)
    minimumWidth: 860
    minimumHeight: 560
    title: Tr.t("Cloudify")
    color: Theme.background
    flags: Qt.Window | Qt.FramelessWindowHint

    // where it was left, if that is still on a screen
    property bool wasMax: false
    function fits(g) {
        if (!g || !(g.w >= minimumWidth) || !(g.h >= minimumHeight)) return false
        return Qt.application.screens.some(function(s) { return g.x + 100 < s.virtualX + s.width && g.x + g.w > s.virtualX + 100 && g.y > s.virtualY - 20 && g.y < s.virtualY + s.height - 100 })
    }
    function restoreWindow(g) {
        if (fits(g)) { width = g.w; height = g.h; x = g.x; y = g.y }
        wasMax = g !== undefined && g.max === true
        if (wasMax && !trayStart) showMaximized()
    }
    function saveWindow() {
        if (nativeFull || visibility !== Window.Windowed && visibility !== Window.Maximized) return
        var max = visibility === Window.Maximized, o = settings.window || {}
        saveUi("window", max ? {x: o.x, y: o.y, w: o.w, h: o.h, max: true} : {x: x, y: y, w: width, h: height, max: false})
    }
    Timer { id: geoT; interval: 800; onTriggered: win.saveWindow() }
    function moved() { if (layoutReady && !autotest && !playOnly) geoT.restart() }
    onXChanged: moved()
    onYChanged: moved()
    onWidthChanged: moved()
    onHeightChanged: moved()

    // mini player
    property bool mini: false
    property point miniAt: Qt.point(-1, -1)
    function openMini() {
        if (mini || gate) return
        if (nativeFull) setFull(false)
        mini = true; showMinimized()
    }
    function closeMini() { if (miniL.item) miniAt = Qt.point(miniL.item.x, miniL.item.y); mini = false }
    Loader {
        id: miniL
        active: win.mini
        sourceComponent: Component { MiniPlayer { app: win; onExpand: win.showWindow(); onDismiss: { win.closeMini(); win.close() } } }
        onLoaded: {
            var s = win.screen, seen = win.miniAt.x >= 0
            item.x = seen ? win.miniAt.x : s.virtualX + s.desktopAvailableWidth - item.width - 24
            item.y = seen ? win.miniAt.y : s.virtualY + s.desktopAvailableHeight - item.height - 24
            backend.roundWindow(item.title)
        }
    }

    // plugins
    property var plugins: []
    function refreshPlugins() { plugins = JSON.parse(backend.plugins()) }
    function commandsOf(kind) {
        var out = []
        if (settings.plugins === true) plugins.forEach(function(p) { if (p.enabled) p[kind].forEach(function(c) { out.push({plugin: p.id, name: p.name, id: c.id, title: c.title}) }) })
        return out
    }
    readonly property var pluginCommands: commandsOf("commands")
    readonly property var pluginSongCommands: commandsOf("songCommands")
    property string pluginTold: ""
    function tellPlugins() {
        var id = cur ? cur.id : ""
        if (id === pluginTold) return
        pluginTold = id
        if (cur && settings.plugins === true) backend.pluginTrack(JSON.stringify(cur))
    }
    function openPluginMenu(pos) { pluginMenu.popup(pos) }
    property var newPlugin: null
    function pickPlugin() { fd.active = true; fd.item.pickPlugin() }
    function offerPlugin(path) {
        var r = JSON.parse(backend.pluginInspect(path))
        if (r.ok) { newPlugin = r.plugin; pluginAsk.open() } else note = r.error
    }
    function installPlugin() { var e = backend.pluginInstall(); pluginAsk.close(); refreshPlugins(); note = e !== "" ? e : Tr.t("Plugin installed") }

    // new releases
    property var releases: []
    property bool releasesBusy: false
    property string releasesNote: ""
    function loadReleases(force) {
        if (releasesBusy) return
        if (settings.offline === true) { releasesNote = Tr.t("You are in offline mode"); return }
        releasesBusy = true; releasesNote = ""; backend.newReleases(force)
    }

    // songs to add to a playlist
    property string addQuery: ""
    property var addFound: []
    function searchToAdd(q) { addQuery = q.trim(); if (addQuery === "") addFound = []; else backend.search(addQuery) }
    function addFoundTo(pl, t) { backend.addToPlaylist(pl.id, JSON.stringify(t)); reload(); note = Tr.t("Added to ") + pl.name }

    TitleBar { id: topBar; z: 100; visible: !win.nativeFull; host: win; slim: win.immersive || win.gate; classic: win.classic; anchors.left: parent.left; anchors.right: parent.right; ink: win.immersive ? "white" : Theme.fgVariant }
    Repeater {
        model: [
            {e: Qt.LeftEdge, c: Qt.SizeHorCursor}, {e: Qt.RightEdge, c: Qt.SizeHorCursor},
            {e: Qt.TopEdge, c: Qt.SizeVerCursor}, {e: Qt.BottomEdge, c: Qt.SizeVerCursor},
            {e: Qt.LeftEdge | Qt.TopEdge, c: Qt.SizeFDiagCursor}, {e: Qt.RightEdge | Qt.BottomEdge, c: Qt.SizeFDiagCursor},
            {e: Qt.RightEdge | Qt.TopEdge, c: Qt.SizeBDiagCursor}, {e: Qt.LeftEdge | Qt.BottomEdge, c: Qt.SizeBDiagCursor}
        ]
        delegate: MouseArea {
            required property var modelData
            z: 101
            visible: win.visibility !== Window.Maximized && !win.nativeFull
            readonly property bool l: (modelData.e & Qt.LeftEdge) !== 0
            readonly property bool rt: (modelData.e & Qt.RightEdge) !== 0
            readonly property bool tp: (modelData.e & Qt.TopEdge) !== 0
            readonly property bool bt: (modelData.e & Qt.BottomEdge) !== 0
            x: l ? 0 : (rt ? win.width - 6 : 6)
            y: tp ? 0 : (bt ? win.height - 6 : 6)
            width: (l || rt) ? 6 : win.width - 12
            height: (tp || bt) ? 6 : win.height - 12
            cursorShape: modelData.c
            onPressed: win.startSystemResize(modelData.e)
        }
    }

    // state
    property var results: []
    property var found: null
    property bool searching: false
    property var lib: ({liked: [], playlists: []})
    property string page: "home" // home | search | liked | playlists | playlist...
    property var shownPlaylist: null
    property var queue: []
    property int qi: -1
    property string note: ""
    property real importFrac: -1
    property bool shuffle: false
    property int repeat: 0 // 0 off, 1 all, 2 this song
    property bool loading: false
    property string context: "" // "liked", "playlist:<id>", "mix:<name>"...
    readonly property string contextName: {
        if (context === "liked") return Tr.t("Liked songs")
        if (context === "songs") return Tr.t("Songs")
        if (context === "local") return Tr.t("Local Files")
        if (context.indexOf("playlist:") === 0) { for (var i = 0; i < lib.playlists.length; i++) if (lib.playlists[i].id === context.substring(9)) return lib.playlists[i].name; return "" }
        return context.indexOf(":") > 0 ? context.substring(context.indexOf(":") + 1) : ""
    }
    property real volume: 0.8
    property bool immersive: false
    readonly property var searchView: searchL.item
    readonly property var tracksPage: tracksL.item
    property var lyr: ({vid: "", state: "idle", synced: false, lines: []})
    property var profiles: []
    property var profile: null
    property bool gate: false
    property var bands: []
    property vector4d energy: Qt.vector4d(0.1, 0.08, 0.07, 0.09)
    readonly property int lyrIdx: {
        var p = (immersive ? rawPosition : position) + 200 + (lyr.offset || 0), L = lyr.lines
        if (!lyr.synced || !L.length || p < L[0].t) return -1
        var lo = 0, hi = L.length - 1
        while (lo < hi) { var mid = (lo + hi + 1) >> 1; if (L[mid].t <= p) lo = mid; else hi = mid - 1 }
        return lo
    }
    function shiftLyrics(ms) {
        if (lyr.state !== "ready" || !lyr.synced) return
        var o = Math.max(-20000, Math.min(20000, (lyr.offset || 0) + ms))
        backend.lyricsOffset(lyr.vid, o); lyr = Object.assign({}, lyr, {offset: o})
    }
    readonly property var cur: qi >= 0 && qi < queue.length ? queue[qi] : null
    readonly property var audio: eng.item
    readonly property bool playing: audio ? audio.playing : false
    readonly property real position: audio ? audio.position : resumeAt
    readonly property real rawPosition: position
    readonly property real duration: audio ? audio.duration : (cur ? cur.dur * 1000 : 0)
    // Swiftify's opening shape
    property real immReveal: 0
    property real revealReach: 0
    property real revealSpin: 0
    property real revealSpinStart: 0
    property real immFade: 1
    property string revealShape: "cookie9"
    readonly property bool immActive: immReveal > 0
    readonly property var revealShapes: ["cookie9", "cookie6", "clover4", "clover8", "sunny", "verySunny", "softBurst", "burst", "flower", "puffy", "pentagon", "gem"]
    function shapeParams(n) {
        switch (n) {
        case "cookie6": return Qt.vector4d(6, 0.1, 1, 0)
        case "cookie9": return Qt.vector4d(9, 0.09, 1, 0)
        case "clover4": return Qt.vector4d(4, 0.42, 0.55, 0)
        case "clover8": return Qt.vector4d(8, 0.28, 0.6, 0)
        case "sunny": return Qt.vector4d(8, 0.14, 2.2, 0)
        case "verySunny": return Qt.vector4d(8, 0.26, 2.6, 0)
        case "softBurst": return Qt.vector4d(10, 0.16, 1.5, 0)
        case "burst": return Qt.vector4d(12, 0.24, 2.8, 0)
        case "flower": return Qt.vector4d(8, 0.32, 0.45, 0)
        case "puffy": return Qt.vector4d(6, 0.18, 0.5, 0)
        case "pentagon": return Qt.vector4d(5, 0.12, 3, 0)
        case "gem": return Qt.vector4d(6, 0.08, 4, 0)
        default: return Qt.vector4d(0, 0, 1, 0)
        }
    }
    function mo(ms) { return Theme.motion ? ms : 0 }
    onImmersiveChanged: {
        if (!immersive) { fullOnly = false; setFull(false) }
        if (immersive) revealShape = revealShapes[Math.floor(Math.random() * revealShapes.length)]
        tidyT.restart()
        if (immersive) seeT.restart(); else { seeT.stop(); backend.visualize(""); bands = [] }
        openMotion.stop(); closeMotion.stop()
        revealSpinStart = revealSpin % (2 * Math.PI); revealSpin = revealSpinStart
        if (immersive) openMotion.start(); else closeMotion.start()
    }
    SequentialAnimation {
        id: openMotion
        PropertyAction { target: win; property: "immFade"; value: Theme.motion ? 1 : 0 }
        PropertyAction { target: win; property: "immReveal"; value: 0.01 }
        ParallelAnimation {
            NumberAnimation { target: win; property: "revealSpin"; to: win.revealSpinStart + 1.6 * Math.PI; duration: win.mo(600) }
            SequentialAnimation {
                NumberAnimation { target: win; property: "revealReach"; to: 0.2; duration: win.mo(260); easing.type: Easing.OutBack; easing.overshoot: 2.4 }
                PauseAnimation { duration: win.mo(60) }
                NumberAnimation { target: win; property: "revealReach"; to: 1; duration: win.mo(280); easing.type: Easing.InBack; easing.overshoot: 1.2 }
            }
        }
        PropertyAction { target: win; property: "immReveal"; value: 1 }
        NumberAnimation { target: win; property: "immFade"; to: 1; duration: Theme.motion ? 0 : 240 }
    }
    SequentialAnimation {
        id: closeMotion
        PropertyAction { target: win; property: "immReveal"; value: Math.min(win.immReveal, 0.99) }
        NumberAnimation { target: win; property: "immFade"; to: Theme.motion ? 1 : 0; duration: Theme.motion ? 0 : 200 }
        ParallelAnimation {
            NumberAnimation { target: win; property: "immReveal"; to: 0; duration: win.mo(520); easing.type: Easing.OutCubic }
            NumberAnimation { target: win; property: "revealReach"; to: 0; duration: win.mo(520); easing.type: Easing.OutCubic }
            NumberAnimation { target: win; property: "revealSpin"; to: win.revealSpinStart + 1.4; duration: win.mo(520); easing.type: Easing.OutCubic }
        }
        PropertyAction { target: win; property: "immReveal"; value: 0 }
        ScriptAction { script: { gc(); backend.trimMemory() } }
    }
    // back and forward
    property var navBack: []
    property var navFwd: []
    property var navHere: ({page: "home", pl: null, artist: null})
    function navSame(a, b) { return a.page === b.page && (a.page !== "playlist" || a.pl === b.pl || (a.pl && b.pl && a.pl.id !== "" && a.pl.id === b.pl.id)) && (a.page !== "artist" || a.artist === b.artist) }
    function navNote() {
        var n = {page: page, pl: shownPlaylist, artist: artist}
        if (!navSame(n, navHere)) { navBack = navBack.concat([navHere]).slice(-50); navFwd = [] }
        navHere = n
    }
    function navOk(n) { return n.page !== "playlist" || (n.pl && (n.pl.temp || lib.playlists.some(function(p) { return p.id === n.pl.id }))) }
    function navTo(n) { navHere = n; if (n.pl) shownPlaylist = n.pl; if (n.artist) artist = n.artist; page = n.page }
    function goBack() {
        var b = navBack.slice(), f = navFwd.concat([navHere]), n = null
        while (b.length && !n) { n = b.pop(); if (!navOk(n)) n = null }
        navBack = b; if (n) { navFwd = f; navTo(n) }
    }
    function goForward() {
        var f = navFwd.slice(), b = navBack.concat([navHere]), n = null
        while (f.length && !n) { n = f.pop(); if (!navOk(n)) n = null }
        navFwd = f; if (n) { navBack = b; navTo(n) }
    }
    onShownPlaylistChanged: { Qt.callLater(navNote); searchToAdd(""); recItems = [] }
    onArtistChanged: Qt.callLater(navNote)
    onPageChanged: { Qt.callLater(navNote); if (page === "releases" && releases.length === 0) loadReleases(false); if (page === "local" && !localSeen) { localSeen = true; scanLocal() } }
    onVisibilityChanged: (v) => {
        Theme.windowActive = v !== Window.Minimized && v !== Window.Hidden
        if (!Theme.windowActive) { gc(); backend.trimMemory() }
        // however full screen ended
        if (framed && (v === Window.Windowed || v === Window.Maximized)) { framed = false; backend.fullFrame(false) }
        // the window came back, for example from the taskbar
        if (v === Window.Windowed || v === Window.Maximized) { wasMax = v === Window.Maximized; if (mini) closeMini(); moved() }
    }
    // only at start and when minimized: during use it stutters
    Timer { running: true; interval: 400; onTriggered: backend.styleWindow() }
    Timer { running: true; interval: 4000; onTriggered: backend.trimMemory() }

    function fmt(s) { s = Math.max(0, Math.floor(s)); return Math.floor(s / 60) + ":" + ("0" + (s % 60)).slice(-2) }
    function reload() { lib = JSON.parse(backend.library()) }
    readonly property var likedIds: { var o = {}; for (var i = 0; i < lib.liked.length; i++) o[lib.liked[i].id] = true; return o }
    function isLiked(id) { return likedIds[id] === true }
    function toggleLike(t) { backend.toggleLike(JSON.stringify(t)); reload() }
    function addTo(t) { addMenu.track = t; addMenu.open() }
    function openPage(p) { page = p }
    // "" | now | queue
    readonly property bool classic: settings.layout === "cloudify"
    onClassicChanged: Theme.cardRadius = classic ? 32 : 8
    readonly property real bottomPad: classic ? 124 : 24 // room for the floating player
    readonly property string panelKey: classic ? "classicPanel" : "rightPanel"
    readonly property string panel: settings[panelKey] === "now" || settings[panelKey] === "queue" ? settings[panelKey] : ""
    function focusSearch() { if (classic) { page = "search"; searchView.focusSearch() } else topBar.focusSearch() }
    function saveUi(k, v) { var p = {}; p[k] = v; settings = JSON.parse(backend.saveSettings(JSON.stringify(p))) }
    function setPanel(p) { saveUi(panelKey, p) }
    readonly property var pinnedList: lib.playlists.filter(function(p) { return p.pinned === true })
    function togglePin(pl) { backend.togglePin(pl.id); reload(); note = pl.pinned ? Tr.t("Unpinned") : Tr.t("Pinned to your library") }
    function openPlaylist(pl) { shownPlaylist = pl; page = "playlist" }
    function openImport() { importPopup.open() }
    function closeImport() { importPopup.close() }
    function playList(tracks, i, from) {
        if (settings.offline === true) {
            var t0 = tracks[i]
            if (!canPlay(t0)) { note = Tr.t("Offline: this song is not downloaded"); return }
            tracks = tracks.filter(canPlay); i = tracks.indexOf(t0)
        }
        var hid = hiddenIn(from), first = tracks[i]
        tracks = tracks.filter(function(t) { return t === first || !hid[t.id] }); i = tracks.indexOf(first)
        if (cur && cur.id !== first.id) keepPast()
        ahead = []; backing = false; listNo++
        context = from || ""
        order = tracks
        if (shuffle) { queue = [tracks[i]].concat(shuffled(tracks.filter(function(x, k) { return k !== i }))); qi = 0 }
        else { queue = tracks; qi = i }
        startCurrent()
        if (shuffle && smart) sprinkle()
    }
    function hiddenIn(from) {
        var o = {}, pl = (from || "").indexOf("playlist:") === 0 ? lib.playlists.filter(function(p) { return p.id === from.substring(9) })[0] : null
        if (pl) (pl.hidden || []).forEach(function(id) { o[id] = true })
        return o
    }
    function playAll(tracks, from) {
        var hid = hiddenIn(from), ok = tracks.filter(function(t) { return canPlay(t) && !hid[t.id] })
        if (ok.length === 0) { if (tracks.length) note = settings.offline === true ? Tr.t("Offline: this song is not downloaded") : Tr.t("Every song here is hidden"); return }
        playList(ok, shuffle ? Math.floor(Math.random() * ok.length) : 0, from)
    }
    // `broken`: the current song did not play, so Previous does not lead to it
    function jumpTo(i, broken) {
        if (i < 0 || i >= queue.length) return
        if (i !== qi) { if (!broken) keepPast(); forwardTo(queue[i]) }
        backing = false; qi = i; startCurrent()
    }
    // Previous and Next retrace what was really played, across lists, like a browser's back and forward.
    // {s: song, q: queue, o: order, i: place, c: context, n: number of the list}
    property var past: []  // newest last
    property var ahead: [] // left by going back
    property int listNo: 0
    property bool backing: false // the last move was backwards
    function spot() { return {s: cur, q: queue, o: order, i: qi, c: context, n: listNo} }
    function keepPast() { if (cur) past = past.concat([spot()]).slice(-50) }
    function forwardTo(t) { ahead = ahead.length && ahead[ahead.length - 1].s.id === t.id ? ahead.slice(0, -1) : [] }
    function visit(e) {
        var k = e.i
        if (e.n === listNo) {
            // the same list, perhaps edited or mixed since
            if (!queue[k] || queue[k].id !== e.s.id) k = queue.findIndex(function(x) { return x.id === e.s.id })
            if (k < 0) { var q = queue.slice(); q.splice(qi, 0, e.s); queue = q; k = qi }
        } else { queue = e.q; order = e.o; context = e.c; listNo = e.n }
        qi = k; startCurrent()
    }
    function lastOf(l) { while (l.length) { var e = l.pop(); if (e.s.id !== cur.id && canPlay(e.s)) return e } return null }
    // `broken`: as in jumpTo
    function stepBack(broken) {
        var l = past.slice(), e = lastOf(l), here = spot()
        past = l; backing = true
        if (!e) for (var k = qi - 1; k >= 0 && !e; k--) if (canPlay(queue[k])) e = {s: queue[k], i: k, n: listNo}
        if (!e) { if (!broken) seek(0); return }
        if (!broken) ahead = ahead.concat([here])
        visit(e)
    }
    // shuffle: the queue itself is mixed
    property var order: [] // before mixing
    function shuffled(a) {
        var l = a.slice()
        for (var i = l.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)), x = l[i]; l[i] = l[j]; l[j] = x }
        return l
    }
    // off, shuffle, smart shuffle: a recommended song after every third
    property bool smart: false
    readonly property string shuffleIcon: shuffle && smart ? "shuffle_on" : "shuffle"
    readonly property string shuffleTip: !shuffle ? Tr.t("Shuffle") : smart ? Tr.t("Smart shuffle is on") : Tr.t("Shuffle is on")
    function cycleShuffle() {
        if (!shuffle) shuffle = true
        else if (!smart && settings.offline !== true && cur && cur.id.indexOf("local:") !== 0) { smart = true; sprinkle(); note = Tr.t("Smart shuffle: recommended songs mixed in") }
        else { smart = false; shuffle = false }
    }
    function sprinkle() { if (cur && cur.id.indexOf("local:") !== 0 && settings.offline !== true) askRadio(cur.id, "smart") }
    // why a radio was asked for: play | skip | more | smart
    property var radioFor: ({})
    function askRadio(vid, why) {
        var was = radioFor[vid], o = Object.assign({}, radioFor); o[vid] = why; radioFor = o
        if (!was) backend.radio(vid)
    }
    onShuffleChanged: {
        if (!cur) return
        if (shuffle) {
            order = queue
            queue = [cur].concat(shuffled(queue.filter(function(x, k) { return k !== qi }))); qi = 0
            return
        }
        // songs added meanwhile go after the current one
        var here = cur, inQ = {}, was = {}
        queue.forEach(function(x) { inQ[x.id] = true })
        order.forEach(function(x) { was[x.id] = true })
        var back = order.filter(function(x) { return inQ[x.id] })
        var at = back.findIndex(function(x) { return x.id === here.id })
        if (at < 0) { back.unshift(here); at = 0 }
        var added = queue.filter(function(x, k) { return k > qi && !was[x.id] && !x.rec })
        queue = back.slice(0, at + 1).concat(added, back.slice(at + 1)); qi = at
    }
    // queue
    function playNext(t) {
        if (!cur) { playList([t], 0); return }
        var q = queue.slice(); q.splice(qi + 1, 0, t); queue = q; ahead = []; note = Tr.t("Playing next")
    }
    function enqueue(t) {
        if (!cur) { playList([t], 0); return }
        queue = queue.concat([t]); ahead = []; note = Tr.t("Added to queue")
    }
    function enqueueAll(l) {
        l = l.filter(canPlay)
        if (!cur) { playAll(l); return }
        queue = queue.concat(l); ahead = []; note = Tr.t("Added to queue")
    }
    function removeFromQueue(i) {
        if (i === qi || i < 0 || i >= queue.length) return
        ahead = []
        var q = queue.slice(); q.splice(i, 1); queue = q
        if (i < qi) qi--
    }
    function clearUpNext() { if (cur) { queue = queue.slice(0, qi + 1); ahead = []; note = Tr.t("Queue cleared") } }
    // dislike, exclude, hide
    function flagged(kind, id) { var l = lib[kind] || []; return l.indexOf(id) >= 0 }
    function isDisliked(id) { return flagged("disliked", id) }
    function isExcluded(id) { return flagged("excluded", id) }
    function isHidden(plId, id) {
        for (var i = 0; i < lib.playlists.length; i++) if (lib.playlists[i].id === plId) return (lib.playlists[i].hidden || []).indexOf(id) >= 0
        return false
    }
    function toggleDislike(t) {
        var on = !isDisliked(t.id)
        backend.setFlag("disliked", t.id, on); reload()
        // drop upcoming songs that are now unwanted
        if (on) { queue = queue.filter(function(x, i) { return i <= qi || x.id !== t.id }); ahead = [] }
        note = on ? Tr.t("We won't recommend this song again") : Tr.t("Dislike removed")
    }
    function toggleExclude(t) {
        var on = !isExcluded(t.id)
        backend.setFlag("excluded", t.id, on); reload()
        note = on ? Tr.t("Left out of your taste profile") : Tr.t("Back in your taste profile")
    }
    function toggleHide(plId, t) {
        var on = !isHidden(plId, t.id)
        backend.hideInPlaylist(plId, t.id, on); reload()
        if (on && context === "playlist:" + plId) {
            queue = queue.filter(function(x, i) { return i <= qi || x.id !== t.id }); ahead = []
            if (cur && cur.id === t.id) next()
        }
        note = on ? Tr.t("Hidden in this playlist") : Tr.t("Showing again")
    }
    function clearFlags(kind) { backend.setFlag(kind, "", false); reload(); note = Tr.t("Cleared") }
    function openSleep() { sleepMenu.open() }
    function songMenuFor(t, pos) { songMenu.track = t; songMenu.popup(pos) }
    function under(item) { var p = item.mapToItem(null, 0, 0); return {x: p.x, y: p.y - 4, x2: p.x + item.width, y2: p.y + item.height + 4} }
    property string wantPanel: ""
    function openPanel(p) { if (immersive && imm.item) imm.item.swapPanel(p); else { wantPanel = p; immersive = true } }
    // equalizer
    readonly property var eqPresets: [{"n": "Flat", "g": [0, 0, 0, 0, 0, 0]}, {"n": "Bass Booster", "g": [7, 5.5, 2.5, 0, 0, 0]}, {"n": "Bass Reducer", "g": [-7, -5.5, -2.5, 0, 0, 0]}, {"n": "Treble Booster", "g": [0, 0, 0, 2.5, 5, 7]}, {"n": "Treble Reducer", "g": [0, 0, 0, -2.5, -5, -7]}, {"n": "Vocal Booster", "g": [-2.5, -3, 2.5, 5, 3.5, -1.5]}, {"n": "Acoustic", "g": [4.5, 3.5, 1.5, 2, 3, 3.5]}, {"n": "Classical", "g": [4.5, 3.5, 2, 0, -1.5, 3]}, {"n": "Dance", "g": [6, 4.5, 1, -1, 2, 3.5]}, {"n": "Deep", "g": [6, 4, 1.5, 1, -2, -4.5]}, {"n": "Electronic", "g": [5, 3.5, -0.5, 1, 2, 5]}, {"n": "Hip-Hop", "g": [6, 4.5, 1.5, 1.5, -1, 2]}, {"n": "Jazz", "g": [4, 3, 1, 2, 2, 3]}, {"n": "Latin", "g": [5, 2.5, 0, 0, 2.5, 5]}, {"n": "Loudness", "g": [6.5, 4, 0, 1, -2.5, 5]}, {"n": "Lounge", "g": [-3, 0.5, 2.5, 3, 1, -1.5]}, {"n": "Piano", "g": [3, 1.5, 0, 2, 3, 3]}, {"n": "Pop", "g": [-1.5, 1, 3.5, 3.5, 1, -1.5]}, {"n": "R&B", "g": [5, 5.5, 2, -1.5, 2, 3.5]}, {"n": "Rock", "g": [5, 3.5, 1, -1, 2.5, 4.5]}, {"n": "Small Speakers", "g": [5.5, 4, 2, 0, -1, -3]}, {"n": "Spoken Word", "g": [-3, -1, 3, 4.5, 3, 0]}]
    property var eqGains: [0, 0, 0, 0, 0, 0]
    readonly property var eqCustom: settings.eqCustom || []
    readonly property var eqAll: eqPresets.concat(eqCustom)
    readonly property string eqName: {
        for (var i = 0; i < eqAll.length; i++) {
            var ok = true
            for (var k = 0; k < 6; k++) if (Math.abs(eqAll[i].g[k] - eqGains[k]) > 0.05) { ok = false; break }
            if (ok) return eqAll[i].n
        }
        return "Custom"
    }
    function saveEqPreset(name) {
        name = name.trim().substring(0, 30)
        if (!name) return
        var list = eqCustom.filter(function(p) { return p.n !== name })
        list.push({n: name, g: eqGains.slice()})
        setSetting("eqCustom", list); note = Tr.t("Saved preset ") + name
    }
    function deleteEqPreset(name) { setSetting("eqCustom", eqCustom.filter(function(p) { return p.n !== name })) }
    function setEq(g) {
        eqGains = g
        backend.setEq(JSON.stringify(g))
        eqSave.restart()
    }
    Timer { id: eqSave; interval: 600; onTriggered: win.settings = JSON.parse(backend.saveSettings(JSON.stringify({eq: win.eqGains, eqPreset: win.eqName}))) }
    // daily mixes
    property var mixes: []
    property string mixNote: ""
    property bool mixBusy: false
    function remix(force) { mixBusy = true; backend.makeMixes(force) }
    Timer { running: !win.autotest && !win.playOnly; interval: 2500; onTriggered: win.remix(false) }
    property var repeatMix: null
    readonly property var madeFor: (repeatMix ? [repeatMix] : []).concat(mixes)
    function loadOnRepeat() { var l = JSON.parse(backend.onRepeat()); repeatMix = l.length < 5 ? null : {name: Tr.t("On repeat"), desc: Tr.t("What you play the most this month"), tracks: l} }
    function repairSongs() { if (settings.offline !== true) backend.repairSongs(JSON.stringify(recent.concat(queue).filter(function(t) { return !t.artists }).map(function(t) { return t.id }))) }
    Timer { running: !win.autotest && !win.playOnly; interval: 3500; onTriggered: { win.loadOnRepeat(); win.repairSongs() } }
    // songs that fit a playlist
    property string recSeed: ""
    property var recItems: []
    function loadRecs(pl) {
        recItems = []
        var l = pl.tracks.filter(function(t) { return t.id.indexOf("local:") !== 0 })
        if (l.length === 0 || settings.offline === true) return
        recSeed = l[Math.floor(Math.random() * l.length)].id; backend.similar(recSeed)
    }
    property var creditsOf: null
    function openCredits(s) { creditsOf = {song: s, busy: true, parts: []}; creditsSheet.open(); backend.credits(s.id) }
    function copyText(s, said) { clip.text = s; clip.selectAll(); clip.copy(); note = said }
    function copyLink(s) { copyText("https://music.youtube.com/watch?v=" + s.id, Tr.t("Link copied")) }
    // followed artists and saved albums
    function isSaved(id) { return (lib.saved || []).some(function(x) { return x.browseId === id }) }
    function toggleSaved(x) { var on = backend.toggleSaved(JSON.stringify(x)); reload(); note = on ? Tr.t("Added to Your Library") : Tr.t("Removed from Your Library") }
    function openSaved(x) { if (x.browseId.indexOf("UC") === 0) openArtist(x); else openAlbum(x) }
    function moveSong(pl, from, to) { backend.moveInPlaylist(pl.id, from, to); reload() }
    function openMix(m) { openPlaylist({id: "", temp: true, kind: "mix", name: m.name, desc: m.desc || "", tracks: m.tracks}) }
    // recently played
    property var recent: []
    function pushRecent(t) {
        var r = [t]
        for (var i = 0; i < recent.length && r.length < 24; i++) if (recent[i].id !== t.id) r.push(recent[i])
        recent = r
        if (!autotest && !playOnly) backend.saveSettings(JSON.stringify({recent: r}))
    }
    // sleep timer
    property real sleepEnd: 0 // ms since epoch, 0 = off
    property bool sleepAtSongEnd: false
    property real sleepFade: 1
    property int sleepLeft: 0 // seconds
    readonly property bool sleepOn: sleepEnd > 0 || sleepAtSongEnd
    function setSleep(minutes) {
        sleepAtSongEnd = false; sleepFade = 1; sleepAnim.stop()
        sleepEnd = minutes > 0 ? Date.now() + minutes * 60000 : 0
        sleepLeft = minutes * 60
        note = minutes > 0 ? Tr.t("Sleep timer: ") + minutes + " " + Tr.t("min") : Tr.t("Sleep timer off")
    }
    onSleepAtSongEndChanged: scheduleNext()
    function sleepAfterSong() { sleepAnim.stop(); sleepEnd = 0; sleepFade = 1; sleepAtSongEnd = true; note = Tr.t("Stopping after this song") }
    NumberAnimation { id: sleepAnim; target: win; property: "sleepFade"; to: 0; duration: 12000; easing.type: Easing.InQuad }
    Timer {
        running: win.sleepEnd > 0; interval: 1000; repeat: true
        onTriggered: {
            win.sleepLeft = Math.max(0, Math.round((win.sleepEnd - Date.now()) / 1000))
            if (win.sleepLeft <= 12 && !sleepAnim.running && win.sleepFade === 1) { sleepAnim.duration = Math.max(1, win.sleepLeft) * 1000; sleepAnim.start() }
            if (win.sleepLeft <= 0) { sleepAnim.stop(); if (win.audio) win.audio.pause(); win.sleepEnd = 0; win.sleepFade = 1; win.note = Tr.t("Sleep timer: paused") }
        }
    }
    // `keep`: go on where the last session stopped
    function startCurrent(keep) {
        if (qi < 0 || qi >= queue.length) return
        if (keep !== true) resumeAt = 0
        note = ""; loading = true
        if (audio) audio.stop()
        songChanged()
        // skipping fast: only the song you stop at is fetched
        var now = Date.now(), fast = now - startedAt < 500
        startedAt = now
        if (fast) startT.restart(); else { startT.stop(); fetchSong() }
    }
    property real startedAt: 0
    // a while after a page, a song or the immersive player changed, what they left behind goes back to Windows
    function tidyUp() { gc(); backend.trimMemory() }
    Timer { id: tidyT; interval: 12000; onTriggered: win.tidyUp() }
    Timer { id: startT; interval: 350; onTriggered: win.fetchSong() }
    function fetchSong() { if (!cur) return; backend.play(cur.id); fetchWords() }
    function fetchWords() { backend.lyrics(JSON.stringify(cur)) }
    function songChanged() {
        logListen(); listenTrack = queue[qi]
        pushRecent(queue[qi])
        backend.palette(queue[qi].thumb)
        lyr = {vid: queue[qi].id, state: "loading", synced: false, lines: []}
        saveSession()
    }
    property int nextQi: -1
    // `auto`: the song ended by itself; Next skips even a repeating song
    function pickNext(auto) {
        if (queue.length === 0 || qi < 0 || (auto && repeat === 2)) return -1
        for (var k = qi + 1; k < queue.length; k++) if (canPlay(queue[k])) return k
        if (repeat > 0) for (var j = 0; j < qi; j++) if (canPlay(queue[j])) return j
        return -1
    }
    function scheduleNext() {
        nextQi = sleepAtSongEnd ? -1 : pickNext(true)
        if (nextQi >= 0) backend.prefetch(queue[nextQi].id)
        if (eng.item) eng.item.preload(nextQi >= 0 ? queue[nextQi].id : "")
        // the radio is fetched before the last song ends, so Next has somewhere to go
        if (nextQi < 0 && eng.item && cur && repeat === 0 && !sleepAtSongEnd && settings.autoRadio && settings.offline !== true && cur.id.indexOf("local:") !== 0) askRadio(cur.id, radioFor[cur.id] || "more")
    }
    onRepeatChanged: scheduleNext()
    onQueueChanged: Qt.callLater(scheduleNext)
    // the engine moved on (gapless or crossfade)
    function trackAdvanced(vid) {
        if (autotest) console.log("AUTOTEST advanced vid=" + vid + " nextQi=" + nextQi + " want=" + (nextQi >= 0 && nextQi < queue.length ? queue[nextQi].id : "-"))
        var at = (nextQi >= 0 && nextQi < queue.length && queue[nextQi].id === vid) ? nextQi : -1
        // the queue was edited since: find the song again
        if (at < 0) for (var k = 0; k < queue.length; k++) if (queue[k].id === vid) { at = k; break }
        if (at < 0) return
        if (at !== qi) { keepPast(); forwardTo(queue[at]) }
        backing = false; qi = at; loading = false; resumeAt = 0
        songChanged(); fetchWords()
        // set after the engine took its next song
        if (sleepAtSongEnd) { audio.pause(); sleepAtSongEnd = false; note = Tr.t("Sleep timer: stopped") }
        scheduleNext()
    }
    // the engine had nothing lined up
    function songEnded() {
        if (sleepAtSongEnd) { sleepAtSongEnd = false; note = Tr.t("Sleep timer: stopped"); return }
        var n = pickNext(true)
        if (n >= 0) jumpTo(n)
        else if (repeat > 0) { seek(0); audio.play() }
        else if (settings.autoRadio && cur) skipToRadio()
    }
    property real resumeAt: 0
    function saveSession() {
        if (!cur || autotest || playOnly) return
        var from = Math.max(0, qi - 10), to = Math.min(queue.length, qi + 90)
        backend.saveSession(JSON.stringify({queue: queue.slice(from, to), qi: qi - from, pos: position}))
    }
    Timer { running: win.playing; interval: 15000; repeat: true; onTriggered: win.saveSession() }
    onClosing: (close) => {
        logListen()
        saveSession()
        // closing hides to the tray
        if (settings.closeToTray === true && !quitting && !autotest && !playOnly) { close.accepted = false; hide() }
    }
    property bool quitting: false
    readonly property bool nativeFull: visibility === Window.FullScreen
    property bool framed: false   // the frame is set up for full screen
    property bool fullOnly: false // full screen opened the immersive player: leaving closes both
    function setFull(on) {
        if (on === nativeFull) return
        if (on) { framed = true; backend.fullFrame(true); showFullScreen() } else if (wasMax) showMaximized(); else showNormal()
    }
    function toggleFull() {
        if (nativeFull) { var both = fullOnly; setFull(false); if (both) immersive = false; return }
        fullOnly = !immersive && cur !== null
        if (fullOnly) immersive = true
        setFull(true)
    }
    function leaveSettings() { if (navBack.length > 0) goBack(); else page = "home" }
    function showWindow() { if (wasMax) showMaximized(); else showNormal(); raise(); requestActivate() }
    function quitApp() { quitting = true; logListen(); saveSession(); if (audio) audio.stop(); Qt.quit() }
    function download(tracks) { if (tracks.length) { note = Tr.t("Downloading…"); backend.downloadTracks(JSON.stringify(tracks)) } }
    function toggle() { if (!cur) return; if (!audio) { startCurrent(true); return } playing ? audio.pause() : audio.play() }
    function seek(ms) { if (audio && !loading) audio.seekTo(ms); else resumeAt = ms }
    function next() {
        if (!cur) return
        var l = ahead.slice(), e = lastOf(l)
        if (e) { keepPast(); ahead = l; backing = false; visit(e); return }
        ahead = []
        var n = pickNext(false)
        if (n >= 0) jumpTo(n)
        else if (repeat > 0) seek(0)
        else if (settings.autoRadio && cur) skipToRadio()
        else note = Tr.t("Nothing else in the queue")
    }
    function skipToRadio() {
        if (cur.id.indexOf("local:") === 0 || settings.offline === true) { note = Tr.t("Nothing else in the queue"); return }
        note = Tr.t("Finding the next song…"); askRadio(cur.id, "skip")
    }
    property bool timeLeft: false // the end of the bar: length or time left
    readonly property string endText: timeLeft ? "-" + fmt(Math.max(0, duration - position) / 1000) : fmt(duration / 1000)
    function openKeys() { keysSheet.open() }
    property int fails: 0
    Timer { id: failT; interval: 1500; onTriggered: if (!win.playing && !win.loading) { if (win.backing) win.stepBack(true); else win.jumpTo(win.pickNext(false), true) } }
    property real loudness: 0.8 // where unmuting returns to
    function toggleMute() { if (volume > 0.01) { loudness = volume; volume = 0 } else volume = Math.max(0.05, loudness) }
    property real restartedAt: 0
    // past three seconds it starts the song over; a second press goes back
    function prev() {
        if (!cur) return
        if (position > 3000 && Date.now() - restartedAt > 2500) { restartedAt = Date.now(); seek(0) } else { restartedAt = 0; stepBack(false) }
    }

    readonly property var api: backend
    property var settings: ({quality: "high", autoRadio: true, dynamicColor: true, reduceMotion: false, cacheLimitMB: 2048, volume: 0.8})
    property var engine: ({version: "", message: ""})
    function setSetting(k, v) {
        var p = {}; p[k] = v
        settings = JSON.parse(backend.saveSettings(JSON.stringify(p)))
        applySettings()
    }
    function applyFx() {
        backend.setFx(JSON.stringify({speed: settings.speed, pitch: settings.pitch, normalize: settings.normalize === true, crossfade: settings.crossfade, preamp: settings.preamp}))
    }
    property bool layoutReady: false // settings decide which layout to build
    readonly property string layoutArg: { var a = Qt.application.arguments; for (var i = 0; i < a.length; i++) if (a[i].indexOf("--layout=") === 0) return a[i].substring(9); return "" }
    readonly property string langArg: { var a = Qt.application.arguments; for (var i = 0; i < a.length; i++) if (a[i].indexOf("--lang=") === 0) return a[i].substring(7); return "" }
    function applySettings() {
        if (Object.keys(Tr.tables).length === 0) { var LP = JSON.parse(backend.languages()); Tr.tables = LP.tables; Tr.names = LP.names }
        Tr.set(langArg !== "" ? langArg : settings.language)
        applyFx()
        Theme.reduceMotion = settings.reduceMotion
        Theme.dark = settings.themeMode !== "light"
        Theme.amoled = settings.themeMode === "amoled"
        Theme.themeId = settings.themeId
        if (settings.themeId !== "" && Theme.pal) Theme.seed = Theme.c(9)
        else if (settings.accent !== "") Theme.seed = settings.accent
        else if (!settings.dynamicColor) Theme.seed = "#b8a4f0"
        else if (cur) backend.palette(cur.thumb)
    }
    onVolumeChanged: volSave.restart()
    Timer { id: volSave; interval: 700; onTriggered: if (Math.abs(win.settings.volume - win.volume) > 0.001) win.settings = JSON.parse(backend.saveSettings(JSON.stringify({volume: win.volume}))) }
    function rememberSearch(q) {
        var h = (settings.searchHistory || []).filter(function(x) { return x.toLowerCase() !== q.toLowerCase() })
        h.unshift(q); setSetting("searchHistory", h.slice(0, 12))
    }
    function forgetSearch(q) { setSetting("searchHistory", (settings.searchHistory || []).filter(function(x) { return x !== q })) }
    property string searchQuery: ""
    function runSearch(q) { page = "search"; searchQuery = q; suggestions = []; if (q !== "") { rememberSearch(q); searchAll(q) } }
    function clearSearch() { searchQuery = ""; found = null; searching = false; suggestions = [] }
    function searchAll(q) { found = null; if (settings.offline === true) { note = Tr.t("You are in offline mode"); return } searching = true; backend.searchAll(q) }
    property string albumWanted: ""
    function openAlbum(a) { immersive = false; albumWanted = a.browseId; note = Tr.t("Opening album…"); backend.albumTracks(a.browseId, a.title, a.thumb) }
    function goToAlbum(s) { if (s && s.albumId) openAlbum({browseId: s.albumId, title: s.album, thumb: s.thumb}) }
    function playSpotify(t) { note = Tr.t("Finding it on YouTube Music…"); backend.matchTrack(JSON.stringify(t)) }
    function startRadio(t) {
        if (!t) return
        if (t.id.indexOf("local:") === 0) { note = Tr.t("Radio needs a song from YouTube Music"); return }
        note = Tr.t("Starting radio…"); askRadio(t.id, "play")
    }
    function enterProfile(p, pin) {
        if (!backend.selectProfile(p.id, pin)) return false
        profile = p; reload(); repairSongs(); if (audio) audio.stop(); qi = -1; queue = []; order = []; past = []; ahead = []; context = ""; loading = false; startT.stop(); resumeAt = 0; page = "home"; shownPlaylist = null; gate = false; navBack = []; navFwd = []; navHere = {page: "home", pl: null, artist: null}
        return true
    }
    function saveProfile(name, color) { profile = JSON.parse(backend.saveProfile(name, color)) }
    function setAvatar(path) { var r = JSON.parse(backend.setAvatar(path)); if (r.ok) profile = r.profile; else note = r.error }
    function clearAvatar() { profile = JSON.parse(backend.clearAvatar()) }
    function pickImage() { fd.active = true; fd.item.pickImage() }
    function addProfile(name, color, pin) { var r = JSON.parse(backend.createProfile(name, color, pin)); if (!r.ok) return r.error; profiles = r.profiles; return "" }
    function removeProfile(p, pin) { var r = JSON.parse(backend.deleteProfile(p.id, pin)); if (!r.ok) return r.error; profiles = r.profiles; return "" }

    Component.onCompleted: {
        settings = JSON.parse(backend.settings())
        if (layoutArg !== "") saveUi("layout", layoutArg)
        if (!autotest && !playOnly) restoreWindow(settings.window)
        layoutReady = true
        volume = settings.volume
        recent = settings.recent || []
        if (settings.eq && settings.eq.length === 6) { eqGains = settings.eq; backend.setEq(JSON.stringify(settings.eq)) }
        Theme.reduceMotion = settings.reduceMotion
        if (!autotest) backend.checkEngine(false)
        applySettings()
        profile = JSON.parse(backend.profileInfo())
        reload()
        if (!autotest && !playOnly) {
            var s = JSON.parse(backend.loadSession())
            if (s.queue && s.queue.length > 0 && s.qi >= 0 && s.qi < s.queue.length) {
                queue = s.queue; order = s.queue; qi = s.qi; resumeAt = s.pos || 0
                if (settings.accent === "" && settings.dynamicColor) backend.palette(cur.thumb)
            }
        }
        refreshPlugins(); backend.startPlugins()
        backend.startHotkeys()
        if (!autotest && !playOnly) backend.startTray()
        if (settings.autostart === true && !backend.autostartOn()) backend.setAutostart(true)
    }

    // visualizer
    Timer {
        interval: 33; repeat: true
        running: win.immersive && win.playing && win.cur !== null
        onTriggered: {
            var s = backend.bands(win.cur.id, win.rawPosition)
            if (s === "") return
            var a = s.split(","), b = win.bands.length === 48 ? win.bands.slice() : new Array(48).fill(0)
            for (var i = 0; i < 48; i++) b[i] = Math.max(a[i] / 255, b[i] * 0.85)
            win.bands = b
            function avg(lo, hi) { var t = 0; for (var k = lo; k < hi; k++) t += b[k]; return t / (hi - lo) }
            win.energy = Qt.vector4d(avg(0, 5), avg(5, 11), avg(11, 17), avg(17, 32))
        }
    }
    Timer { id: seeT; interval: 500; onTriggered: backend.visualize(win.immersive && win.cur ? win.cur.id : "") }
    property string seenId: ""
    onCurChanged: {
        var id = cur ? cur.id : ""
        if (id === seenId) return // only its details changed
        seenId = id; if (immersive) seeT.restart()
        tidyT.restart()
        Qt.callLater(tellPlugins); if (!autotest) backend.trayTip(cur ? cur.title + " - " + cur.artist : "Cloudify"); presenceT.restart()
    }
    onNoteChanged: if (note !== "") noteTimer.restart()
    Timer { id: noteTimer; interval: 4000; onTriggered: win.note = "" }

    Backend {
        id: backend
        onSearched: json => {
            var r = JSON.parse(json)
            if (r.q === addQuery && addQuery !== "") { if (r.ok) addFound = r.items.slice(0, 10); else note = r.error; return }
            if (r.ok) { results = r.items; for (var i = 0; i < Math.min(3, r.items.length); i++) backend.prefetch(r.items[i].id) } else note = r.error
        }
        onPlayReady: vid => { if (cur && cur.id === vid && loading) { fails = 0; eng.active = true; eng.item.load(vid); loading = false; scheduleNext(); if (resumeAt > 0) { eng.item.seekTo(resumeAt); resumeAt = 0 } } }
        // a song that cannot play is passed over, but not a whole queue of them
        onPlayFailed: (vid, message) => { if (cur && cur.id === vid) { loading = false; note = message; if (++fails < 4 && (backing ? past.length > 0 || qi > 0 : pickNext(false) > qi)) failT.restart() } }
        onSearchedAll: (query, json) => { if (query !== searchQuery) return; searching = false; found = JSON.parse(json); var s = found.songs; for (var i = 0; i < Math.min(3, s.length); i++) backend.prefetch(s[i].id) }
        onAlbumReady: json => {
            var r = JSON.parse(json)
            if (r.id !== albumWanted) return
            note = ""
            if (!r.ok) { note = r.error; return }
            openPlaylist({id: "", temp: true, kind: "album", browseId: r.id, name: r.album.title, sub: r.album.sub, artists: r.album.artists, thumb: r.album.thumb, tracks: r.album.tracks})
        }
        onSongInfo: json => {
            var by = {};
            [].concat(JSON.parse(json)).forEach(function(s) { by[s.id] = s })
            function better(x) {
                var s = by[x.id]
                if (!s) return x
                var o = Object.assign({}, x, {artists: s.artists, albumId: s.albumId})
                if (s.artist) o.artist = s.artist
                if (s.album || /^\d{4}$/.test(x.album || "")) o.album = s.album
                return o
            }
            function fix(l) { return l.some(function(x) { return by[x.id] !== undefined }) ? l.map(better) : l }
            queue = fix(queue); order = fix(order); recent = fix(recent); reload()
            if (!autotest && !playOnly) backend.saveSettings(JSON.stringify({recent: recent}))
        }
        onCreditsReady: (vid, json) => { if (creditsOf && creditsOf.song.id === vid) creditsOf = {song: creditsOf.song, busy: false, parts: JSON.parse(json).parts} }
        onMatched: json => { var r = JSON.parse(json); if (r.ok) { note = ""; playList([r.track], 0) } else note = r.error }
        onRadioReady: (vid, json) => {
            var r = JSON.parse(json), why = radioFor[vid] || "play", o = Object.assign({}, radioFor)
            delete o[vid]; radioFor = o
            var here = cur !== null && cur.id === vid
            if (why !== "play" && !here) return // moved on meanwhile
            var items = r.ok ? r.items.filter(function(t) { return !isDisliked(t.id) }) : []
            if (why === "play") {
                if (items.length === 0) { note = r.error || Tr.t("No radio for this song"); return }
                if (cur && cur.id === items[0].id) { listNo++; ahead = []; order = items; qi = 0; queue = items; context = "radio:" + Tr.t("Radio"); if (!playing && !loading) toggle() }
                else playList(items, 0, "radio:" + Tr.t("Radio"))
                note = Tr.t("Radio")
                return
            }
            // no song twice, and not this one again under another name
            var seen = {}
            queue.concat(past.slice(-20).map(function(e) { return e.s })).forEach(function(t) { seen[t.id] = seen[dupKey(t)] = true })
            items = items.filter(function(t) { var k = dupKey(t); if (seen[t.id] || seen[k]) return false; seen[k] = true; return true })
            if (why === "smart") {
                if (!smart || !shuffle) return
                var q = queue.slice(0, qi + 1), rest = queue.slice(qi + 1).filter(function(t) { return !t.rec })
                rest.forEach(function(t, i) { q.push(t); if (i % 3 === 2 && items.length) q.push(Object.assign({}, items.shift(), {rec: true})) })
                queue = q
                return
            }
            if (items.length === 0) { if (why === "skip") note = r.error || Tr.t("No radio for this song"); return }
            var at = qi + 1
            queue = queue.concat(items); order = order.concat(items)
            if (why === "skip") jumpTo(at)
        }
        onLyricsReady: (vid, json) => {
            if (!cur || cur.id !== vid) return
            var r = JSON.parse(json)
            lyr = {vid: vid, state: r.lines.length ? "ready" : "none", synced: r.synced, lines: r.lines, source: r.source || "", offset: r.offset || 0}
        }
        onHotkey: action => {
            if (action === "playpause") toggle()
            else if (action === "next") next()
            else if (action === "prev") prev()
            else if (action === "volup") volume = Math.min(1, volume + 0.05)
            else if (action === "voldown") volume = Math.max(0, volume - 0.05)
            else if (action === "like" && cur) toggleLike(cur)
            else if (action === "toggle") { if (win.visible && win.visibility !== Window.Minimized) hide(); else showWindow() }
            else if (action === "show") showWindow()
            else if (action === "quit") quitApp()
        }
        onDownloadProgress: (done, total, message) => note = message
        onPaletteReady: (url, color) => {
            
            if (win.settings.dynamicColor && win.settings.accent === "" && win.settings.themeId === "" && cur && cur.thumb === url) Theme.seed = color
        }
        onSwatchesReady: (url, json) => { if (autotest) console.log("AUTOTEST swatches " + json); if (cur && cur.thumb === url) Theme.swatches = JSON.parse(json) }
        onExportifyFiles: json => { var f = JSON.parse(json); note = Tr.t("Importing ") + f.length + (f.length === 1 ? " playlist" : " playlists") + "…"; for (var i = 0; i < f.length; i++) backend.importFile(f[i]) }
        onMixesReady: json => { var r = JSON.parse(json); mixBusy = false; if (r.ok) { mixes = r.mixes; mixNote = "" } else mixNote = r.error }
        onLocalReady: json => { var r = JSON.parse(json); localTracks = r.tracks; scanning = false; if (r.tracks.length) note = r.tracks.length + " " + Tr.t("local songs") }
        onUpdateChecked: json => {
            var r = JSON.parse(json); update = r; if (autotest) console.log("AUTOTEST update " + json)
            updateMsg = !r.ok ? r.error : (r.available ? "" : (r.none ? Tr.t("No releases have been published yet") : Tr.t("You are up to date") + " (" + r.current + ")"))
        }
        onUpdateProgress: pct => updatePct = pct
        onUpdateDownloaded: json => {
            var r = JSON.parse(json); updatePct = -1
            if (r.ok) { if (backend.launchInstaller()) Qt.quit(); else updateMsg = Tr.t("Could not start the installer") }
            else updateMsg = r.error
        }
        onSimilarReady: (vid, json) => { var r = JSON.parse(json); if (vid === recSeed) { recSeed = ""; recItems = r.items.filter(function(t) { return !isDisliked(t.id) }); return } similarItems = r.items.filter(function(t) { return t.id !== vid && !isDisliked(t.id) }).slice(0, 14) }
        onArtistReady: json => { var r = JSON.parse(json); note = ""; if (!r.ok) { note = r.error; return } artist = r.artist; page = "artist" }
        onSuggestionsReady: (q, json) => { suggestions = JSON.parse(json); suggestionsFor = q }
        onReleasesReady: json => { var r = JSON.parse(json); releasesBusy = false; if (r.ok) releases = r.items; else releasesNote = r.error; if (autotest) console.log("AUTOTEST releases ok=" + r.ok + " n=" + releases.length + " first=" + (releases.length ? releases[0].title + " / " + releases[0].sub : releasesNote)) }
        // the list of actions and their limits is in plugins.rs
        onPluginAction: json => {
            var r = JSON.parse(json)
            if (autotest) console.log("AUTOTEST plugin " + json)
            if (r.a === "play") { if (!playing) toggle() }
            else if (r.a === "pause") { if (playing) toggle() }
            else if (r.a === "next") next()
            else if (r.a === "previous") prev()
            else if (r.a === "seek") seek(r.v * 1000)
            else if (r.a === "volume") volume = r.v
            else if (r.a === "notify") note = r.name + ": " + r.v
            else if (r.a === "stopped") { refreshPlugins(); note = r.name + ": " + Tr.t("this plugin was stopped") }
        }
        onEngineStatus: json => engine = JSON.parse(json)
        onImportProgress: (done, total) => importFrac = done / total
        onImportDone: json => {
            importFrac = -1
            var r = JSON.parse(json)
            if (r.ok) {
                reload()
                note = r.total ? Tr.t("Imported ") + r.found + " / " + r.total : Tr.t("Imported")
                if (r.playlist && r.playlist.id) openPlaylist(r.playlist)
                closeImport()
            } else note = r.error
        }
    }

    // loaded on the first play
    Loader { id: eng; active: false; sourceComponent: Component { AudioEngine { api: backend; fast: win.immersive } } }
    Binding { target: eng.item; property: "volume"; value: win.volume * win.sleepFade; when: eng.item !== null }
    Connections {
        target: eng.item
        function onAdvanced(vid) { win.trackAdvanced(vid) }
        function onEnded() { win.songEnded() }
        function onFailed(message) { win.note = Tr.t("Playback error: ") + message }
    }

    Loader { id: fd; source: "FileDialogs.qml"; active: false }
    Connections {
        target: fd.item
        function onImportPicked(path) { backend.importFile(path) }
        function onImagePicked(path) { if (win.imageFor === "cover") { win.edCover = path; win.imageFor = "avatar" } else win.setAvatar(path) }
        function onFolderPicked(path) { var s = JSON.parse(backend.addLocalFolder(path)); win.scanLocal() }
        function onPluginPicked(path) { win.offerPlugin(path) }
        function onSavePicked(path) { win.note = win.exportPl && backend.exportFile(win.exportPl.id, path) ? Tr.t("Saved") : Tr.t("Could not save") }
    }
    function pickImport() { fd.active = true; fd.item.pickImport() }
    property var exportPl: null
    function saveShareFile(pl) { exportPl = pl; fd.active = true; fd.item.pickSave() }

    TextEdit { id: clip; visible: false }

    // shell
    Item {
        id: shell
        anchors.fill: parent; anchors.topMargin: win.classic ? 40 : 60
        Rectangle { anchors.fill: parent; anchors.topMargin: -60; color: Theme.background }

        readonly property real bodyH: win.classic ? height - 12 : height - 80
        readonly property real panelW: Math.max(280, Math.min(360, win.width * 0.24))
        readonly property bool alone: win.page === "settings" // settings take the whole window
        readonly property real rightW: win.panel !== "" && !alone ? panelW : 0
        // narrow windows fold the library
        readonly property bool tight: win.width - rightW < 860
        readonly property bool folded: tight || win.settings.libraryCompact === true

        Loader {
            id: side
            active: win.layoutReady
            x: win.classic ? 0 : 8; height: shell.bodyH
            visible: width > 0
            width: shell.alone ? 0 : win.classic ? (win.width - shell.rightW < 740 ? 72 : 276) : (shell.folded ? 72 : 300)
            clip: true
            Behavior on width { enabled: Theme.motion; NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
            sourceComponent: win.classic ? sideBar : library
            Component { id: sideBar; SideBar { app: win } }
            Component { id: library; LibraryPanel { app: win; compact: width < 180; canExpand: !shell.tight; onToggled: win.saveUi("libraryCompact", !shell.folded) } }
        }

        Rectangle {
            id: card
            x: shell.alone ? 8 : side.x + side.width + 8
            width: rightP.x - 8 - x
            height: shell.bodyH
            radius: Theme.cardRadius
            color: Theme.surface
            clip: true

            // hidden pages draw nothing
            component Page: Loader {
                id: pg
                property bool on: false
                anchors.fill: parent
                active: false
                onOnChanged: if (on) active = true
                Component.onCompleted: if (on) active = true
                Timer { running: !pg.on && pg.active; interval: 8000; onTriggered: { pg.active = false; tidyT.restart() } }
                opacity: on ? 1 : 0
                visible: opacity > 0.01
                enabled: on
                transform: Translate { y: pg.on || !Theme.motion ? 0 : 12; Behavior on y { NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } } }
                Behavior on opacity { NumberAnimation { duration: pg.on ? Theme.normal : 100; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
            }
            Page { on: win.page === "home" && win.layoutReady; sourceComponent: win.classic ? homeClassic : homeSpotify; Component { id: homeClassic; HomeClassic { app: win } } Component { id: homeSpotify; HomeView { app: win } } }
            Page { id: searchL; on: win.page === "search"; sourceComponent: Component { SearchView { app: win } } }
            Page { on: win.page === "stats"; sourceComponent: Component { StatsView { app: win } } }
            Page { id: tracksL; on: ["liked", "songs", "local", "playlists", "playlist", "artist"].indexOf(win.page) >= 0; sourceComponent: Component { TracksPage { app: win } } }
            Page { on: win.page === "releases"; sourceComponent: Component { ReleasesPage { app: win } } }
            Page { id: settingsL; on: win.page === "settings"; sourceComponent: Component { SettingsView { app: win } } }
            Rectangle {
                visible: win.classic
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: 120
                gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 0.75; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.92) } GradientStop { position: 1; color: Theme.surface } }
            }
            // `clip` is square: this frame covers the card's corners
            Rectangle {
                visible: win.classic
                anchors.fill: parent; anchors.margins: -Theme.cardRadius
                radius: Theme.cardRadius * 2; color: "transparent"
                border.width: Theme.cardRadius; border.color: Theme.background
            }
        }

        Loader {
            id: rightP
            active: visible
            readonly property string mode: win.panel !== "" ? win.panel : last || "now"
            sourceComponent: Component { NowPanel { app: win; mode: rightP.mode } }
            property real shownW: shell.rightW
            Behavior on shownW { enabled: Theme.motion; NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
            // keeps its content while sliding away
            property string last: "now"
            Connections { target: win; function onPanelChanged() { if (win.panel !== "") rightP.last = win.panel } }
            Component.onCompleted: if (win.panel !== "") last = win.panel
            width: shell.panelW; height: shell.bodyH
            x: shell.width - (shownW > 0 ? shownW + 8 : 0)
            visible: shownW > 0
        }

        Loader {
            id: bar
            active: win.layoutReady
            sourceComponent: win.classic ? pill : full
            width: win.classic ? Math.min(card.width - 28, 1040) : shell.width
            x: win.classic ? card.x + (card.width - width) / 2 : 0
            y: shell.height - (win.classic ? 76 + 26 : 80)
            Component { id: full; PlayerBar { app: win; onExpand: win.immersive = true } }
            Component { id: pill; PlayerPill { app: win; onExpand: win.immersive = true } }
        }

        Rectangle {
            property string shown: ""
            Connections { target: win; function onNoteChanged() { if (win.note !== "") toast.shown = win.note } }
            id: toast
            readonly property bool on: win.note !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            y: bar.y - height - 16 + (on || !Theme.motion ? 0 : 12)
            width: Math.min(toastT.implicitWidth + 40, 560, shell.width - 80); height: 44; radius: Theme.radiusPanel
            color: Theme.primary
            opacity: on ? 1 : 0; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.quick } }
            Behavior on y { NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
            Txt { id: toastT; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 40); text: toast.shown; elide: Text.ElideRight; color: Theme.fgPrimary; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold; Accessible.role: Accessible.AlertMessage; Accessible.name: text }
        }
    }

    // profile picker
    Loader { id: gateLoader; anchors.fill: parent; z: 50; active: win.gate; sourceComponent: Component { ProfileGate { app: win; Component.onCompleted: reset() } } }

    // immersive player
    Loader {
        id: imm
        anchors.fill: parent
        active: win.immActive
        asynchronous: true
        opacity: win.immFade
        // only while moving: a window-sized layer is costly
        layer.enabled: win.immReveal > 0 && win.immReveal < 1
        layer.effect: ShaderEffect {
            property variant source
            property size itemSize: Qt.size(width, height)
            property vector4d shape: { var p = win.shapeParams(win.revealShape); return Qt.vector4d(Math.min(p.x, 5 + 7), p.y, p.z, p.w) }
            property real reach: Math.max(0, win.revealReach) * Math.hypot(width, height) / 2 / (shape.w > 0.5 ? 1 : 1 - shape.y) + 2
            property real spin: win.revealSpin
            fragmentShader: "qrc:/shaders/shape_mask.frag.qsb"
        }
        sourceComponent: Component { ImmersivePlayer { app: win; onClose: win.immersive = false } }
    }
    readonly property bool popupOpen: songMenu.opened || sleepMenu.opened || addMenu.opened || playlistEditor.opened || dupPopup.opened || deletePopup.opened || plMenu.opened || importPopup.opened || creditsSheet.opened || keysSheet.opened || pluginMenu.opened || pluginAsk.opened || topBar.menuOpen || (side.item !== null && side.item.menuOpen === true) || (imm.item !== null && imm.item.popupOpen === true)
    readonly property bool typing: win.activeFocusItem !== null && win.activeFocusItem.hasOwnProperty("inputMethodHints")
    Shortcut { sequence: "Escape"; enabled: (win.immersive || win.nativeFull || win.page === "settings") && !win.gate && !win.popupOpen; onActivated: { if (win.nativeFull) win.toggleFull(); else if (win.immersive) win.immersive = false; else win.leaveSettings() } }
    Shortcut { sequence: "Ctrl+K"; enabled: !win.gate && !win.popupOpen; onActivated: { if (win.immersive) win.immersive = false; win.focusSearch() } }
    Shortcut { sequence: "Alt+Left"; enabled: !win.gate && !win.popupOpen && !win.immersive; onActivated: win.goBack() }
    Shortcut { sequence: "Alt+Right"; enabled: !win.gate && !win.popupOpen && !win.immersive; onActivated: win.goForward() }
    readonly property bool keysOn: !gate && !popupOpen && !typing
    Shortcut { sequence: "Ctrl+Right"; enabled: win.keysOn; onActivated: win.next() }
    Shortcut { sequence: "Ctrl+Left"; enabled: win.keysOn; onActivated: win.prev() }
    Shortcut { sequence: "Ctrl+Up"; enabled: win.keysOn; onActivated: win.volume = Math.min(1, win.volume + 0.05) }
    Shortcut { sequence: "Ctrl+Down"; enabled: win.keysOn; onActivated: win.volume = Math.max(0, win.volume - 0.05) }
    Shortcut { sequence: "Ctrl+S"; enabled: win.keysOn; onActivated: win.cycleShuffle() }
    Shortcut { sequence: "Ctrl+R"; enabled: win.keysOn; onActivated: win.repeat = (win.repeat + 1) % 3 }
    Shortcut { sequence: "Alt+Shift+B"; enabled: win.keysOn && win.cur !== null; onActivated: win.toggleLike(win.cur) }
    Shortcut { sequence: "Ctrl+N"; enabled: win.keysOn && !win.immersive; onActivated: win.openEditor(null) }
    Shortcut { sequence: "Ctrl+Q"; enabled: win.keysOn && !win.immersive; onActivated: win.setPanel(win.panel === "queue" ? "" : "queue") }
    Shortcut { sequence: "Ctrl+,"; enabled: win.keysOn && !win.immersive; onActivated: win.page = "settings" }
    Shortcut { sequences: ["Ctrl+/", "Shift+?"]; enabled: win.keysOn; onActivated: keysSheet.open() }
    Shortcut { sequence: "Ctrl+M"; enabled: !win.popupOpen; onActivated: win.openMini() }
    Shortcut { sequence: "F11"; onActivated: win.toggleFull() }
    Shortcut { sequence: "Left"; enabled: win.immersive && !win.typing && !win.popupOpen; onActivated: win.seek(Math.max(0, win.position - 10000)) }
    Shortcut { sequence: "Right"; enabled: win.immersive && !win.typing && !win.popupOpen; onActivated: win.seek(win.position + 10000) }
    Shortcut { sequence: "Up"; enabled: win.immersive && !win.typing && !win.popupOpen; onActivated: win.volume = Math.min(1, win.volume + 0.05) }
    Shortcut { sequence: "Down"; enabled: win.immersive && !win.typing && !win.popupOpen; onActivated: win.volume = Math.max(0, win.volume - 0.05) }
    Shortcut { sequence: "Space"; enabled: !win.typing && !win.popupOpen; onActivated: win.toggle() }

    // song actions
    PopMenu {
        id: songMenu
        property var track: null
        readonly property var s: track || ({id: "", title: "", artist: "", thumb: ""})
        readonly property bool online: s.id !== "" && s.id.indexOf("local:") !== 0
        // the playlist on screen, when the song is in it
        readonly property var pl: win.page === "playlist" && win.shownPlaylist !== null && !win.shownPlaylist.temp ? win.lib.playlists.filter(function(p) { return p.id === win.shownPlaylist.id && p.tracks.some(function(t) { return t.id === songMenu.s.id }) })[0] || null : null
        function act(f) { var t = track, p = pl; close(); f(t, p) }
        Item {
            width: parent.width; height: 60
            Cover { x: 8; y: 8; width: 40; height: 40; radius: 4; source: songMenu.s.thumb || "" }
            Txt { x: 60; y: 10; width: parent.width - 72; text: songMenu.s.title; elide: Text.ElideRight; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold }
            Txt { x: 60; y: 30; width: parent.width - 72; text: win.artistText(songMenu.s); elide: Text.ElideRight; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12 }
        }
        MenuLine {}
        MenuRow { icon: "playlist_add"; text: Tr.t("Add to playlist"); onClicked: songMenu.act(t => win.addTo(t)) }
        MenuRow { readonly property bool liked: win.isLiked(songMenu.s.id); on: liked; icon: liked ? Theme.heartFill : Theme.heart; text: liked ? Tr.t("Remove from Liked songs") : Tr.t("Save to Liked songs"); onClicked: songMenu.act(t => win.toggleLike(t)) }
        MenuRow { icon: "queue_play_next"; text: Tr.t("Play next"); onClicked: songMenu.act(t => win.playNext(t)) }
        MenuRow { icon: "queue_music"; text: Tr.t("Add to queue"); onClicked: songMenu.act(t => win.enqueue(t)) }
        MenuLine { visible: songMenu.pl !== null }
        MenuRow { visible: songMenu.pl !== null; readonly property bool hid: songMenu.pl !== null && win.isHidden(songMenu.pl.id, songMenu.s.id); icon: hid ? "visibility" : "remove_circle_outline"; text: hid ? Tr.t("Show in this playlist") : Tr.t("Hide in this playlist"); onClicked: songMenu.act((t, p) => win.toggleHide(p.id, t)) }
        MenuRow { visible: songMenu.pl !== null; icon: "delete"; text: Tr.t("Remove from this playlist"); onClicked: songMenu.act((t, p) => { backend.removeFromPlaylist(p.id, t.id); win.reload(); win.note = Tr.t("Removed") }) }
        MenuLine { visible: songMenu.online }
        MenuRow { visible: songMenu.online; icon: Theme.radio; text: Tr.t("Start radio"); onClicked: songMenu.act(t => win.startRadio(t)) }
        Repeater {
            model: songMenu.online ? win.artistsOf(songMenu.s).slice(0, 4) : []
            delegate: MenuRow { required property var modelData; required property int index; icon: "person"; text: win.artistsOf(songMenu.s).length === 1 ? Tr.t("Go to artist") : modelData.name; onClicked: { var a = modelData; songMenu.act(() => win.goToArtist(a)) } }
        }
        MenuRow { visible: songMenu.online && (songMenu.s.albumId || "") !== ""; icon: "album"; text: Tr.t("Go to album"); onClicked: songMenu.act(t => win.goToAlbum(t)) }
        MenuRow { visible: songMenu.online; icon: "info"; text: Tr.t("View credits"); onClicked: songMenu.act(t => win.openCredits(t)) }
        MenuLine { visible: songMenu.online }
        MenuRow { visible: songMenu.online; icon: "link"; text: Tr.t("Copy song link"); onClicked: songMenu.act(t => win.copyLink(t)) }
        MenuRow { visible: songMenu.online; icon: Theme.download; text: Tr.t("Download"); onClicked: songMenu.act(t => win.download([t])) }
        MenuLine {}
        MenuRow { icon: win.isDisliked(songMenu.s.id) ? "thumb_down" : "thumb_down_off_alt"; on: win.isDisliked(songMenu.s.id); text: on ? Tr.t("Remove dislike") : Tr.t("Don't recommend this song"); onClicked: songMenu.act(t => win.toggleDislike(t)) }
        MenuRow { icon: "block"; on: win.isExcluded(songMenu.s.id); text: on ? Tr.t("Include in taste profile") : Tr.t("Exclude from taste profile"); onClicked: songMenu.act(t => win.toggleExclude(t)) }
        MenuLine { visible: win.pluginSongCommands.length > 0 }
        Repeater {
            model: win.pluginSongCommands
            delegate: MenuRow { required property var modelData; icon: "extension"; text: modelData.title; trailing: modelData.name; onClicked: { var c = modelData; songMenu.act(t => backend.pluginCommand(c.plugin, c.id, JSON.stringify(t))) } }
        }
    }

    // who made it
    Sheet {
        id: creditsSheet
        width: 400
        contentItem: Column {
            spacing: 16
            Txt { width: parent.width; elide: Text.ElideRight; text: Tr.t("Credits"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 22; font.weight: Font.Bold }
            Column {
                width: parent.width; spacing: 2
                Txt { width: parent.width; elide: Text.ElideRight; text: win.creditsOf ? win.creditsOf.song.title : ""; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 16; font.weight: Font.DemiBold }
                Artists { width: parent.width; app: win; song: win.creditsOf ? win.creditsOf.song : null; font.pixelSize: 14 }
            }
            Repeater {
                model: win.creditsOf ? win.creditsOf.parts : []
                delegate: Column {
                    id: part
                    required property var modelData
                    width: parent.width; spacing: 2
                    Txt { text: part.modelData.title; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13 }
                    Txt { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 6; elide: Text.ElideRight; text: part.modelData.names.join(", "); color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15 }
                }
            }
            Txt { visible: win.creditsOf !== null && win.creditsOf.parts.length === 0; width: parent.width; wrapMode: Text.Wrap; text: win.creditsOf && win.creditsOf.busy ? Tr.t("Loading…") : Tr.t("YouTube Music has no credits for this song"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14 }
            PillButton { anchors.right: parent.right; text: Tr.t("Close"); onClicked: creditsSheet.close() }
        }
    }

    // shortcuts
    readonly property var shortcuts: [[Tr.t("Play or pause"), "Space"], [Tr.t("Next song"), "Ctrl+Right"], [Tr.t("Previous song"), "Ctrl+Left"], [Tr.t("Volume"), "Ctrl+Up / Down"], [Tr.t("Shuffle"), "Ctrl+S"], [Tr.t("Repeat"), "Ctrl+R"], [Tr.t("Like"), "Alt+Shift+B"], [Tr.t("Search"), "Ctrl+K"], [Tr.t("New Playlist"), "Ctrl+N"], [Tr.t("Queue"), "Ctrl+Q"], [Tr.t("Mini player"), "Ctrl+M"], [Tr.t("Full screen"), "F11"], [Tr.t("Settings"), "Ctrl+,"], [Tr.t("Back and forward"), "Alt+Left / Right"], [Tr.t("Anywhere in Windows"), "Ctrl+Alt+Shift+P, arrows, L"]]
    Sheet {
        id: keysSheet
        width: 480
        contentItem: Column {
            spacing: 16
            Txt { text: Tr.t("Keyboard shortcuts"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 22; font.weight: Font.Bold }
            KeyList { width: parent.width; rows: win.shortcuts }
            PillButton { anchors.right: parent.right; text: Tr.t("Close"); onClicked: keysSheet.close() }
        }
    }

    // plugin commands
    PopMenu {
        id: pluginMenu
        Repeater {
            model: win.pluginCommands
            delegate: MenuRow { required property var modelData; icon: "extension"; text: modelData.title; trailing: modelData.name; onClicked: { pluginMenu.close(); backend.pluginCommand(modelData.plugin, modelData.id, "") } }
        }
    }

    // approve a plugin
    Sheet {
        id: pluginAsk
        width: 460
        contentItem: Column {
            id: askCol
            readonly property var p: win.newPlugin || ({name: "", id: "", version: "", author: "", desc: "", permissions: [], replaces: null})
            spacing: 12
            Txt { width: parent.width; wrapMode: Text.Wrap; text: (askCol.p.replaces !== null ? Tr.t("Replace this plugin?") : Tr.t("Install this plugin?")); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 22; font.weight: Font.Bold }
            Column {
                width: parent.width; spacing: 2
                Txt { width: parent.width; elide: Text.ElideRight; text: askCol.p.name + " " + askCol.p.version; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 16; font.weight: Font.DemiBold }
                Txt { width: parent.width; elide: Text.ElideRight; text: askCol.p.id + (askCol.p.author ? " • " + askCol.p.author : ""); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12 }
                Txt { visible: text !== ""; width: parent.width; wrapMode: Text.Wrap; text: askCol.p.desc; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14 }
            }
            Txt { text: Tr.t("It will be able to:"); color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold }
            Repeater {
                model: askCol.p.permissions.length ? askCol.p.permissions : ["none"]
                delegate: Row {
                    id: perm
                    required property string modelData
                    spacing: 10
                    Txt { text: perm.modelData === "songs" ? "music_note" : perm.modelData === "control" ? "play_circle" : perm.modelData === "notify" ? "chat_bubble" : "check"; color: Theme.primary; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 20 }
                    Txt { anchors.verticalCenter: parent.verticalCenter; text: perm.modelData === "songs" ? Tr.t("See the songs you play") : perm.modelData === "control" ? Tr.t("Control playback and volume") : perm.modelData === "notify" ? Tr.t("Show messages") : Tr.t("Nothing: it asks for no permissions"); color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14 }
                }
            }
            Txt { width: parent.width; wrapMode: Text.Wrap; text: Tr.t("It cannot reach your files, the internet or other apps. The name and author above are what the file says; Cloudify has not checked them."); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13 }
            Row {
                layoutDirection: Qt.RightToLeft; width: parent.width; spacing: 8
                PillButton { text: askCol.p.replaces !== null ? Tr.t("Replace") : Tr.t("Install"); variant: "filled"; onClicked: win.installPlugin() }
                PillButton { text: Tr.t("Cancel"); variant: "text"; onClicked: pluginAsk.close() }
            }
        }
    }

    // sleep timer
    Sheet {
        id: sleepMenu
        padding: 12
        contentItem: Column {
            spacing: 2
            Txt { text: Tr.t("Sleep timer"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 18; font.weight: Font.Bold; leftPadding: 8; topPadding: 4; bottomPadding: win.sleepOn ? 0 : 8 }
            Txt { visible: win.sleepOn; text: win.sleepAtSongEnd ? Tr.t("Stops after this song") : Tr.t("Pauses in ") + win.fmt(win.sleepLeft); color: Theme.primary; font.family: Theme.bodyFont; font.pixelSize: 13; leftPadding: 8; bottomPadding: 8 }
            Repeater {
                model: [{t: Tr.t("15 minutes"), m: 15}, {t: Tr.t("30 minutes"), m: 30}, {t: Tr.t("45 minutes"), m: 45}, {t: Tr.t("1 hour"), m: 60}, {t: Tr.t("2 hours"), m: 120}]
                delegate: NavItem { required property var modelData; width: 300; icon: "bedtime"; text: modelData.t; onClicked: { win.setSleep(modelData.m); sleepMenu.close() } }
            }
            NavItem { width: 300; icon: "music_note"; text: Tr.t("End of this song"); onClicked: { win.sleepAfterSong(); sleepMenu.close() } }
            NavItem { visible: win.sleepOn; width: 300; icon: "close"; text: Tr.t("Turn off"); onClicked: { win.setSleep(0); sleepMenu.close() } }
        }
    }

    // add to playlist
    Sheet {
        id: addMenu
        property var track: null
        padding: 12
        contentItem: Column {
            spacing: 2
            Txt { text: Tr.t("Add to playlist"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 18; font.weight: Font.Bold; leftPadding: 8; bottomPadding: 8; topPadding: 4 }
            Txt { visible: win.lib.playlists.length === 0; text: Tr.t("Create a playlist first (＋ in the sidebar)"); color: Theme.fgVariant; font.family: Theme.bodyFont; leftPadding: 8; bottomPadding: 6 }
            ListView {
                width: 300; height: Math.min(contentHeight, Math.max(120, win.height - 260)); clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: win.lib.playlists
                delegate: NavItem {
                    required property var modelData
                    width: 300
                    icon: "library_music"; text: modelData.name; trailing: modelData.tracks.length
                    onClicked: { backend.addToPlaylist(modelData.id, JSON.stringify(addMenu.track)); win.reload(); win.note = Tr.t("Added to ") + modelData.name; addMenu.close() }
                }
            }
        }
    }

    // updates
    readonly property string version: backend.appVersion()
    property var update: ({available: false})
    property int updatePct: -1 // -1 idle, 0..100 downloading
    property string updateMsg: ""
    function checkUpdate(manual) { updateMsg = manual ? Tr.t("Checking…") : ""; backend.checkUpdate() }
    function installUpdate() { updatePct = 0; updateMsg = ""; backend.installUpdate() }
    Timer { running: !win.autotest && !win.playOnly && win.settings.autoUpdate === true; interval: 8000; onTriggered: win.checkUpdate(false) }
    // stats, Discord, media overlay
    property real listened: 0
    property var listenTrack: null
    Timer { running: win.playing; interval: 1000; repeat: true; onTriggered: win.listened += 1 }
    function logListen() {
        if (listenTrack && listened >= 20) backend.logPlay(JSON.stringify(listenTrack), Math.round(listened))
        listened = 0
    }
    function pushPresence() {
        if (autotest || playOnly) return
        var t = cur
        backend.overlayUpdate(t ? t.title : "", t ? t.artist : "", t ? t.thumb : "", playing)
        backend.discordUpdate(t ? t.title : "", t ? t.artist : "", position, duration, playing)
    }
    Timer { id: presenceT; interval: 500; onTriggered: win.pushPresence() }
    onPlayingChanged: { presenceT.restart(); if (settings.plugins === true) backend.pluginPlaying(playing) }
    Timer { running: !win.autotest && !win.playOnly; interval: 1500; onTriggered: backend.startMediaOverlay() }

    // offline mode
    property var cachedSet: ({})
    function refreshCached() { var l = JSON.parse(backend.cachedIds()), o = {}; for (var i = 0; i < l.length; i++) o[l[i]] = true; cachedSet = o }
    function canPlay(t) { return settings.offline !== true || (t && t.id && (t.id.indexOf("local:") === 0 || cachedSet[t.id] === true)) }
    Timer { running: win.settings.offline === true; interval: 15000; repeat: true; triggeredOnStart: true; onTriggered: win.refreshCached() }

    // because you listened to
    property var similarItems: []
    property string similarArtist: ""
    function loadSimilar() {
        if (settings.offline === true || recent.length === 0) return
        var t = recent[0]
        similarArtist = lead(t)
        backend.similar(t.id)
    }
    Timer { running: !win.autotest && !win.playOnly; interval: 4500; onTriggered: win.loadSimilar() }
    // [{name, id}]: the credited ones, then those only named in the title: "Song (feat. A & B)"
    function artistsOf(s) {
        function split(text) { return text.split(/,\s+(?!The )|\s+&\s+|\s+and\s+(?!The )/i).map(function(n) { return {name: n.trim(), id: ""} }).filter(function(a) { return a.name !== "" }) }
        // songs saved by old versions only have one line of text
        var l = s.artists && s.artists.length ? s.artists : (s.artist || "").split(/,\s+|\s+&\s+/).filter(function(n) { return n !== "" }).map(function(n) { return {name: n, id: ""} })
        var m = /[(\[](?:feat\.?|ft\.?|featuring|with)\s+([^)\]]{2,80})[)\]]/i.exec(s.title || "")
        if (!m || l.length === 0) return l
        var have = l.map(function(a) { return a.name.toLowerCase() }).join("|")
        return l.concat(split(m[1]).filter(function(a) { return have.indexOf(a.name.toLowerCase()) < 0 }))
    }
    function artistText(s) { return artistsOf(s).map(function(a) { return a.name }).join(", ") }
    function lead(s) { var l = artistsOf(s); return l.length ? l[0].name : "" }
    function goToArtist(a) {
        if (!a || !a.name) return
        immersive = false; note = Tr.t("Opening artist…")
        if (a.id) backend.artistPage(a.id, a.name, ""); else backend.openArtistNamed(a.name)
    }
    // artists
    property var artist: null
    property var suggestions: []
    property string suggestionsFor: ""
    function openArtist(a) { note = Tr.t("Opening artist…"); backend.artistPage(a.browseId, a.title, a.thumb) }

    // duplicates
    function dupKey(t) { return (t.title || "").toLowerCase().replace(/\(.*?\)|\[.*?\]/g, "").replace(/[^a-z0-9\u0600-\u06ff]+/g, " ").trim() + "|" + lead(t).toLowerCase() }
    // [{keep, extras: [places]}]
    function findDupes(tracks) {
        var out = [], byKey = {}
        for (var i = 0; i < tracks.length; i++) {
            var k = dupKey(tracks[i])
            if (byKey[k] === undefined) byKey[k] = {keep: tracks[i], extras: []}
            else byKey[k].extras.push(i)
        }
        for (var key in byKey) if (byKey[key].extras.length) out.push(byKey[key])
        return out
    }
    property var dupPlaylist: null
    property var dupGroups: []
    function openDupes(pl) { dupPlaylist = pl; dupGroups = findDupes(pl.tracks); dupPopup.open() }
    function removeDupes() {
        // by place: copies often share an id
        var places = []
        dupGroups.forEach(function(g) { places = places.concat(g.extras) })
        backend.removeAt(dupPlaylist.id, JSON.stringify(places))
        reload(); note = Tr.t("Removed duplicates"); dupPopup.close()
    }

    // songs and local files
    property var localTracks: []
    property bool scanning: false
    property bool localSeen: false
    function scanLocal() { scanning = true; backend.scanLocal() }
    function pickFolder() { fd.active = true; fd.item.pickFolder() }
    readonly property var allSongs: {
        if (page !== "songs") return []
        var seen = {}, out = []
        function add(t) { if (t && t.id && !seen[t.id]) { seen[t.id] = true; out.push(t) } }
        for (var i = 0; i < lib.liked.length; i++) add(lib.liked[i])
        for (var p = 0; p < lib.playlists.length; p++) for (var k = 0; k < lib.playlists[p].tracks.length; k++) add(lib.playlists[p].tracks[k])
        for (var r2 = 0; r2 < recent.length; r2++) add(recent[r2])
        return out
    }
    // playlist editor
    property string edId: ""
    property string edCover: "" // "" keep | "none" | "design:N" | an image path
    property var edPlaylist: null
    property string imageFor: "avatar"
    readonly property var designColors: [["#7c5cff", "#3a2a9e"], ["#ff6b9d", "#9e2a5c"], ["#ffb347", "#b3541e"], ["#3ddc97", "#1b7a57"], ["#4cc9f0", "#2a5fa8"], ["#c77dff", "#5a2a8a"]]
    function openEditor(pl) {
        edPlaylist = pl; edId = pl ? pl.id : ""; edCover = ""
        edName.text = pl ? pl.name : ""; edDesc.text = pl ? (pl.desc || "") : ""
        playlistEditor.open(); edName.forceActiveFocus()
    }
    function closeEditor() { playlistEditor.close() }
    function saveEditor() {
        var name = edName.text.trim()
        if (!name) { edName.forceActiveFocus(); return }
        var r = JSON.parse(backend.savePlaylist(edId, name, edDesc.text, edCover))
        if (!r.ok) { note = r.error; return }
        var creating = edId === ""
        reload(); closeEditor()
        if (creating) openPlaylist(r.playlist)
        else if (shownPlaylist && shownPlaylist.id === r.playlist.id) shownPlaylist = r.playlist
    }
    function pickCover() { imageFor = "cover"; pickImage() }
    Sheet {
        onOpened: edName.forceActiveFocus()
        id: playlistEditor
        width: 460
        contentItem: Column {
            spacing: 14
            Row {
                spacing: 12
                Rectangle {
                    width: 44; height: 44; radius: 22; color: Theme.primaryContainer
                    Txt { anchors.centerIn: parent; text: "queue_music"; color: Theme.fgPrimaryContainer; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 24 }
                }
                Txt { anchors.verticalCenter: parent.verticalCenter; text: win.edId === "" ? Tr.t("New Playlist") : Tr.t("Edit Playlist"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 24; font.weight: Font.Bold }
            }
            ListView {
                id: covers
                width: parent.width; height: 96
                orientation: ListView.Horizontal; spacing: 12; clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: 7
                delegate: Item {
                    id: tile
                    required property int index
                    readonly property bool picked: index === 0 ? (win.edCover !== "" && win.edCover.indexOf("design:") !== 0 && win.edCover !== "none") : win.edCover === "design:" + (index - 1)
                    width: 96; height: 96
                    scale: tma.pressed ? 0.96 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.quick } }
                    Rectangle {
                        anchors.fill: parent; radius: 12
                        color: Theme.container
                        gradient: tile.index > 0 ? designGrad : null
                        Gradient { id: designGrad; GradientStop { position: 0; color: tile.index > 0 ? win.designColors[tile.index - 1][0] : "#000" } GradientStop { position: 1; color: tile.index > 0 ? win.designColors[tile.index - 1][1] : "#000" } }
                        Column {
                            visible: tile.index === 0 && !tile.picked
                            anchors.centerIn: parent; spacing: 4
                            Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "add_photo_alternate"; color: Theme.fgVariant; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 26 }
                            Txt { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.t("Photo"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12 }
                        }
                        Cover { visible: tile.index === 0 && tile.picked; anchors.fill: parent; radius: 12; source: tile.index === 0 && tile.picked ? win.edCover : "" }
                        Txt { visible: tile.index > 0; anchors.centerIn: parent; text: edName.text.trim() ? edName.text.trim().charAt(0).toUpperCase() : "♪"; color: "#d9ffffff"; font.family: Theme.headFont; font.weight: Font.Bold; font.pixelSize: 44 }
                    }
                    Rectangle { anchors.fill: parent; radius: 12; color: "transparent"; border.width: 3; border.color: tile.picked ? Theme.primary : "transparent"; Behavior on border.color { ColorAnimation { duration: Theme.quick } } }
                    MouseArea { id: tma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (tile.index === 0) win.pickCover(); else win.edCover = "design:" + (tile.index - 1) } }
                }
            }
            TextField {
                id: edName
                width: parent.width; height: 48
                placeholderText: Tr.t("Name"); color: Theme.fg; placeholderTextColor: Theme.fgVariant
                font.family: Theme.bodyFont; font.pixelSize: 15; leftPadding: 18; maximumLength: 80
                background: Rectangle { radius: 24; color: Theme.container; border.width: edName.activeFocus ? 2 : 0; border.color: Theme.primary }
                onAccepted: win.saveEditor()
            }
            TextField {
                id: edDesc
                width: parent.width; height: 48
                placeholderText: Tr.t("Description (optional)"); color: Theme.fg; placeholderTextColor: Theme.fgVariant
                font.family: Theme.bodyFont; font.pixelSize: 15; leftPadding: 18; maximumLength: 300
                background: Rectangle { radius: 24; color: Theme.container; border.width: edDesc.activeFocus ? 2 : 0; border.color: Theme.primary }
                onAccepted: win.saveEditor()
            }
            Row {
                layoutDirection: Qt.RightToLeft; width: parent.width; spacing: 8
                PillButton { text: win.edId === "" ? Tr.t("Create") : Tr.t("Save"); variant: "filled"; enabled: edName.text.trim().length > 0; onClicked: win.saveEditor() }
                PillButton { text: Tr.t("Cancel"); variant: "text"; onClicked: playlistEditor.close() }
            }
        }
    }

    // duplicates
    Sheet {
        id: dupPopup
        width: 480
        contentItem: Column {
            spacing: 14
            Txt { text: win.dupGroups.length ? Tr.t("Duplicate songs") : Tr.t("No duplicates"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 22; font.weight: Font.Bold }
            Txt { width: parent.width; wrapMode: Text.Wrap; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14
                text: win.dupGroups.length ? Tr.t("These songs appear more than once in this playlist. The first copy stays.") : Tr.t("Every song in this playlist is there only once.") }
            ListView {
                visible: win.dupGroups.length > 0
                width: parent.width; height: Math.min(260, win.dupGroups.length * 52); clip: true
                model: win.dupGroups
                boundsBehavior: Flickable.StopAtBounds
                delegate: Item {
                    required property var modelData
                    width: ListView.view.width; height: 52
                    Rectangle { anchors.fill: parent; radius: 14; color: Theme.container }
                    Column { x: 14; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 100
                        Txt { width: parent.width; text: modelData.keep.title; elide: Text.ElideRight; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold }
                        Txt { width: parent.width; text: modelData.keep.artist; elide: Text.ElideRight; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12 } }
                    Txt { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: "+" + modelData.extras.length; color: Theme.primary; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.Bold }
                }
            }
            Row {
                layoutDirection: Qt.RightToLeft; width: parent.width; spacing: 8
                PillButton { visible: win.dupGroups.length > 0; text: Tr.t("Remove duplicates"); icon: "delete_sweep"; variant: "filled"; onClicked: win.removeDupes() }
                PillButton { text: win.dupGroups.length ? Tr.t("Cancel") : Tr.t("Close"); variant: "text"; onClicked: dupPopup.close() }
            }
        }
    }

    // delete a playlist
    property var delPlaylist: null
    function askDelete(pl) { delPlaylist = pl; deletePopup.open() }
    Sheet {
        id: deletePopup
        width: 400
        contentItem: Column {
            spacing: 14
            Rectangle { width: 48; height: 48; radius: 24; color: Theme.primaryContainer; Txt { anchors.centerIn: parent; text: "delete"; color: Theme.fgPrimaryContainer; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 26 } }
            Txt { width: parent.width; text: Tr.t("Delete") + " \u201c" + (win.delPlaylist ? win.delPlaylist.name : "") + "\u201d?"; color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 22; font.weight: Font.Bold; wrapMode: Text.Wrap }
            Txt { width: parent.width; text: Tr.t("This deletes the playlist from Cloudify. The songs themselves are not touched."); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14; wrapMode: Text.Wrap }
            Row {
                layoutDirection: Qt.RightToLeft; width: parent.width; spacing: 8
                PillButton {
                    text: Tr.t("Delete Playlist"); variant: "filled"
                    onClicked: {
                        backend.deletePlaylist(win.delPlaylist.id); win.reload()
                        if (win.shownPlaylist && win.shownPlaylist.id === win.delPlaylist.id) { win.shownPlaylist = null; win.page = "playlists" }
                        deletePopup.close(); win.note = Tr.t("Playlist deleted")
                    }
                }
                PillButton { text: Tr.t("Cancel"); variant: "text"; onClicked: deletePopup.close() }
            }
        }
    }

    // playlist menu
    property var menuPl: null
    function playlistMenuFor(pl, pos) { menuPl = pl; plMenu.popup(pos) }
    PopMenu {
        id: plMenu
        readonly property var pl: win.menuPl || ({id: "", name: "", tracks: []})
        function act(f) { var p = pl; close(); f(p) }
        Item {
            width: parent.width; height: 60
            PlaylistArt { x: 8; y: 8; width: 40; height: 40; radius: 4; pl: win.menuPl }
            Txt { x: 60; y: 10; width: parent.width - 72; text: plMenu.pl.name; elide: Text.ElideRight; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold }
            Txt { x: 60; y: 30; width: parent.width - 72; text: plMenu.pl.tracks.length + " " + (plMenu.pl.tracks.length === 1 ? Tr.t("song") : Tr.t("songs")); elide: Text.ElideRight; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12 }
        }
        MenuLine {}
        MenuRow { visible: plMenu.pl.tracks.length > 0; icon: Theme.play; text: Tr.t("Play"); onClicked: plMenu.act(p => win.playAll(p.tracks, "playlist:" + p.id)) }
        MenuRow { visible: plMenu.pl.tracks.length > 0; icon: "queue_music"; text: Tr.t("Add to queue"); onClicked: plMenu.act(p => win.enqueueAll(p.tracks)) }
        MenuRow { on: plMenu.pl.pinned === true; icon: "push_pin"; text: on ? Tr.t("Unpin Playlist") : Tr.t("Pin Playlist"); onClicked: plMenu.act(p => win.togglePin(p)) }
        MenuRow { icon: "edit"; text: Tr.t("Edit Playlist"); onClicked: plMenu.act(p => win.openEditor(p)) }
        MenuRow { visible: plMenu.pl.tracks.length > 0; icon: Theme.download; text: Tr.t("Download"); onClicked: plMenu.act(p => win.download(p.tracks)) }
        MenuLine {}
        MenuRow { icon: "ios_share"; text: Tr.t("Copy share code"); onClicked: plMenu.act(p => win.copyShareCode(p)) }
        MenuRow { icon: "save"; text: Tr.t("Save file"); onClicked: plMenu.act(p => win.saveShareFile(p)) }
        MenuLine {}
        MenuRow { icon: "delete"; text: Tr.t("Delete Playlist"); onClicked: plMenu.act(p => win.askDelete(p)) }
    }

    // import and Exportify
    Sheet {
        id: importPopup
        width: 520
        contentItem: Column {
            spacing: 12
            Txt { text: Tr.t("Import a playlist"); color: Theme.fg; font.family: Theme.headFont; font.pixelSize: 22; font.weight: Font.Bold }
            Txt { text: "Paste a share code, a YouTube or Spotify playlist link, or songs (one per line: Artist - Title). Or choose a CSV or a .cloud file."; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 14; wrapMode: Text.Wrap; width: parent.width }
            ScrollView {
                width: parent.width; height: 130
                TextArea {
                    id: importText
                    wrapMode: TextEdit.Wrap; color: Theme.fg; placeholderText: Tr.t("Paste here"); placeholderTextColor: Theme.fgVariant
                    font.family: Theme.bodyFont; font.pixelSize: 14; padding: 14
                    background: Rectangle { radius: 18; color: Theme.container; border.width: importText.activeFocus ? 2 : 0; border.color: Theme.primary }
                }
            }
            TextField {
                id: importName
                width: parent.width; height: 44
                placeholderText: Tr.t("Playlist name (optional)"); color: Theme.fg; placeholderTextColor: Theme.fgVariant
                font.family: Theme.bodyFont; font.pixelSize: 14; leftPadding: 18
                background: Rectangle { radius: 22; color: Theme.container; border.width: importName.activeFocus ? 2 : 0; border.color: Theme.primary }
            }
            Rectangle { visible: win.importFrac >= 0; width: parent.width; height: 6; radius: 3; color: Theme.secondaryContainer
                Rectangle { width: parent.width * Math.max(0, win.importFrac); height: parent.height; radius: 3; color: Theme.primary } }
            Item {
                width: parent.width; height: 48
                Row {
                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    PillButton { text: Tr.t("Choose file"); icon: "folder_open"; onClicked: win.pickImport() }
                    PillButton { text: Tr.t("Spotify"); icon: "graphic_eq"; onClicked: { importPopup.close(); backend.exportifyOpen(); win.note = Tr.t("Log in, then press Export All") } }
                }
                Row {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    PillButton { text: Tr.t("Cancel"); variant: "text"; onClicked: importPopup.close() }
                    PillButton {
                        implicitWidth: 120
                        text: win.importFrac >= 0 ? Tr.t("Importing…") : Tr.t("Import"); icon: "file_download"; variant: "filled"; enabled: win.importFrac < 0 && importText.text.trim().length > 0
                    onClicked: {
                        var t = importText.text.trim()
                        if (!t) return
                        if (t.indexOf("CLOUD-") >= 0) {
                            var r = JSON.parse(backend.importCode(t))
                            if (r.ok) { win.reload(); win.openPlaylist(r.playlist); importPopup.close(); win.note = Tr.t("Imported") } else win.note = r.error
                        } else if (/(youtube\.com|youtu\.be)\//i.test(t)) { importFrac = 0; backend.importLink(t.split(/\s+/)[0], importName.text) }
                        else if (/spotify\.com\//i.test(t) && t.indexOf("\n") < 0) { importFrac = 0; backend.importSpotify(t.split(/\s+/)[0], importName.text) }
                        else backend.importText(t, importName.text)
                    }
                    }
                }
            }
        }
    }

    function copyShareCode(pl) { copyText(backend.exportCode(pl.id), Tr.t("Share code copied")) }
    function search(q) { backend.search(q) }

    // `--autotest [--shots=prefix]`: search, play, take pictures, quit
    property var testLiked: []
    readonly property bool autotest: Qt.application.arguments.indexOf("--autotest") >= 0
    // `--play`: play the first hit and keep running
    readonly property bool fsTest: Qt.application.arguments.indexOf("--fstest") >= 0
    // `--fstest [--max]`: full screen and back, from a normal or a maximized window
    function fsNote(what) { console.log("FSTEST " + what + " full=" + nativeFull + " immersive=" + immersive + " max=" + (visibility === Window.Maximized) + " at=" + x + "," + y + " size=" + width + "x" + height + " screen=" + screen.width + "x" + screen.height) }
    Timer { running: win.fsTest; interval: 4000; onTriggered: { if (Qt.application.arguments.indexOf("--max") >= 0) win.showMaximized(); fs1.start() } }
    Timer { id: fs1; interval: 1500; onTriggered: { win.fsNote("before"); win.toggleFull(); fs2.start() } }
    Timer { id: fs2; interval: 4000; onTriggered: { win.fsNote("in"); win.toggleFull(); fs3.start() } }
    Timer { id: fs3; interval: 2500; onTriggered: { win.fsNote("out"); win.toggleFull(); fs4.start() } }
    Timer { id: fs4; interval: 2500; onTriggered: { win.fsNote("again"); win.toggleFull(); win.showNormal(); fs5.start() } }
    Timer { id: fs5; interval: 1500; onTriggered: { win.fsNote("normal"); win.page = "settings"; Qt.callLater(function() { win.leaveSettings(); console.log("FSTEST settings left=" + (win.page === "home")) }) } }
    readonly property bool playOnly: Qt.application.arguments.indexOf("--play") >= 0
    Timer { running: playOnly; interval: 800; onTriggered: backend.search("daft punk get lucky") }
    Connections {
        target: backend
        enabled: playOnly
        function onSearched(json) { var r = JSON.parse(json); if (r.ok && r.items.length) win.playList(r.items, 0) }
    }
    readonly property string shots: { var a = Qt.application.arguments; for (var i = 0; i < a.length; i++) if (a[i].indexOf("--shots=") === 0) return a[i].substring(8); return "" }
    function shot(name) { if (shots) ((name.indexOf("immersive") === 0 || name === "reveal") ? imm : shell).grabToImage(function(r) { r.saveToFile(shots + name + ".png") })
        if (shots && !immersive) topBar.grabToImage(function(r) { r.saveToFile(shots + name + "_top.png") }) }
    // `--autotest --tour`: only pictures, of every immersive look, settings section and menu
    readonly property bool touring: Qt.application.arguments.indexOf("--tour") >= 0
    property int tourAt: -1
    property string testId: ""
    readonly property var tour: !touring ? [] : [
        // moving through the queue: past its end, back, and into what played before
        ["f1", function() { testId = cur.id; testLiked = queue.slice(1, 2); playList([cur], 0); next() }], ["f2", function() {}], ["f3", function() {}],
        ["f4", function() { console.log("AUTOTEST next past the end moved=" + (cur.id !== testId) + " queue=" + queue.length + " doubles=" + (queue.length - queue.map(dupKey).filter(function(k, i, l) { return l.indexOf(k) === i }).length)); seek(0); prev() }],
        ["f5", function() { console.log("AUTOTEST previous back=" + (cur.id === testId)); playList(testLiked, 0) }],
        ["f6", function() { prev(); console.log("AUTOTEST previous across lists=" + (cur.id === testId))
            // a song from the middle of another list, one more, then all the way back and forward again
            next(); var b = cur.id
            var other = ["t1", "t2", "t3", "t4", "t5"].map(function(k) { return Object.assign({}, cur, {id: k, title: k}) }), seen = []
            playList(other, 2); next(); prev(); seen.push(cur.id); prev(); seen.push(cur.id); prev(); seen.push(cur.id)
            next(); seen.push(cur.id); next(); seen.push(cur.id); next(); seen.push(cur.id)
            console.log("AUTOTEST back and forward=" + (seen.join() === ["t3", b, testId, b, "t3", "t4"].join()) + " " + seen.join())
            playNext(other[0]); prev(); playNext(other[4]); next(); console.log("AUTOTEST play next after going back=" + (cur.id === "t5"))
            while (cur.id !== testId && past.length) prev() }],
        ["f7", function() {}], ["f8", function() { console.log("AUTOTEST fast skipping playing=" + playing + " loading=" + loading + " artists=" + artistsOf(cur).map(function(a) { return a.name + ":" + a.id }).join(" ") + " album=" + cur.album) ; goToAlbum(cur) }],
        ["f9", function() {}], ["albumpage", function() { console.log("AUTOTEST album page=" + page + " tracks=" + (shownPlaylist ? shownPlaylist.tracks.length : 0)) }],
        ["home", function() { page = "home" }], ["menu", function() { songMenuFor(cur, {x: win.width - 40, y: win.height - 60}) }], ["credits", function() { songMenu.close(); openCredits(cur) }]]
        .concat([["center", function() { creditsSheet.close(); setPanel("now"); immersive = true }]])
        .concat(["circle", "rounded", "wavy"].map(function(s) { return ["shape_" + s, function() { saveUi("immShape", s) }] }))
        .concat(["line", "dots", "off", "bars"].map(function(s) { return ["bars_" + s, function() { saveUi("immBars", s) }] }))
        .concat(["cover", "aurora", "duotone", "sunset", "ink", "paper", "vinyl", "liquid"].map(function(s) { return ["theme_" + s, function() { saveUi("immTheme", s) }] }))
        .concat(["split", "lyrics", "poster", "center"].map(function(s) { return ["layout_" + s, function() { saveUi("immLayout", s) }] }))
        .concat([["look", function() { imm.item.swapPanel("look") }], ["artistpage", function() { goToArtist(artistsOf(cur)[0]) }], ["artistpage2", function() {}]])
        .concat(["profile", "look", "immersive", "playback", "library", "accounts", "plugins", "system", "keys", "about"].map(function(s) { return ["set_" + s, function() { page = "settings"; settingsL.item.section = s }] }))
    Timer { id: tourT; interval: 1500; repeat: true; onTriggered: {
        if (tourAt >= 0) { win.shot((immersive ? "immersive_" : "") + tour[tourAt][0]) }
        tourNext.start() } }
    Timer { id: tourNext; interval: 400; onTriggered: { if (++tourAt >= tour.length) Qt.quit(); else tour[tourAt][1]() } }
    Timer { running: autotest && touring; interval: 9000; onTriggered: tourT.start() }
    Timer { running: autotest && pluginArg === ""; interval: 600; onTriggered: { backend.search("daft punk get lucky"); var pa = Qt.application.arguments.filter(function(a) { return a.indexOf("--palette=") === 0 })[0]; if (pa) backend.palette(pa.substring(10)) } }
    Timer { id: t1; interval: 9000; onTriggered: { if (win.touring) return; win.shot("home"); t2.start() } }
    Timer { id: t2; interval: 1200; onTriggered: { win.page = "search"; searchView.run("drake"); t3.interval = 5000; t3.start() } }
    Timer { id: t3; interval: 900; onTriggered: { win.shot("search"); win.immersive = true; revealShot.start(); t4.start() } }
    Timer { id: revealShot; interval: 330; onTriggered: { console.log("AUTOTEST reveal=" + win.immReveal + " reach=" + win.revealReach + " anim=" + openMotion.running); win.shot("reveal") } }
    Timer { id: t4; interval: 1500; onTriggered: { win.shot("immersive"); if (imm.item) imm.item.swapPanel("lyrics"); p1.start() } }
    Timer { id: p1; interval: 1500; onTriggered: { win.shot("immersive_lyrics"); if (imm.item) imm.item.swapPanel("queue"); p2.start() } }
    Timer { id: p2; interval: 1300; onTriggered: { win.shot("immersive_queue"); var b = win.bands.map(function(x) { return Math.round(x * 255) }); console.log("AUTOTEST bands=" + b.length + " sample=" + b.slice(0, 12).join(" ") + " max=" + Math.max.apply(null, b.map(Number))); p2b.start() } }
    Timer { id: p2b; interval: 600; onTriggered: { if (imm.item) imm.item.swapPanel("sound"); win.setEq(win.eqPresets[19].g); p3.start() } }
    Timer { id: p3; interval: 1300; onTriggered: { console.log("AUTOTEST eq name=" + win.eqName + " gains=" + win.eqGains.join(",")); win.shot("immersive_sound"); p3b.start() } }
    Timer { id: p3b; interval: 600; onTriggered: { win.setEq([0, 0, 0, 0, 0, 0]); if (imm.item) imm.item.swapPanel(""); t5.start() } }
    Timer { id: updTest; running: win.autotest; interval: 3000; onTriggered: win.checkUpdate(true) }
    Timer { id: t5; interval: 800; onTriggered: { win.download([win.cur]); win.pinSetup(); t6.start() } }
    function pinSetup() {
        var cr = JSON.parse(backend.savePlaylist("", "Road Trip", "Songs for long drives with the windows down", "design:2")); reload()
        var pl = lib.playlists.filter(function(p) { return p.name === "Road Trip" })[0]
        if (!pl) return
        backend.savePlaylist("", "Late Night", "", ""); reload()
        for (var i = 0; i < 3 && i < queue.length; i++) backend.addToPlaylist(pl.id, JSON.stringify(queue[i]))
        backend.togglePin(pl.id); reload()
        var q0 = queue[0], q1 = queue[1], q2 = queue[2]
        toggleExclude(q0); toggleHide(pl.id, q1); toggleDislike(q2)
        var pl2 = lib.playlists.filter(function(p) { return p.id === pl.id })[0]
        console.log("AUTOTEST flags disliked=" + (lib.disliked || []).length + " excluded=" + (lib.excluded || []).length + " hidden=" + (pl2.hidden || []).length + " isDisliked=" + isDisliked(q2.id) + " isHidden=" + isHidden(pl.id, q1.id))
        toggleExclude(q0); toggleHide(pl.id, q1); toggleDislike(q2)
        console.log("AUTOTEST flags undone disliked=" + (lib.disliked || []).length + " excluded=" + (lib.excluded || []).length)
        immersive = false; page = "home"; setPanel("queue"); homeShot.start()
    }
    Timer { id: homeShot; interval: 1800; onTriggered: { win.shot("home2"); win.page = "playlists"; gridShot.start() } }
    Timer { id: gridShot; interval: 1200; onTriggered: { win.shot("grid"); win.setPanel("now"); gridNav.start() } }
    Timer { id: gridNav; interval: 500; onTriggered: { win.openPlaylist(win.lib.playlists.filter(function(p) { return p.name === "Road Trip" })[0]); plShot.start() } }
    Timer { id: plShot; interval: 1500; onTriggered: { win.shot("playlist"); var o = win.shownPlaylist.tracks.length; tracksPage.drag(0, 150); console.log("AUTOTEST dragged first to third=" + (win.lib.playlists.filter(function(p) { return p.id === win.shownPlaylist.id })[0].tracks[2].id === win.shownPlaylist.tracks[0].id) + " of " + o); win.openEditor(win.shownPlaylist); edShot.start() } }
    Timer { id: edShot; interval: 700; onTriggered: { win.shot("editor"); win.closeEditor(); win.page = "local"; localShot.start() } }
    Timer { id: localShot; interval: 3500; onTriggered: { win.shot("local"); console.log("AUTOTEST local at top=" + tracksPage.atTop); console.log("AUTOTEST local tracks=" + win.localTracks.length + " first=" + (win.localTracks.length ? win.localTracks[0].title + " / " + win.localTracks[0].artist : "")); songsGo.start() } }
    // pictures are taken a frame later, so wait before changing page
    Timer { id: songsGo; interval: 300; onTriggered: { win.page = "songs"; songsShot.start() } }
    Timer { id: songsShot; interval: 900; onTriggered: { win.shot("songs"); console.log("AUTOTEST songs at top=" + tracksPage.atTop); songsScroll.start(); if (win.cur) { win.listenTrack = win.cur; backend.logPlay(JSON.stringify(win.cur), 240); if (win.queue.length > 1) backend.logPlay(JSON.stringify(win.queue[1]), 130) } statsGo.start() } }
    Timer { id: narrowGo; interval: 300; onTriggered: { win.width = win.minimumWidth; win.height = win.minimumHeight; win.page = "home"; narrowShot.start() } }
    Timer { id: narrowShot; interval: 900; onTriggered: win.shot("narrow") }
    Timer { id: songsScroll; interval: 300; onTriggered: { tracksPage.scrollDown(400); songsShot2.start() } }
    Timer { id: songsShot2; interval: 350; onTriggered: win.shot("songs_down") }
    Timer { id: statsGo; interval: 1000; onTriggered: { win.page = "stats"; statsShot.start() } }
    Timer { id: statsShot; interval: 1200; onTriggered: { win.shot("stats"); if (win.found && win.found.artists.length) win.openArtist(win.found.artists[0]); artistShot.start() } }
    Timer { id: artistShot; interval: 4500; onTriggered: { win.page = "artist"; artistShot2.start(); console.log("AUTOTEST artist page=" + win.page + " songs=" + (win.artist ? win.artist.songs.length : -1) + " albums=" + (win.artist ? win.artist.albums.length : -1) + " name=" + (win.artist ? win.artist.name : "")) } }
    Timer { id: artistShot2; interval: 700; onTriggered: { win.shot("artist"); narrowGo.start(); artistShot3.start() } }
    Timer { id: artistShot3; interval: 500; onTriggered: { win.page = "playlists"; win.openImport(); impShot.start() } }
    Timer { id: impShot; interval: 900; onTriggered: { if (win.shots) importPopup.contentItem.parent.grabToImage(function(r) { r.saveToFile(win.shots + "import.png") }); impClose.start() } }
    Timer { id: impClose; interval: 500; onTriggered: { win.closeImport(); win.page = "home" } }
    Timer {
        id: t6; interval: 7000
        onTriggered: {
            var c = JSON.parse(backend.createProfile("Test", "#ffffff", "1234"))
            var id = c.profiles[c.profiles.length - 1].id
            console.log("AUTOTEST profile created=" + c.ok + " count=" + c.profiles.length + " locked=" + c.profiles[c.profiles.length - 1].locked)
            console.log("AUTOTEST wrongPin=" + backend.selectProfile(id, "0000") + " rightPin=" + backend.selectProfile(id, "1234"))
            console.log("AUTOTEST deleteWrong=" + JSON.parse(backend.deleteProfile(id, "0000")).ok + " deleteRight=" + JSON.parse(backend.deleteProfile(id, "1234")).ok)
            backend.selectProfile(win.profile.id, "")
            backend.radio(win.cur.id)
            t7.start()
        }
    }
    Timer {
        id: t7; interval: 5000
        onTriggered: {
            console.log("AUTOTEST queue=" + queue.length + " note=Tr.t(" + note + ") pos=" + position + " state=" + playing + " seed=" + Theme.seed + " settings=" + JSON.stringify(settings))
            var q0 = queue.length, t0 = queue[qi + 2]
            playNext({id: "zzz1", title: Tr.t("NextTest"), artist: "a", dur: 1, thumb: ""}); enqueue({id: "zzz2", title: Tr.t("EndTest"), artist: "a", dur: 1, thumb: ""})
            console.log("AUTOTEST queue add: len " + q0 + "->" + queue.length + " next=" + queue[qi + 1].id + " last=" + queue[queue.length - 1].id)
            removeFromQueue(qi + 1); console.log("AUTOTEST queue remove: len=" + queue.length + " next=" + (queue[qi + 1].id !== "zzz1"))
            setSleep(15); console.log("AUTOTEST sleep on=" + sleepOn + " left=" + sleepLeft); setSleep(0); console.log("AUTOTEST sleep off=" + !sleepOn)
            var ids = function(l) { return l.map(function(x) { return x.id }) }, before = ids(queue).join(), c0 = cur.id
            shuffle = true; console.log("AUTOTEST shuffle same=" + (ids(queue).sort().join() === before.split(",").sort().join()) + " cur=" + (cur.id === c0 && qi === 0) + " mixed=" + (ids(queue).join() !== before))
            shuffle = false; console.log("AUTOTEST shuffle off restored=" + (ids(queue).join() === before && cur.id === c0))
            win.repeat = 2; console.log("AUTOTEST repeat one auto=" + (pickNext(true) === -1) + " manual=" + (pickNext(false) >= 0)); win.repeat = 0
            sleepAfterSong(); console.log("AUTOTEST sleep at end holds next=" + (nextQi === -1)); sleepAtSongEnd = false; console.log("AUTOTEST sleep cleared next=" + (nextQi >= 0))
            var dp = JSON.parse(backend.importCode(backend.exportCode(lib.playlists[0].id))).playlist
            backend.addToPlaylist(dp.id, JSON.stringify(queue[4])); reload()
            var find = function() { return lib.playlists.filter(function(p) { return p.id === dp.id })[0] }, had = ids(find().tracks).join()
            dupPlaylist = {id: dp.id}; dupGroups = [{keep: queue[4], extras: [0]}]; removeDupes()
            console.log("AUTOTEST remove by place=" + (ids(find().tracks).join() === had.split(",").slice(1).join())); backend.deletePlaylist(dp.id); reload()
            var p0 = page; page = "stats"; navNote(); page = "liked"; navNote(); goBack(); var p1 = page; goForward(); console.log("AUTOTEST nav back=" + (p1 === "stats") + " forward=" + (page === "liked")); page = p0
            console.log("AUTOTEST window fits=" + fits({x: x, y: y, w: width, h: height}) + " offscreen=" + fits({x: 99999, y: 0, w: 1000, h: 700}) + " broken=" + fits({}))
            var l0 = settings.layout; saveUi("layout", classic ? "spotify" : "cloudify"); var lOk = side.item !== null && bar.item !== null && classic === (l0 !== "cloudify")
            saveUi("layout", l0); console.log("AUTOTEST layout switch=" + (lOk && side.item !== null && bar.item !== null && settings.layout === l0))
            console.log("AUTOTEST recent=" + recent.length + " first=" + (recent.length ? recent[0].title : ""))
            testLiked = []; for (var li = 0; li < 4 && li < queue.length; li++) if (!isLiked(queue[li].id)) { testLiked.push(queue[li]); toggleLike(queue[li]) }
            remix(true)
            if (shots !== "") backend.exportifyOpen()
            setSetting("quality", "low"); console.log("AUTOTEST quality=" + settings.quality); setSetting("quality", "high")
            setSetting("cacheLimitMB", 1); console.log("AUTOTEST limitClamped=" + settings.cacheLimitMB); setSetting("cacheLimitMB", 2048)
            console.log("AUTOTEST cache=" + backend.cacheInfo())
            backend.importLink("https://www.youtube.com/playlist?list=PLFgquLnL59alCl_2TQvOiD5Vgm1hCaGSI", "Link test")
            backend.checkEngine(true)
            setSetting("crossfade", 3); seek(Math.max(0, duration - 8000)); console.log("AUTOTEST xfade armed dur=" + duration + " qi=" + qi + " next=" + nextQi)
            setSetting("themeId", "tokyonight"); themeBack.start()
            backend.importSpotify("https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M", "Spotify test")
            win.immersive = false; win.page = "settings"; settingsShot.start()
                        t8.start()
        }
    }
    Timer { id: themeBack; interval: 2500; onTriggered: win.setSetting("themeId", "") }
    // plugins, songs to add, new releases, mini player
    readonly property string pluginArg: { var a = Qt.application.arguments; for (var i = 0; i < a.length; i++) if (a[i].indexOf("--plugin=") === 0) return a[i].substring(9); return "" }
    // `--autotest --plugin=file.zip` tests only these
    Timer { running: win.autotest && win.pluginArg !== ""; interval: 1500; onTriggered: { win.loadReleases(true); backend.startMediaOverlay(); n1.start() } }
    Timer { id: n1; interval: 3000; onTriggered: {
        win.setSetting("plugins", true); backend.pluginsReload(); win.offerPlugin(win.pluginArg)
        console.log("AUTOTEST plugin asks=" + (win.newPlugin ? win.newPlugin.permissions.join() : win.note)); n2.start() } }
    Timer { id: n2; interval: 600; onTriggered: { if (win.shots) pluginAsk.contentItem.parent.grabToImage(function(r) { r.saveToFile(win.shots + "plugin_ask.png") }); n3.start() } }
    Timer { id: n3; interval: 400; onTriggered: {
        win.installPlugin(); console.log("AUTOTEST plugin commands=" + win.pluginCommands.length + " song=" + win.pluginSongCommands.length)
        backend.pluginCommand("skip-live", "toggle", ""); backend.pluginCommand("skip-live", "check", JSON.stringify({id: "abcdefghijk", title: "X (Live)", artist: "a", dur: 9})); n4.start() } }
    Timer { id: n4; interval: 700; onTriggered: { win.shot("plugin_note"); win.openPluginMenu(Qt.point(win.width - 200, 40)); n4b.start() } }
    Timer { id: n4b; interval: 500; onTriggered: {
        console.log("AUTOTEST plugin menu=" + pluginMenu.opened + " at=" + pluginMenu.x + "," + pluginMenu.y + " size=" + pluginMenu.width + "x" + pluginMenu.height + " win=" + win.width)
        if (win.shots) pluginMenu.contentItem.parent.grabToImage(function(r) { r.saveToFile(win.shots + "plugin_menu.png") }); n4c.start() } }
    Timer { id: n4c; interval: 300; onTriggered: { pluginMenu.close(); win.page = "settings"; n5.start() } }
    Timer { id: n5; interval: 700; onTriggered: { if (settingsL.item) settingsL.item.showPlugins(); n6.start() } }
    Timer { id: n6; interval: 400; onTriggered: { win.shot("plugins"); n7.start() } }
    Timer { id: n7; interval: 400; onTriggered: {
        backend.pluginRemove("skip-live"); win.refreshPlugins(); console.log("AUTOTEST plugin removed=" + (win.plugins.length === 0)); win.setSetting("plugins", false)
        win.page = "releases"; n8.start() } }
    Timer { id: n8; interval: 9000; onTriggered: { win.shot("releases"); n9.start() } }
    Timer { id: n9; interval: 400; onTriggered: {
        var p = JSON.parse(backend.savePlaylist("", "Add test", "", "")).playlist; win.reload(); win.openPlaylist(p); n10.start() } }
    Timer { id: n10; interval: 400; onTriggered: { win.searchToAdd("kendrick lamar luther"); n11.start() } }
    Timer { id: n11; interval: 3500; onTriggered: {
        var id = win.shownPlaylist.id, count = function() { return win.lib.playlists.filter(function(p) { return p.id === id })[0].tracks.length }
        console.log("AUTOTEST add found=" + win.addFound.length); if (win.addFound.length > 1) win.addFoundTo(win.shownPlaylist, win.addFound[1]); console.log("AUTOTEST add songs=" + count()); win.playList([win.addFound[1]], 0, ""); tracksPage.toEnd(); n12.start() } }
    Timer { id: n12; interval: 2500; onTriggered: { win.shot("addsongs"); n13.start() } }
    Timer { id: n13; interval: 400; onTriggered: { backend.deletePlaylist(win.shownPlaylist.id); win.page = "home"; win.reload(); win.openMini(); n14.start() } }
    Timer { id: n14; interval: 1200; onTriggered: {
        var m = miniL.item; console.log("AUTOTEST mini open=" + (m !== null && m.visible) + " main=" + (win.visibility === Window.Minimized) + " at=" + (m ? m.x + "," + m.y : ""))
        if (m && win.shots) m.content.grabToImage(function(r) { r.saveToFile(win.shots + "mini.png") }); n15.start() } }
    Timer { id: n15; interval: 700; onTriggered: { win.showWindow(); n16.start() } }
    Timer { id: n16; interval: 700; onTriggered: { console.log("AUTOTEST mini closed=" + (!win.mini && miniL.item === null) + " main back=" + (win.visibility === Window.Windowed)); Qt.quit() } }
    Timer { id: settingsShot; interval: 1500; onTriggered: win.shot("settings") }
    Timer {
        id: t8; interval: 30000
        onTriggered: {
            reload()
            lib.playlists.filter(function(p) { return p.name === "Road Trip" || p.name === "Late Night" }).forEach(function(p) { backend.deletePlaylist(p.id) }); reload()
            var pls = lib.playlists.filter(function(p) { return p.name === "Link test" })
            console.log("AUTOTEST link playlists=" + pls.length + " tracks=" + (pls.length ? pls[0].tracks.length : 0) + " first=" + (pls.length ? pls[0].tracks[0].title + " / " + pls[0].tracks[0].artist + " / " + pls[0].tracks[0].thumb : ""))
            if (pls.length) backend.deletePlaylist(pls[0].id)
            var sp = lib.playlists.filter(function(p) { return p.name === "Spotify test" || p.name.indexOf("Top") >= 0 })
            console.log("AUTOTEST spotify playlists=" + sp.length + " tracks=" + (sp.length ? sp[0].tracks.length : 0) + " name=" + (sp.length ? sp[0].name : "") + " first=" + (sp.length ? sp[0].tracks[0].title + " / " + sp[0].tracks[0].artist : "") + " note=" + note)
            for (var k = 0; k < sp.length; k++) backend.deletePlaylist(sp[k].id)
            console.log("AUTOTEST xfade result qi=" + qi + " pos=" + position + " cur=" + (cur ? cur.title : ""))
            console.log("AUTOTEST afterSeek pos=" + position + " dur=" + duration + " playing=" + playing)
            console.log("AUTOTEST engine=" + JSON.stringify(engine) + " seed=" + Theme.seed + " cur=" + (cur ? cur.thumb : ""))
            for (var ui = 0; ui < testLiked.length; ui++) if (isLiked(testLiked[ui].id)) toggleLike(testLiked[ui])
            Qt.quit()
        }
    }
    Connections {
        target: backend
        enabled: autotest
        function onMixesReady(json) { var r = JSON.parse(json); console.log("AUTOTEST mixes ok=" + r.ok + (r.ok ? " n=" + r.mixes.length + " sizes=" + r.mixes.map(function(m) { return m.tracks.length }).join(",") + " first=" + r.mixes[0].name + " / " + r.mixes[0].desc : " err=" + r.error)) }
        function onSearched(json) { var r = JSON.parse(json); if (r.q === win.addQuery) return; console.log("AUTOTEST results=" + r.items.length); win.playList(r.items, 0); t1.start() }
    }
}
