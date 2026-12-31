import QtQuick

// The backdrops of the immersive player.
Item {
    id: r
    property string kind: "liquid"
    property string cover: ""
    property vector4d energy: Qt.vector4d(0.1, 0.1, 0.1, 0.1)
    // a colour of the cover, at this lightness
    function deep(i, l) {
        var c = Theme.swatches.length ? Qt.color(Theme.swatches[i % Theme.swatches.length]) : Theme.seed
        return Qt.hsla(Math.max(0, c.hslHue), Math.min(0.75, c.hslSaturation), l, 1)
    }
    Rectangle { anchors.fill: parent; color: r.kind === "paper" ? Theme.mixc(Qt.color("#f4f0e7"), r.deep(0, 0.8), 0.18) : "#0b0b0c" }
    Loader {
        anchors.fill: parent
        sourceComponent: r.kind === "liquid" ? liquid : r.kind === "cover" ? blurred : r.kind === "aurora" ? aurora : r.kind === "duotone" ? duotone : r.kind === "sunset" ? sunset : r.kind === "vinyl" ? vinyl : null
    }
    Component { id: liquid; LiquidBackdrop { energy: r.energy } }
    Component {
        id: blurred
        Item {
            Image { id: pic; anchors.fill: parent; source: /^(https:\/\/|file:\/\/\/[A-Za-z]:\/)/.test(r.cover) ? r.cover : ""; sourceSize: Qt.size(48, 48); fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: true }
            Blur { anchors.fill: parent; what: pic; sigma: 72 }
            Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.45 }
        }
    }
    Component {
        id: aurora
        Item {
            id: sky
            property real t: 0
            Timer { running: r.visible && Theme.motion && Theme.windowActive; interval: 50; repeat: true; onTriggered: sky.t += 0.006 + r.energy.x * 0.02 }
            Repeater {
                model: 4
                delegate: ShaderEffect {
                    required property int index
                    width: sky.width * 1.1; height: sky.height * 0.95
                    x: sky.width * (0.3 * index - 0.55 + 0.12 * Math.sin(sky.t + index * 1.7)); y: sky.height * (-0.42 + 0.1 * Math.cos(sky.t * 0.8 + index))
                    rotation: -14 + index * 7
                    property color color: r.deep(index, 0.55)
                    property real intensity: 0.62 + r.energy.y * 0.3
                    fragmentShader: "qrc:/shaders/glow.frag.qsb"
                }
            }
        }
    }
    Component {
        id: duotone
        Item {
            clip: true
            Rectangle {
                anchors.centerIn: parent; width: Math.hypot(parent.width, parent.height); height: width; rotation: 32
                gradient: Gradient { GradientStop { position: 0.15; color: r.deep(0, 0.34) } GradientStop { position: 0.85; color: r.deep(1, 0.12) } }
            }
        }
    }
    Component { id: sunset; Rectangle { gradient: Gradient { GradientStop { position: 0; color: "#150f2b" } GradientStop { position: 0.45; color: "#5a2350" } GradientStop { position: 0.8; color: "#a8443f" } GradientStop { position: 1; color: "#b9683a" } } } }
    Component { id: vinyl; Rectangle { gradient: Gradient { GradientStop { position: 0; color: r.deep(0, 0.17) } GradientStop { position: 1; color: "#0b0b0c" } } } }
}
