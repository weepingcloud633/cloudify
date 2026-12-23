import QtQuick
import QtQuick.Controls.Basic

ListView {
    id: r
    required property var app
    property var tracks: []
    property string context: ""
    property var shown: []
    clip: true
    model: shown
    bottomMargin: app.bottomPad
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; contentItem: Rectangle { implicitWidth: 6; radius: 3; color: Theme.outline; opacity: 0.6 } }

    function same(a, b) {
        if (a.length !== b.length) return false
        for (var i = 0; i < a.length; i++) if (a[i].id !== b[i].id || a[i].title !== b[i].title) return false
        return true
    }
    // the library is re-read on every like: keep the rows unless the songs changed
    property string shownContext: ""
    function refresh() {
        if (context === shownContext && same(tracks, shown)) return
        var stay = context === shownContext, down = Math.max(0, contentY - originY)
        shownContext = context
        shown = tracks
        forceLayout()
        place(stay ? down : 0)
        // the header can still change height
        Qt.callLater(place, stay ? down : 0)
        if (!stay && Theme.motion) enterAnim.restart()
    }
    // positionViewAtBeginning() ignores an empty list
    function place(px) { contentY = originY + Math.min(px, Math.max(0, contentHeight - height)) }
    onTracksChanged: Qt.callLater(refresh)
    onContextChanged: Qt.callLater(refresh)
    Component.onCompleted: refresh()

    // by hand: the view's `populate` can leave rows invisible
    property real enter: 1
    NumberAnimation { id: enterAnim; target: r; property: "enter"; from: 0; to: 1; duration: 380 }
    function shownPart(i) { var x = Math.max(0, Math.min(1, enter * 2.4 - Math.min(i, 9) * 0.14)); return 1 - Math.pow(1 - x, 3) }

    delegate: SongRow {
        required property var modelData
        required property int index
        width: ListView.view.width - 12
        opacity: r.shownPart(index)
        transform: Translate { y: 14 * (1 - r.shownPart(index)) }
        app: r.app; song: modelData; list: r.shown; idx: index; context: r.context
        faded: r.app.page === "playlist" && r.app.shownPlaylist !== null && r.app.isHidden(r.app.shownPlaylist.id, modelData.id)
    }
}
