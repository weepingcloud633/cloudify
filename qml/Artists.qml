import QtQuick

// The artists of a song; each name opens its own page.
Txt {
    id: r
    required property var app
    property var song: null
    property color ink: Theme.fgVariant
    property color hotInk: Theme.fg
    readonly property var list: song ? app.artistsOf(song) : []
    readonly property bool links: song !== null && song !== undefined && (song.id || "").indexOf("local:") !== 0
    readonly property bool hovered: ma.containsMouse
    readonly property real inset: horizontalAlignment === Text.AlignHCenter ? Math.max(0, (width - implicitWidth) / 2) : 0
    property int hot: -1
    // where name `i` starts
    function start(i) { return fm.advanceWidth(list.slice(0, i).map(function(a) { return a.name + ", " }).join("")) }
    text: list.map(function(a) { return a.name }).join(", ")
    elide: Text.ElideRight
    color: hot >= 0 && list.length === 1 ? hotInk : ink
    font.family: Theme.bodyFont; font.pixelSize: 13
    FontMetrics { id: fm; font: r.font }
    Rectangle {
        visible: r.hot >= 0 && r.hot < r.list.length
        x: visible ? r.inset + r.start(r.hot) : 0; y: r.baselineOffset + 2; height: 1; color: r.hotInk
        width: visible ? Math.min(fm.advanceWidth(r.list[r.hot].name), r.width - x) : 0
    }
    MouseArea {
        id: ma
        x: r.inset; width: Math.min(r.implicitWidth, r.width); height: r.height
        enabled: r.links && r.list.length > 0
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        function at(px) { for (var i = r.list.length - 1; i > 0; i--) if (px >= r.start(i)) return i; return 0 }
        onPositionChanged: m => r.hot = at(m.x)
        onEntered: r.hot = at(mouseX)
        onExited: r.hot = -1
        onClicked: m => r.app.goToArtist(r.list[at(m.x)])
    }
}
