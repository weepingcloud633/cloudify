import QtQuick

// Draws `what` small and stretched, which blurs it for free.
Item {
    id: r
    property Item what
    property real sigma: 28
    readonly property real shrink: sigma > 32 ? 3.5 / sigma : 1 / 8
    readonly property size tex: Qt.size(Math.max(1, Math.ceil(width * shrink)), Math.max(1, Math.ceil(height * shrink)))
    component Pass: ShaderEffect {
        property variant source
        property vector2d texelStep
        property real sigma: r.sigma * r.shrink
        anchors.fill: parent
        fragmentShader: "qrc:/shaders/backdrop_blur.frag.qsb"
    }
    component Held: ShaderEffectSource { anchors.fill: parent; hideSource: true; visible: false; smooth: true; textureSize: r.tex }
    Held { id: first; sourceItem: r.what }
    Pass { id: across; source: first; texelStep: Qt.vector2d(1 / r.tex.width, 0) }
    Held { id: second; sourceItem: across }
    Pass { id: down; source: second; texelStep: Qt.vector2d(0, 1 / r.tex.height) }
    Held { id: third; sourceItem: down }
    ShaderEffect { anchors.fill: parent; property variant source: third; fragmentShader: "qrc:/shaders/backdrop_composite.frag.qsb" }
}
