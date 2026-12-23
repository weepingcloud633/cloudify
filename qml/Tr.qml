pragma Singleton
import QtQuick

// t("English") gives the chosen language, or the English.
QtObject {
    id: tr
    property string lang: "en"
    property var tables: ({})
    property var names: [{code: "en", name: "English"}]
    property var dict: ({})
    readonly property bool rtl: lang === "ar"
    function t(s) { var v = dict[s]; return v !== undefined ? v : s }
    function set(code) {
        var c = code
        if (c === "auto" || c === "" || c === undefined) c = Qt.locale().name.substring(0, 2)
        lang = tables[c] !== undefined ? c : "en"
        dict = tables[lang] || ({})
    }
}
