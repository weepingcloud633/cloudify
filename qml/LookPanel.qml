import QtQuick

// How the immersive player looks. Also in Settings.
Column {
    id: r
    required property var app
    property color ink: Theme.fg
    property color mark: Theme.primary
    readonly property var s: app.settings
    readonly property color soft: Qt.alpha(ink, 0.65)
    function shade(i, l) { var c = Theme.swatches.length ? Qt.color(Theme.swatches[i % Theme.swatches.length]) : Theme.seed; return Qt.hsla(Math.max(0, c.hslHue), Math.min(0.75, c.hslSaturation), l, 1) }
    spacing: 24

    component Tile: Item {
        id: t
        property string name
        property bool on: false
        default property alias face: box.data
        signal picked()
        width: 104; height: 96
        Accessible.role: Accessible.RadioButton
        Accessible.name: name
        Accessible.checked: on
        Accessible.onPressAction: t.picked()
        Rectangle { id: box; width: parent.width; height: 68; radius: 8; color: Qt.alpha(r.ink, 0.08); clip: true }
        Rectangle { width: parent.width; height: 68; radius: 8; color: "transparent"; border.width: t.on ? 2 : 1; border.color: t.on ? r.mark : Qt.alpha(r.ink, tm.containsMouse ? 0.4 : 0.14) }
        Txt { y: 74; width: parent.width; text: t.name; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; color: t.on ? r.ink : r.soft; font.family: Theme.bodyFont; font.pixelSize: 13 }
        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: t.picked() }
    }
    component Picks: Column {
        id: p
        property string title
        property var options: [] // [{v, t}]
        property var current
        signal picked(var v)
        width: r.width; spacing: 8
        Txt { text: p.title; color: r.ink; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.DemiBold }
        Flow {
            width: parent.width; spacing: 8
            Repeater {
                model: p.options
                delegate: Rectangle {
                    id: o
                    required property var modelData
                    readonly property bool on: p.current === modelData.v
                    width: ot.implicitWidth + 28; height: 36; radius: 18
                    color: on ? r.ink : Qt.alpha(r.ink, om.containsMouse ? 0.16 : 0.08)
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData.t
                    Accessible.checked: on
                    Accessible.onPressAction: p.picked(modelData.v)
                    Txt { id: ot; anchors.centerIn: parent; text: o.modelData.t; color: o.on ? Theme.ink(r.ink) : r.ink; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.Medium }
                    MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: p.picked(o.modelData.v) }
                }
            }
        }
    }

    MoreFlow {
        width: parent.width; title: Tr.t("Theme"); rowHeight: 96; ink: r.ink; soft: r.soft
        Repeater {
            model: [
                {v: "liquid", t: Tr.t("Liquid"), a: r.shade(0, 0.42), b: r.shade(1, 0.24)}, {v: "cover", t: Tr.t("Album art"), a: r.shade(0, 0.3), b: r.shade(0, 0.18)},
                {v: "aurora", t: Tr.t("Aurora"), a: r.shade(1, 0.45), b: Qt.color("#0b0b0c")}, {v: "duotone", t: Tr.t("Duotone"), a: r.shade(0, 0.34), b: r.shade(1, 0.12)},
                {v: "sunset", t: Tr.t("Sunset"), a: Qt.color("#5a2350"), b: Qt.color("#b9683a")}, {v: "vinyl", t: Tr.t("Vinyl"), a: r.shade(0, 0.17), b: Qt.color("#0b0b0c")},
                {v: "ink", t: Tr.t("Ink"), a: Qt.color("#0b0b0c"), b: Qt.color("#0b0b0c")}, {v: "paper", t: Tr.t("Paper"), a: Qt.color("#f4f0e7"), b: Qt.color("#ece5d6")}
            ]
            delegate: Tile {
                id: th
                required property var modelData
                name: modelData.t; on: (r.s.immTheme || "liquid") === modelData.v
                onPicked: r.app.saveUi("immTheme", modelData.v)
                Rectangle {
                    anchors.fill: parent; radius: 8
                    gradient: Gradient { GradientStop { position: 0; color: th.modelData.a } GradientStop { position: 1; color: th.modelData.b } }
                    Rectangle { anchors.centerIn: parent; width: 28; height: 28; radius: 14; color: th.modelData.v === "vinyl" ? "#101011" : r.shade(0, 0.62); border.width: th.modelData.v === "vinyl" ? 1 : 0; border.color: "#40ffffff"
                        Rectangle { visible: th.modelData.v === "vinyl"; anchors.centerIn: parent; width: 12; height: 12; radius: 6; color: r.shade(0, 0.62) } }
                }
            }
        }
    }
    MoreFlow {
        width: parent.width; title: Tr.t("Layout"); rowHeight: 96; more: Tr.t("More layouts"); less: Tr.t("Fewer layouts"); ink: r.ink; soft: r.soft
        Repeater {
            // [x, y, width, height, corner] of the picture, then of the lines
            model: [
                {v: "center", t: Tr.t("Centered"), b: [[40, 10, 24, 24, 12], [32, 40, 40, 4, 2], [38, 50, 28, 4, 2]]},
                {v: "split", t: Tr.t("Side by side"), b: [[12, 16, 36, 36, 18], [58, 24, 34, 5, 2], [58, 34, 24, 4, 2], [58, 44, 34, 3, 1]]},
                {v: "lyrics", t: Tr.t("Lyrics"), b: [[12, 50, 10, 10, 2], [12, 10, 62, 6, 3], [12, 22, 74, 6, 3], [12, 34, 48, 6, 3], [28, 53, 60, 3, 1]]},
                {v: "poster", t: Tr.t("Poster"), b: [[0, 0, 104, 68, 8], [10, 42, 50, 7, 3], [10, 54, 84, 3, 1]]}
            ]
            delegate: Tile {
                id: lay
                required property var modelData
                name: modelData.t; on: (r.s.immLayout || "center") === modelData.v
                onPicked: r.app.saveUi("immLayout", modelData.v)
                Repeater { model: lay.modelData.b; delegate: Rectangle { required property var modelData; required property int index; x: modelData[0]; y: modelData[1]; width: modelData[2]; height: modelData[3]; radius: modelData[4]; color: index === 0 ? r.shade(0, 0.5) : r.ink; opacity: index === 0 ? 1 : 0.7 } }
            }
        }
    }
    Picks { title: Tr.t("Album art shape"); options: [{v: "wavy", t: Tr.t("Wavy")}, {v: "circle", t: Tr.t("Circle")}, {v: "rounded", t: Tr.t("Rounded")}]; current: r.s.immShape || "wavy"; onPicked: v => r.app.saveUi("immShape", v) }
    Picks { title: Tr.t("Spectrum"); options: [{v: "bars", t: Tr.t("Bars")}, {v: "line", t: Tr.t("Line")}, {v: "dots", t: Tr.t("Dots")}, {v: "off", t: Tr.t("Off")}]; current: r.s.immBars || "bars"; onPicked: v => r.app.saveUi("immBars", v) }
    Picks { title: Tr.t("Lyrics size"); options: [{v: 0.8, t: Tr.t("Small")}, {v: 1, t: Tr.t("Medium")}, {v: 1.3, t: Tr.t("Large")}]; current: r.s.lyricsSize || 1; onPicked: v => r.app.saveUi("lyricsSize", v) }
}
