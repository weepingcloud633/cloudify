import QtQuick
import QtQuick.Controls.Basic

// Shows only when there is something to scroll.
ScrollBar {
    id: b
    contentItem: Rectangle {
        implicitWidth: 6; radius: 3; color: Theme.outline
        opacity: b.size >= 1 ? 0 : b.pressed || b.hovered ? 0.8 : b.active ? 0.6 : 0.25
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
    }
}
