import QtQuick

// What a key does, and the key.
Column {
    id: r
    property var rows: [] // [text, keys]
    Repeater {
        model: r.rows
        delegate: Item {
            id: row
            required property var modelData
            width: r.width; height: 32
            Txt { anchors.verticalCenter: parent.verticalCenter; width: parent.width - cap.width - 12; elide: Text.ElideRight; text: row.modelData[0]; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14 }
            Rectangle {
                id: cap
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                width: keys.implicitWidth + 16; height: 24; radius: 6; color: Theme.containerHighest; border.width: 1; border.color: Qt.alpha(Theme.fg, 0.1)
                Txt { id: keys; anchors.centerIn: parent; text: row.modelData[1]; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12 }
            }
        }
    }
}
