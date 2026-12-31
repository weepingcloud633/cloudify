use cxx_qt_build::{CxxQtBuilder, QmlFile, QmlModule};

fn main() {
    embed_resource::compile("assets/app.rc", embed_resource::NONE);
    let files: Vec<QmlFile> = [
        "Main", "HomeView", "TracksPage", "TrackList", "PlayerBar", "ImmersivePlayer", "WavyButton", "WaveSeek",
        "Cover", "PlaylistArt", "StatsView", "LiquidBackdrop", "IconButton", "PillButton", "NavItem", "ProfileGate", "SettingsView", "AudioEngine", "FileDialogs", "TitleBar", "SearchView", "SongRow",
        "PlayButton", "Squiggle", "SearchBox", "SideBar", "HomeClassic", "PlayerPill", "PlayingBars", "MediaCard", "Shelf", "Chip", "LibraryPanel", "NowPanel",
        "Txt", "MiniPlayer", "ReleasesPage", "AddSongs", "PluginsCard",
        "Sheet", "PopMenu", "MenuRow", "MenuLine", "Artists", "MoreFlow", "Blur", "ImmBackdrop", "CoverRing", "LookPanel", "KeyList", "Bar",
    ]
    .iter()
    .map(|n| QmlFile::from(format!("qml/{n}.qml")))
    .chain(std::iter::once(QmlFile::from("qml/Theme.qml").singleton(true)))
    .chain(std::iter::once(QmlFile::from("qml/Themes.qml").singleton(true)))
    .chain(std::iter::once(QmlFile::from("qml/Tr.qml").singleton(true)))
    .collect();

    println!("cargo:rerun-if-changed=shaders.qrc");
    CxxQtBuilder::new_qml_module(QmlModule::new("CloudMusic").qml_files(files))
        .qt_module("Quick")
        .qrc("shaders.qrc")
        .file("src/backend.rs")
        .build();
}
