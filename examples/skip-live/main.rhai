fn is_live(song) {
    let t = song.title.to_lower();
    t.contains("(live") || t.contains("[live") || t.contains("- live")
}

fn on_track(song) {
    if load("off") == true || !is_live(song) { return; }
    let n = load("count");
    save("count", if n == () { 1 } else { n + 1 });
    next();
}

fn on_command(id) {
    let off = load("off") != true;
    save("off", off);
    notify(if off { "Live versions will play" } else { "Live versions will be skipped" });
}

fn on_song_command(id, song) {
    notify(if is_live(song) { "Yes, this is a live version" } else { "No" });
}
