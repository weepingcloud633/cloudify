import QtQuick
import QtQuick.Controls.Basic

// `slim`: window buttons only.
Item {
    id: r
    required property var host
    property bool slim: false
    property color ink: Theme.fgVariant
    readonly property bool menuOpen: menu.opened
    height: slim || classic ? 40 : 60
    property bool classic: false // Cloudify's layout: a thin bar
    function focusSearch() { field.focusSearch() }

    MouseArea {
        anchors.fill: parent
        onPressed: { field.leave(); r.host.startSystemMove() }
        onDoubleClicked: r.host.visibility === Window.Maximized ? r.host.showNormal() : r.host.showMaximized()
    }
    // a click elsewhere closes the suggestions
    MouseArea { visible: field.dropOpen; width: r.width; y: r.height; height: r.host.height - r.height; onPressed: field.leave() }

    Row {
        x: 20; anchors.verticalCenter: parent.verticalCenter; spacing: 4
        Txt { text: "cloud"; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: r.height > 40 ? 26 : 20; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter; rightPadding: 6 }
        Txt { visible: r.height <= 40; text: Tr.t("Cloudify"); color: r.ink; font.family: Theme.bodyFont; font.pixelSize: 13; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter; rightPadding: 8 }
        IconButton { visible: !r.slim; anchors.verticalCenter: parent.verticalCenter; size: 36; iconSize: 26; icon: "chevron_left"; tip: Tr.t("Back"); enabled: r.host.navBack.length > 0; opacity: enabled ? 1 : 0.35; onClicked: r.host.goBack() }
        IconButton { visible: !r.slim; anchors.verticalCenter: parent.verticalCenter; size: 36; iconSize: 26; icon: "chevron_right"; tip: Tr.t("Forward"); enabled: r.host.navFwd.length > 0; opacity: enabled ? 1 : 0.35; onClicked: r.host.goForward() }
    }

    Item {
        id: mid
        visible: !r.slim && !r.classic
        width: Math.min(540, r.width - 440); height: 46
        anchors.centerIn: parent
        Rectangle {
            width: 46; height: 46; radius: 23; color: Theme.container
            IconButton { anchors.centerIn: parent; size: 46; iconSize: 26; icon: Theme.home; tip: Tr.t("Home"); ink: r.host.page === "home" ? Theme.fg : Theme.fgVariant; onClicked: r.host.page = "home" }
        }
        SearchBox { id: field; x: 54; width: parent.width - 54; host: r.host }
    }

    Item {
        id: chip
        visible: !r.slim && !r.classic && r.host.profile !== null
        anchors.right: buttons.left; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
        width: 40; height: 40
        scale: pma.pressed ? 0.95 : (pma.containsMouse ? 1.04 : 1)
        Behavior on scale { NumberAnimation { duration: Theme.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
        Rectangle { anchors.fill: parent; radius: 20; color: Theme.container }
        Rectangle {
            anchors.centerIn: parent; width: 32; height: 32; radius: 16; color: r.host.profile ? r.host.profile.color : Theme.primary
            Txt { anchors.centerIn: parent; text: r.host.profile ? r.host.profile.name.charAt(0).toUpperCase() : ""; color: "#141414"; font.family: Theme.headFont; font.pixelSize: 15; font.weight: Font.Bold }
            Cover { anchors.fill: parent; radius: 16; visible: r.host.profile !== null && r.host.profile.avatar !== ""; source: r.host.profile ? r.host.profile.avatar : "" }
        }
        MouseArea { id: pma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: menu.opened ? menu.close() : menu.open() }
        Popup {
            id: menu
            x: chip.width - width; y: chip.height + 8; width: 220; padding: 6
            closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
            enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.quick } NumberAnimation { property: "y"; from: chip.height; to: chip.height + 8; duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
            exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 100 } }
            background: Rectangle { color: Theme.containerHighest; radius: Theme.radiusPanel }
            contentItem: Column {
                Txt { width: parent.width; text: r.host.profile ? r.host.profile.name : ""; elide: Text.ElideRight; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.Bold; leftPadding: 14; topPadding: 8; bottomPadding: 6 }
                NavItem { width: parent.width; icon: "bar_chart"; text: Tr.t("Your stats"); onClicked: { menu.close(); r.host.page = "stats" } }
                NavItem { width: parent.width; icon: Theme.settingsIcon; text: Tr.t("Settings"); onClicked: { menu.close(); r.host.page = "settings" } }
            }
        }
    }

    // the floating player has no room for these
    Row {
        visible: r.classic && !r.slim
        anchors.right: buttons.left; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
        IconButton { id: plugB; visible: r.host.pluginCommands.length > 0; size: 36; iconSize: 19; icon: "extension"; tip: Tr.t("Plugins"); onClicked: r.host.openPluginMenu(plugB.mapToItem(null, 0, 0)) }
        IconButton { size: 36; iconSize: 18; icon: "picture_in_picture_alt"; tip: Tr.t("Mini player") + " (Ctrl+M)"; onClicked: r.host.openMini() }
    }

    Row {
        id: buttons
        anchors.right: parent.right
        height: 40
        Repeater {
            model: [
                {i: "remove", a: "min", t: Tr.t("Minimize")},
                {i: r.host.visibility === Window.Maximized ? "filter_none" : "crop_square", a: "max", t: Tr.t("Maximize")},
                {i: "close", a: "close", t: Tr.t("Close")}
            ]
            delegate: Item {
                id: wb
                required property var modelData
                width: 46; height: 40
                Accessible.role: Accessible.Button
                Accessible.name: modelData.t
                Rectangle {
                    anchors.fill: parent
                    color: wb.modelData.a === "close" ? "#e5484d" : Theme.fg
                    opacity: ma.pressed ? 0.28 : (ma.containsMouse ? (wb.modelData.a === "close" ? 1 : 0.1) : 0)
                    Behavior on opacity { NumberAnimation { duration: 90 } }
                }
                Txt {
                    anchors.centerIn: parent; text: wb.modelData.i
                    font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: wb.modelData.a === "max" ? 16 : 20
                    color: wb.modelData.a === "close" && ma.containsMouse ? "white" : r.ink
                }
                MouseArea {
                    id: ma; anchors.fill: parent; hoverEnabled: true
                    onClicked: wb.modelData.a === "min" ? r.host.showMinimized()
                        : wb.modelData.a === "max" ? (r.host.visibility === Window.Maximized ? r.host.showNormal() : r.host.showMaximized())
                        : r.host.close()
                }
            }
        }
    }
}
