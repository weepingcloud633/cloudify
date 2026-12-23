import QtQuick

// About eight steps a second, to stay cheap.
Item {
    id: r
    property bool running: false
    property color color: Theme.primary
    property int step: 0
    readonly property var shape: [0.35, 0.8, 0.55, 1, 0.45, 0.9, 0.3, 0.7]
    width: 14; height: 14
    Timer { running: r.running && r.visible && Theme.motion; interval: 125; repeat: true; onTriggered: r.step++ }
    Repeater {
        model: 3
        delegate: Rectangle {
            required property int index
            x: index * 5; width: 3; radius: 1
            anchors.bottom: parent.bottom
            height: Math.round(r.height * (r.running ? r.shape[(r.step + index * 3) % 8] : 0.25))
            color: r.color
        }
    }
}
