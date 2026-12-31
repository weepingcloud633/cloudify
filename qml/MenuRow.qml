import QtQuick

Item {
    id: r
    property string icon
    property string text
    property string trailing: ""
    property bool on: false
    readonly property bool hot: ma.containsMouse || activeFocus
    signal clicked()
    width: parent ? parent.width : 0; height: visible ? 36 : 0
    activeFocusOnTab: visible
    Accessible.role: Accessible.MenuItem
    Accessible.name: text
    Accessible.onPressAction: r.clicked()
    Keys.onReturnPressed: r.clicked()
    Keys.onSpacePressed: r.clicked()
    Keys.onDownPressed: nextItemInFocusChain().forceActiveFocus()
    Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus()
    Rectangle { anchors.fill: parent; radius: 4; color: Theme.fg; opacity: ma.pressed ? 0.14 : (r.hot ? 0.1 : 0) }
    Txt { x: 12; width: 20; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignHCenter; text: r.icon; color: r.on ? Theme.primary : (r.hot ? Theme.fg : Theme.fgVariant); font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 20 }
    Txt { x: 44; width: parent.width - x - 12 - (tr.visible ? Math.min(tr.implicitWidth, 80) + 12 : 0); anchors.verticalCenter: parent.verticalCenter; text: r.text; elide: Text.ElideRight; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14 }
    Txt { id: tr; visible: r.trailing !== ""; width: Math.min(implicitWidth, 80); elide: Text.ElideRight; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: r.trailing; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12 }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.clicked() }
}
