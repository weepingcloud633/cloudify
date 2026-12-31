import QtQuick
import QtQuick.Controls.Basic

ListView {
    id: r
    required property var app
    property var tracks: []
    property string context: ""
    property var shown: []
    property bool plays: false
    property string plId: ""
    property bool movable: false // songs can be dragged to another place
    signal moved(int from, int to)
    property int from: -1
    property int gap: -1 // the song goes in front of this one
    function dragTo(i, y) {
        from = i; gap = Math.max(0, Math.min(count, Math.round((i * 56 + y) / 56)))
        var at = i * 56 + y - contentY
        if (at < 60) contentY = Math.max(originY, contentY - 14)
        else if (at > height - 60 - bottomMargin) contentY = Math.min(contentY + 14, Math.max(originY, originY + contentHeight - height + bottomMargin))
    }
    function dropIt() {
        var f = from, to = gap > from ? gap - 1 : gap
        from = -1; gap = -1
        if (f >= 0 && to >= 0 && to !== f) moved(f, to)
    }
    Rectangle { parent: r.contentItem; visible: r.gap >= 0; z: 5; y: r.gap * 56 - 1; width: r.width - 12; height: 2; radius: 1; color: Theme.primary }
    clip: true
    model: shown
    bottomMargin: app.bottomPad
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: Bar { }

    function same(a, b) {
        if (a.length !== b.length) return false
        for (var i = 0; i < a.length; i++) if (a[i].id !== b[i].id || a[i].title !== b[i].title || a[i].artist !== b[i].artist || a[i].album !== b[i].album || (a[i].artists || []).length !== (b[i].artists || []).length) return false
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
        opacity: r.shownPart(index) * (r.from === index ? 0.5 : 1)
        transform: Translate { y: 14 * (1 - r.shownPart(index)) }
        app: r.app; song: modelData; list: r.shown; idx: index; context: r.context
        showPlays: r.plays; plId: r.plId; movable: r.movable
        faded: r.plId !== "" && r.app.isHidden(r.plId, modelData.id)
        onDragged: y => r.dragTo(index, y)
        onDropped: r.dropIt()
    }
}
