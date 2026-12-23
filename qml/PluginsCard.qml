import QtQuick
import QtQuick.Controls.Basic

Column {
    id: r
    required property var app
    readonly property bool on: app.settings.plugins === true
    spacing: 10
    function can(p) { return p === "songs" ? Tr.t("See the songs you play") : p === "control" ? Tr.t("Control playback and volume") : Tr.t("Show messages") }

    Txt { visible: r.on && r.app.plugins.length === 0; width: parent.width; wrapMode: Text.Wrap; text: Tr.t("No plugins yet"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13 }
    Repeater {
        model: r.on ? r.app.plugins : []
        delegate: Rectangle {
            id: it
            required property var modelData
            width: r.width; height: words.height + 24; radius: Theme.radiusPanel; color: Theme.containerHigh
            Column {
                id: words
                x: 16; y: 12; width: parent.width - tools.width - 40; spacing: 2
                Txt { width: parent.width; elide: Text.ElideRight; text: it.modelData.name + (it.modelData.version ? "  " + it.modelData.version : ""); color: Theme.fg; font.family: Theme.bodyFont; font.pixelSize: 15; font.weight: Font.DemiBold }
                Txt { visible: it.modelData.desc !== ""; width: parent.width; wrapMode: Text.Wrap; text: it.modelData.desc; color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 13 }
                Txt { width: parent.width; wrapMode: Text.Wrap; text: it.modelData.permissions.length ? it.modelData.permissions.map(r.can).join(" • ") : Tr.t("No permissions"); color: Theme.fgVariant; font.family: Theme.bodyFont; font.pixelSize: 12 }
                Txt { visible: it.modelData.error !== ""; width: parent.width; wrapMode: Text.Wrap; text: it.modelData.error; color: Theme.error; font.family: Theme.bodyFont; font.pixelSize: 12 }
            }
            Row {
                id: tools
                anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                PillButton { text: it.modelData.enabled ? Tr.t("Turn off") : Tr.t("Turn on"); variant: it.modelData.enabled ? "tonal" : "filled"; onClicked: { r.app.api.pluginEnable(it.modelData.id, !it.modelData.enabled); r.app.refreshPlugins() } }
                IconButton { anchors.verticalCenter: parent.verticalCenter; icon: "delete"; iconSize: 20; tip: Tr.t("Remove"); onClicked: { r.app.api.pluginRemove(it.modelData.id); r.app.refreshPlugins() } }
            }
        }
    }
    PillButton { visible: r.on; text: Tr.t("Install from file"); icon: "extension"; onClicked: r.app.pickPlugin() }
}
