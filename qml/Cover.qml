import QtQuick

// Swiftify's rounded_image.frag.
Item {
    id: r
    property string source: ""
    property real radius: 16
    property real waviness: 0 // px; 0 = plain rounded
    property real ringWaves: 0 // >0: wavy circle
    property real ringAmplitude: 0
    property color ringColor: Theme.primary
    property real spin: 0
    readonly property bool ready: img.status === Image.Ready
    // thumbnails come in any size: only as many pixels as are drawn, in steps, so resizing does not load again and again
    readonly property bool wide: source.indexOf("i.ytimg.com") >= 0 // only the middle square is shown
    readonly property int px: {
        var n = Math.max(width, height, 1) * Screen.devicePixelRatio, step = n <= 128 ? 64 : n <= 512 ? 128 : 256
        return Math.min(1024, Math.ceil(n / step) * step)
    }
    // no plain http, and no file on a network path: Windows would log in to that server
    function sharp(u) {
        if (!/^(https:\/\/|file:\/\/\/[A-Za-z]:\/)/.test(u)) return ""
        if (u.indexOf("googleusercontent.com") >= 0 || u.indexOf("ggpht.com") >= 0)
            return u.replace(/=w\d+-h\d+/, "=w" + px + "-h" + px).replace(/=s\d+/, "=s" + px)
        if (u.indexOf("i.ytimg.com") >= 0) return u.replace(/\/(default|mqdefault)\.jpg/, "/hqdefault.jpg")
        return u
    }

    Image {
        id: img
        visible: false
        source: r.sharp(r.source)
        sourceSize: Qt.size(r.wide ? Math.ceil(r.px * 1.78) : r.px, r.wide ? Math.ceil(r.px * 1.34) : r.px)
        asynchronous: true
        cache: true
    }
    Rectangle { anchors.fill: parent; radius: r.radius; color: Theme.containerHigh; visible: !r.ready }
    Loader { active: r.source === "" && r.height >= 32; anchors.centerIn: parent; sourceComponent: Component { Txt { text: "music_note"; color: Theme.fgVariant; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: Math.round(Math.min(r.height * 0.5, 96)) } } }
    ShaderEffect {
        anchors.fill: parent
        visible: r.ready
        opacity: r.ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
        property var source: img
        property size itemSize: Qt.size(width, height)
        property real radius: r.radius
        property real borderWidth: 0
        property color borderColor: "transparent"
        property size uvScale: r.wide ? Qt.size(0.5625, 0.75) : Qt.size(1, 1)
        property size uvOffset: r.wide ? Qt.size(0.21875, 0.125) : Qt.size(0, 0)
        property real waviness: r.waviness
        property real wavelength: 14
        property real phase: r.spin
        property real ringWaves: r.ringWaves
        property real ringAmplitude: r.ringAmplitude
        property real ringThickness: 0
        property real ringPhase: r.spin
        property color ringColor: r.ringColor
        property real reveal: 1
        fragmentShader: "qrc:/shaders/rounded_image.frag.qsb"
    }
}
