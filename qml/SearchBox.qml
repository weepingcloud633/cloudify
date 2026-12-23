import QtQuick
import QtQuick.Controls.Basic

Item {
    id: r
    required property var host
    readonly property bool focused: sf.activeFocus
    readonly property bool dropOpen: sf.activeFocus && host.suggestions.length > 0 && host.suggestionsFor === sf.text.trim()
    height: 46
    function focusSearch() { sf.forceActiveFocus(); sf.selectAll() }
    function leave() { sf.focus = false }
    function search(q) { sf.text = q; sf.focus = false; host.runSearch(q) }
    Component.onCompleted: sf.text = host.searchQuery
    Connections { target: r.host; function onSearchQueryChanged() { if (sf.text !== r.host.searchQuery) sf.text = r.host.searchQuery } }
    Timer { id: sugg; interval: 220; onTriggered: if (sf.text.trim().length >= 2) r.host.api.suggest(sf.text.trim()) }

    TextField {
        id: sf
        anchors.fill: parent
        placeholderText: Tr.t("What do you want to play?")
        color: Theme.fg; placeholderTextColor: Theme.fgVariant; selectByMouse: true
        font.family: Theme.bodyFont; font.pixelSize: 15; leftPadding: 48; rightPadding: 92
        background: Rectangle {
            radius: 23; color: sf.activeFocus || sf.hovered ? Theme.containerHigh : Theme.container
            border.width: sf.activeFocus ? 2 : 0; border.color: Theme.fg
            Behavior on color { ColorAnimation { duration: Theme.quick } }
        }
        onAccepted: { var t = text.trim(); if (t.length) r.search(t) }
        onTextEdited: { if (text.trim().length >= 2) sugg.restart(); else r.host.suggestions = [] }
        Keys.onEscapePressed: focus = false
        IconButton { x: 3; anchors.verticalCenter: parent.verticalCenter; icon: "search"; tip: Tr.t("Search"); ink: sf.activeFocus ? Theme.fg : Theme.fgVariant; onClicked: sf.text.trim() !== "" ? r.search(sf.text.trim()) : sf.forceActiveFocus() }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; spacing: 2
            IconButton { visible: sf.text !== ""; size: 38; iconSize: 20; icon: "close"; tip: Tr.t("Clear"); onClicked: { sf.text = ""; r.host.clearSearch(); sf.forceActiveFocus() } }
            Rectangle { width: 1; height: 24; color: Theme.outline; opacity: 0.6; anchors.verticalCenter: parent.verticalCenter }
            IconButton { size: 38; iconSize: 22; icon: "grid_view"; tip: Tr.t("Browse categories"); active: r.host.page === "search" && r.host.searchQuery === ""; onClicked: { sf.text = ""; r.host.clearSearch(); r.host.page = "search" } }
        }
    }
    Rectangle {
        visible: opacity > 0
        opacity: r.dropOpen ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.quick } }
        y: r.height + 6; width: parent.width; height: sgCol.height + 12; radius: Theme.radiusPanel; color: Theme.containerHighest
        Column {
            id: sgCol; y: 6; width: parent.width
            Repeater {
                model: r.host.suggestions
                delegate: Item {
                    id: sg
                    required property string modelData
                    width: sgCol.width; height: 42
                    Rectangle { anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; radius: 4; color: Theme.fg; opacity: sma.containsMouse ? 0.1 : 0 }
                    Txt { x: 18; anchors.verticalCenter: parent.verticalCenter; text: "search"; color: Theme.fgVariant; font.family: Theme.iconFont; renderType: Text.NativeRendering; font.pixelSize: 20 }
                    Txt { x: 50; width: parent.width - 66; anchors.verticalCenter: parent.verticalCenter; text: sg.modelData; elide: Text.ElideRight; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15 }
                    MouseArea { id: sma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.search(sg.modelData) }
                }
            }
        }
    }
}
