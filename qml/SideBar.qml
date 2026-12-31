import QtQuick
import QtQuick.Layouts

Item {
    id: r
    required property var app
    property bool pinnedOpen: true
    property bool allOpen: false
    readonly property bool folded: width < 180 // icons only
    width: 276

    Flickable {
        id: scroller
        x: 14; y: 14; width: r.width - 14; height: r.height - y - 126
        contentHeight: side.height; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: side
            width: scroller.width
            spacing: 4

            NavItem { width: parent.width; icon: Theme.home; text: Tr.t("Home"); selected: r.app.page === "home"; onClicked: r.app.page = "home" }
            NavItem { width: parent.width; icon: Theme.search; text: Tr.t("Search"); selected: r.app.page === "search"; onClicked: { r.app.focusSearch() } }
            Item { width: 1; height: 8 }
            RowLayout {
                visible: !r.folded
                width: parent.width; spacing: 10
                Item { Layout.preferredWidth: 2 }
                Txt { text: Tr.t("Library"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13; font.weight: Font.DemiBold }
                Squiggle { Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter }
                Item { Layout.preferredWidth: 10 }
            }
            NavItem { width: parent.width; icon: "new_releases"; text: Tr.t("New releases"); selected: r.app.page === "releases"; onClicked: r.app.page = "releases" }
            NavItem { width: parent.width; icon: "music_note"; text: Tr.t("Songs"); selected: r.app.page === "songs"; onClicked: r.app.page = "songs" }
            NavItem { width: parent.width; icon: "folder_open"; text: Tr.t("Local Files"); selected: r.app.page === "local"; onClicked: r.app.page = "local" }
            NavItem { width: parent.width; icon: "bar_chart"; text: Tr.t("Stats"); selected: r.app.page === "stats"; onClicked: r.app.page = "stats" }
            NavItem { width: parent.width; icon: Theme.heart; text: Tr.t("Liked songs"); trailing: r.app.lib.liked.length; selected: r.app.page === "liked"; onClicked: r.app.page = "liked" }
            Item { width: 1; height: 8 }
            RowLayout {
                visible: !r.folded
                width: parent.width; spacing: 6
                Item { Layout.preferredWidth: 2 }
                Txt { text: Tr.t("Playlists"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13; font.weight: Font.DemiBold }
                Squiggle { Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter }
                IconButton { icon: Theme.add; tip: Tr.t("New Playlist"); size: 32; iconSize: 15; ink: Theme.primary; onClicked: r.app.openEditor(null) }
                IconButton { icon: Theme.import_; tip: Tr.t("Import playlist"); size: 32; iconSize: 15; ink: Theme.primary; onClicked: r.app.openImport() }
                Item { Layout.preferredWidth: 4 }
            }
            NavItem {
                width: parent.width; icon: "push_pin"; text: Tr.t("Pinned playlists"); chevron: true; open: r.pinnedOpen
                onClicked: r.pinnedOpen = !r.pinnedOpen
            }
            Item {
                width: parent.width
                height: r.pinnedOpen ? Math.min(Math.max(r.app.pinnedList.length, 1) * 48, 144) : 0
                Behavior on height { NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
                opacity: r.pinnedOpen ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.quick } }
                clip: true
                Txt { visible: r.app.pinnedList.length === 0 && !r.folded; x: 16; y: 14; text: Tr.t("Right-click a playlist to pin it"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13 }
                ListView {
                    anchors.fill: parent
                    model: r.app.pinnedList
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: NavItem {
                        required property var modelData
                        width: ListView.view.width; height: 44
                        icon: ""; text: modelData.name; pinned: true
                        selected: r.app.page === "playlist" && r.app.shownPlaylist && r.app.shownPlaylist.id === modelData.id
                        onClicked: r.app.openPlaylist(modelData)
                        onRightClicked: pos => r.app.playlistMenuFor(modelData, pos)
                        PlaylistArt { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: 9; pl: modelData }
                    }
                }
            }
            NavItem {
                width: parent.width; icon: "grid_view"; text: Tr.t("All playlists")
                chevron: true; open: r.allOpen
                selected: r.app.page === "playlists"
                onClicked: { r.app.page = "playlists"; r.allOpen = !r.allOpen }
            }
            ListView {
                id: allView
                width: parent.width
                height: r.allOpen ? Math.min(r.app.lib.playlists.length * 48, Math.max(144, scroller.height - y)) : 0
                Behavior on height { NumberAnimation { duration: Theme.normal; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
                opacity: r.allOpen ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.quick } }
                clip: true
                model: r.app.lib.playlists
                boundsBehavior: Flickable.StopAtBounds
                delegate: NavItem {
                    required property var modelData
                    width: ListView.view.width; height: 44
                    icon: ""; text: modelData.name; pinned: modelData.pinned === true
                    selected: r.app.page === "playlist" && r.app.shownPlaylist && r.app.shownPlaylist.id === modelData.id
                    onClicked: r.app.openPlaylist(modelData)
                    onRightClicked: pos => r.app.playlistMenuFor(modelData, pos)
                    PlaylistArt { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: 9; pl: modelData }
                }
            }
            // artists you follow, albums you keep
            RowLayout {
                visible: !r.folded && savedR.count > 0
                width: parent.width; spacing: 8; height: 32
                Item { Layout.preferredWidth: 4 }
                Txt { text: Tr.t("Artists and albums"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13; font.weight: Font.DemiBold }
                Squiggle { Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter }
                Item { Layout.preferredWidth: 8 }
            }
            Repeater {
                id: savedR
                model: r.app.lib.saved || []
                delegate: NavItem {
                    required property var modelData
                    width: side.width
                    icon: ""; text: modelData.title; onClicked: r.app.openSaved(modelData)
                    Cover { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: modelData.browseId.indexOf("UC") === 0 ? 16 : 6; source: modelData.thumb || "" }
                }
            }
        }
    }

    Rectangle { x: scroller.x; y: scroller.y + scroller.height; width: scroller.width - 12; height: 1; color: Theme.fg; opacity: 0.08 }
    NavItem {
        x: scroller.x; width: scroller.width
        y: parent.height - 14 - 56 - 4 - height
        icon: Theme.settingsIcon; text: Tr.t("Settings"); selected: r.app.page === "settings"
        onClicked: r.app.page = "settings"
    }

    Item {
        x: scroller.x; width: scroller.width; height: 56
        y: parent.height - height - 14
        scale: chipMa.pressed ? 0.98 : 1
        Behavior on scale { NumberAnimation { duration: Theme.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curve } }
        Rectangle { anchors.fill: parent; radius: 28; color: Theme.fg; opacity: chipMa.containsMouse ? 0.08 : 0; Behavior on opacity { NumberAnimation { duration: Theme.quick } } }
        Row {
            anchors.verticalCenter: parent.verticalCenter; x: 8; spacing: 12
            Rectangle {
                width: 40; height: 40; radius: 20; color: r.app.profile ? r.app.profile.color : Theme.primary
                Txt { anchors.centerIn: parent; text: r.app.profile ? r.app.profile.name.charAt(0).toUpperCase() : "?"; color: "#141414"; font.family: Theme.headFont; font.pixelSize: 18; font.weight: Font.Bold }
                Cover { anchors.fill: parent; radius: 20; visible: r.app.profile !== null && r.app.profile.avatar !== ""; source: r.app.profile ? r.app.profile.avatar : "" }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Txt { text: r.app.profile ? r.app.profile.name : ""; color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.DemiBold }
                Txt { text: Tr.t("Your profile"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12 }
            }
        }
        MouseArea { id: chipMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.app.page = "settings" }
    }
}
