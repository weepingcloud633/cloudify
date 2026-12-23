import QtQuick

// A picked photo, a generated design, or a collage of the first covers.
Item {
    id: r
    property var pl: null
    property real radius: 22
    readonly property string cv: pl && pl.cover ? pl.cover : ""
    readonly property var designs: [["#7c5cff", "#3a2a9e"], ["#ff6b9d", "#9e2a5c"], ["#ffb347", "#b3541e"], ["#3ddc97", "#1b7a57"], ["#4cc9f0", "#2a5fa8"], ["#c77dff", "#5a2a8a"]]
    readonly property int designIndex: cv.indexOf("design:") === 0 ? parseInt(cv.substring(7)) % designs.length : -1
    readonly property var tracks: pl && pl.tracks ? pl.tracks : []
    // a collage needs four different covers
    readonly property var pics: {
        var out = []
        for (var i = 0; i < tracks.length && i < 40 && out.length < 4; i++) if (tracks[i].thumb && out.indexOf(tracks[i].thumb) < 0) out.push(tracks[i].thumb)
        return out.length === 4 ? out : out.slice(0, 1)
    }

    Cover { visible: r.cv.indexOf("file:") === 0; anchors.fill: parent; radius: r.radius; source: r.cv.indexOf("file:") === 0 ? r.cv : "" }
    Rectangle {
        visible: r.designIndex >= 0
        anchors.fill: parent; radius: r.radius
        gradient: Gradient {
            GradientStop { position: 0; color: r.designIndex >= 0 ? r.designs[r.designIndex][0] : "#000" }
            GradientStop { position: 1; color: r.designIndex >= 0 ? r.designs[r.designIndex][1] : "#000" }
        }
        Txt {
            anchors.centerIn: parent
            text: r.pl && r.pl.name ? r.pl.name.charAt(0).toUpperCase() : ""
            color: "#d9ffffff"; font.family: Theme.headFont; font.weight: Font.Bold
            font.pixelSize: r.height * 0.5
        }
    }
    Item {
        visible: r.cv === "" && r.pics.length > 0
        anchors.fill: parent
        Grid {
            anchors.fill: parent; columns: r.pics.length === 4 ? 2 : 1; spacing: 0
            Repeater {
                model: r.cv === "" ? r.pics : []
                delegate: Cover {
                    required property string modelData
                    width: r.pics.length === 4 ? r.width / 2 : r.width; height: width
                    radius: r.pics.length === 4 ? 0 : r.radius
                    source: modelData
                }
            }
        }
    }
    Rectangle {
        visible: r.cv === "" && r.pics.length === 0
        anchors.fill: parent; radius: r.radius; color: Theme.containerHigh
        Txt { anchors.centerIn: parent; text: "queue_music"; color: Theme.fgVariant; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: r.height * 0.34 }
    }
}
