import QtQuick

Item {
    width: parent ? parent.width : 0; height: visible ? 9 : 0
    Rectangle { x: 8; y: 4; width: parent.width - 16; height: 1; color: Theme.fg; opacity: 0.1 }
}
