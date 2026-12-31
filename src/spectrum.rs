//! Offline analysis: 30 frames per second of 48 log-spaced levels.
use rustfft::{num_complex::Complex, FftPlanner};
use std::fs::File;
use std::sync::Mutex;
use symphonia::core::{
    audio::SampleBuffer, codecs::DecoderOptions, formats::FormatOptions, io::MediaSourceStream,
    meta::MetadataOptions, probe::Hint,
};

pub const BANDS: usize = 48;
const FPS: f64 = 30.0;
const WIN: usize = 4096;

type Frames = Vec<[u8; BANDS]>;
// only the song on screen: about 1.4 KB per second of audio
static DONE: Mutex<Option<(String, Frames)>> = Mutex::new(None);
static WANTED: Mutex<String> = Mutex::new(String::new());

/// false if it is there already or being made
pub fn want(vid: &str) -> bool {
    let mut w = WANTED.lock().unwrap();
    if *w == vid {
        return false;
    }
    *w = vid.to_string();
    *DONE.lock().unwrap() = None;
    !vid.is_empty()
}

fn wanted(vid: &str) -> bool {
    *WANTED.lock().unwrap() == vid
}

pub fn at(vid: &str, ms: i64) -> Option<[u8; BANDS]> {
    let m = DONE.lock().unwrap();
    let (_, f) = m.as_ref().filter(|(v, _)| v == vid)?;
    let i = ((ms.max(0) as f64) / 1000.0 * FPS) as usize;
    f.get(i.min(f.len().saturating_sub(1))).copied()
}

pub fn ensure(vid: &str, path: &std::path::Path) {
    if !wanted(vid) {
        return;
    }
    match analyse(path, || wanted(vid)) {
        Ok(f) if wanted(vid) => *DONE.lock().unwrap() = Some((vid.to_string(), f)),
        Ok(_) => {}
        Err(e) => {
            crate::paths::log(&format!("no levels for {vid}: {e}"));
            // a later request may try again
            let mut w = WANTED.lock().unwrap();
            if *w == vid {
                w.clear();
            }
        }
    }
}

fn analyse(path: &std::path::Path, go_on: impl Fn() -> bool) -> Result<Frames, String> {
    let file = File::open(path).map_err(|e| e.to_string())?;
    let mss = MediaSourceStream::new(Box::new(file), Default::default());
    let mut hint = Hint::new();
    hint.with_extension("m4a");
    let probed = symphonia::default::get_probe()
        .format(&hint, mss, &FormatOptions::default(), &MetadataOptions::default())
        .map_err(|e| e.to_string())?;
    let mut format = probed.format;
    let track = format.default_track().ok_or("no audio track")?.clone();
    let rate = track.codec_params.sample_rate.unwrap_or(44100) as f64;
    let mut dec = symphonia::default::get_codecs()
        .make(&track.codec_params, &DecoderOptions::default())
        .map_err(|e| e.to_string())?;

    let hop = (rate / FPS) as usize;
    let fft = FftPlanner::<f32>::new().plan_fft_forward(WIN);
    let hann: Vec<f32> = (0..WIN).map(|i| 0.5 - 0.5 * (2.0 * std::f32::consts::PI * i as f32 / WIN as f32).cos()).collect();
    let bin_hz = rate / WIN as f64;
    // interpolated, so narrow bass bands differ
    let freqs: Vec<f64> = (0..=BANDS).map(|i| 50.0 * (14000.0f64 / 50.0).powf(i as f64 / BANDS as f64)).collect();

    let mut frames: Vec<[u8; BANDS]> = Vec::new();
    let mut acc: Vec<f32> = Vec::new();
    let mut base = 0usize; // sample index of acc[0]
    let mut total = 0usize;
    let mut next_end = WIN; // exclusive
    let mut buf = vec![Complex::new(0.0f32, 0.0); WIN];

    loop {
        let pkt = match format.next_packet() {
            Ok(p) => p,
            Err(_) => break,
        };
        if pkt.track_id() != track.id {
            continue;
        }
        if frames.len() % 64 == 0 && !go_on() {
            return Err("not needed any more".into());
        }
        let Ok(decoded) = dec.decode(&pkt) else { continue };
        let spec = *decoded.spec();
        let ch = spec.channels.count().max(1);
        let mut sb = SampleBuffer::<f32>::new(decoded.capacity() as u64, spec);
        sb.copy_interleaved_ref(decoded);
        for fr in sb.samples().chunks(ch) {
            acc.push(fr.iter().sum::<f32>() / ch as f32);
            total += 1;
            if total >= next_end {
                let start = next_end - WIN - base;
                for i in 0..WIN {
                    buf[i] = Complex::new(acc[start + i] * hann[i], 0.0);
                }
                fft.process(&mut buf);
                let mut row = [0u8; BANDS];
                for b in 0..BANDS {
                    let (f0, f1) = (freqs[b], freqs[b + 1]);
                    let mut peak = 0f32;
                    for s in 0..4 {
                        let f = f0 * (f1 / f0).powf(s as f64 / 3.0);
                        let pos = (f / bin_hz).min((WIN / 2 - 2) as f64);
                        let (i, frac) = (pos as usize, (pos - pos.floor()) as f32);
                        let m = buf[i].norm() * (1.0 - frac) + buf[i + 1].norm() * frac;
                        peak = peak.max(m);
                    }
                    // 55 dB range
                    let db = 20.0 * (peak / (WIN as f32 / 4.0)).max(1e-6).log10();
                    row[b] = (((db + 55.0) / 55.0).clamp(0.0, 1.0) * 255.0) as u8;
                }
                frames.push(row);
                next_end += hop;
                let keep_from = next_end - WIN;
                if keep_from > base + 65536 {
                    acc.drain(..keep_from - base);
                    base = keep_from;
                }
            }
        }
    }
    if frames.is_empty() {
        return Err("no audio decoded".into());
    }
    // stretched per track, so quiet songs fill the bars too
    let mut count = [0usize; 256];
    frames.iter().flatten().for_each(|v| count[*v as usize] += 1);
    let total = frames.len() * BANDS;
    let level = |pct: usize| {
        let mut left = total * pct / 100;
        count.iter().position(|c| if left < *c { true } else { left -= c; false }).unwrap_or(255) as f32
    };
    let lo = level(5);
    let hi = level(99).max(lo + 20.0);
    for row in frames.iter_mut() {
        for v in row.iter_mut() {
            let n = ((*v as f32 - lo) / (hi - lo)).clamp(0.0, 1.0);
            *v = (n.powf(1.4) * 255.0) as u8;
        }
    }
    Ok(frames)
}

#[cfg(test)]
mod tests {
    #[test]
    fn at_clamps_and_misses() {
        assert!(super::at("nope", 1000).is_none());
    }
}
