import QtQuick

// The cover, and the song's spectrum along its edge in the cover's own colours.
Item {
    id: r
    required property var app
    property string shape: "wavy" // wavy | circle | rounded | record
    property string bars: "bars" // bars | line | dots | off
    property bool light: false // on a light backdrop
    readonly property real d: bars === "off" ? height * 0.94 : height * 0.7
    readonly property int waves: 12
    readonly property real amp: shape === "wavy" ? Math.max(1.5, d * 0.017) : 0
    readonly property real corner: d * 0.08
    readonly property int n: bars === "off" ? 0 : bars === "line" ? 120 : 72
    readonly property bool on: app.bands.length === 48
    // places along the edge, each with the direction that points away from it
    readonly property var edge: {
        var out = [], half = d / 2
        for (var i = 0; i < n; i++) {
            var f = (i + 0.5) / n
            if (shape === "rounded") {
                var side = d - 2 * corner, arc = Math.PI / 2 * corner, s = (f * 4 * (side + arc) + side / 2) % (4 * (side + arc))
                var k = Math.floor(s / (side + arc)), u = s - k * (side + arc), a = Math.max(0, u - side) / corner, q = k * Math.PI / 2
                var x = u < side ? u - side / 2 : side / 2 + corner * Math.sin(a), y = u < side ? -half : -half + corner - corner * Math.cos(a)
                out.push({x: x * Math.cos(q) - y * Math.sin(q), y: x * Math.sin(q) + y * Math.cos(q), a: a + q})
            } else {
                // the same wave as in rounded_image.frag
                var t = f * 2 * Math.PI, e = half - amp - 0.75 + amp * Math.sin(waves * t)
                out.push({x: e * Math.sin(t), y: -e * Math.cos(t), a: t - 0.2 * Math.atan(amp * waves * Math.cos(waves * t) / e)})
            }
        }
        return out
    }
    readonly property var tints: { var out = []; for (var i = 0; i < n; i++) out.push(Theme.around((i + 0.5) / n, light)); return out }
    // bass at the bottom, treble at the top
    function level(i) { return on ? app.bands[Math.min(47, Math.floor(Math.abs((i + 0.5) / n - 0.5) * 96))] : 0 }
    readonly property var line: {
        if (bars !== "line") return []
        var out = []
        for (var i = 0; i < n; i++) { var p = edge[i], o = 10 + level(i) * height * 0.13; out.push({x: p.x + Math.sin(p.a) * o, y: p.y - Math.cos(p.a) * o}) }
        return out
    }
    scale: 1 + (Theme.motion ? app.energy.y * 0.03 : 0)
    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutQuad } }

    Item {
        id: mid
        x: r.width / 2; y: r.height / 2
        opacity: r.on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        Repeater {
            model: r.bars === "bars" ? r.n : 0
            delegate: Rectangle {
                required property int index
                readonly property var p: r.edge[index] || ({x: 0, y: 0, a: 0})
                readonly property real v: r.level(index)
                width: Math.max(2, r.d * 0.016); radius: width / 2
                height: width + v * r.height * 0.135
                x: p.x + Math.sin(p.a) * 8 - width / 2; y: p.y - Math.cos(p.a) * 8 - height
                transformOrigin: Item.Bottom; rotation: p.a * 180 / Math.PI
                color: r.tints[index] || "white"; opacity: 0.6 + v * 0.4
            }
        }
        Repeater {
            model: r.bars === "dots" ? r.n : 0
            delegate: Rectangle {
                required property int index
                readonly property var p: r.edge[index] || ({x: 0, y: 0, a: 0})
                readonly property real v: r.level(index)
                readonly property real away: 12 + v * r.height * 0.12
                width: r.d * 0.014 + v * r.d * 0.02; height: width; radius: width / 2
                x: p.x + Math.sin(p.a) * away - width / 2; y: p.y - Math.cos(p.a) * away - height / 2
                color: r.tints[index] || "white"; opacity: 0.6 + v * 0.4
            }
        }
        Repeater {
            model: r.bars === "line" ? r.n : 0
            delegate: Rectangle {
                required property int index
                readonly property var a: r.line[index] || ({x: 0, y: 0})
                readonly property var b: r.line[(index + 1) % r.n] || a
                height: 3; radius: 1.5; width: Math.hypot(b.x - a.x, b.y - a.y) + 3
                x: (a.x + b.x - width) / 2; y: (a.y + b.y - height) / 2
                rotation: Math.atan2(b.y - a.y, b.x - a.x) * 180 / Math.PI
                color: r.tints[index] || "white"
            }
        }
    }

    Cover {
        visible: r.shape !== "record"
        anchors.centerIn: parent
        width: r.d; height: r.d
        radius: r.shape === "rounded" ? r.corner : width / 2
        ringWaves: r.shape === "wavy" ? r.waves : 0; ringAmplitude: r.amp
        source: visible && r.app.cur ? r.app.cur.thumb : ""
    }
    Loader {
        active: r.shape === "record"
        anchors.centerIn: parent; width: r.d; height: r.d
        sourceComponent: Component {
            Item {
                id: disc
                Rectangle { anchors.fill: parent; radius: width / 2; color: "#101011"; border.width: 1; border.color: "#2a2a2c" }
                Repeater { model: 9; delegate: Rectangle { required property int index; anchors.centerIn: parent; width: disc.width * (0.5 + index * 0.053); height: width; radius: width / 2; color: "transparent"; border.width: 1; border.color: index % 3 === 0 ? "#26ffffff" : "#12ffffff" } }
                Cover { anchors.centerIn: parent; width: disc.width * 0.44; height: width; radius: width / 2; source: r.app.cur ? r.app.cur.thumb : "" }
                Rectangle { anchors.centerIn: parent; width: disc.width * 0.03; height: width; radius: width / 2; color: "#0b0b0c" }
                // turns while the song plays
                NumberAnimation on rotation { from: 0; to: 360; duration: 9000; loops: Animation.Infinite; running: Theme.motion; paused: running && !r.app.playing }
            }
        }
    }
    MouseArea {
        anchors.centerIn: parent; width: r.d; height: r.d
        acceptedButtons: Qt.RightButton
        onClicked: m => { if (r.app.cur) r.app.songMenuFor(r.app.cur, mapToItem(null, m.x, m.y)) }
    }
}
