"""Render HistoryRoll's original light-adventure instrumental using only Python + FFmpeg.

No downloaded recordings, samples, voice models, or runtime dependencies.
Usage: python tools/render_historyroll_music.py --ffmpeg PATH --work-dir PATH
"""
from __future__ import annotations

import argparse
from array import array
from collections import Counter
from functools import lru_cache
import hashlib
import json
import math
from pathlib import Path
import random
import re
import subprocess
import sys
import wave

SAMPLE_RATE = 48000
TEMPO = 96
BEAT = 60.0 / TEMPO
BAR_BEATS = 4
BARS = 32
DURATION = BARS * BAR_BEATS * BEAT
FRAMES = round(DURATION * SAMPLE_RATE)
TAU = math.tau
SEED = 20261210
TITLE = "HistoryRoll - Lakbay at Tuklas"

# Close voicings keep chord changes gentle. A separate bass supplies the root.
CHORDS = {
    "Cadd9": ("C3", ("C4", "E4", "G4", "D5")),
    "G6/B": ("B2", ("B3", "D4", "G4", "A4")),
    "Am7": ("A2", ("A3", "C4", "E4", "G4")),
    "Em7": ("E3", ("G3", "B3", "D4", "E4")),
    "Fmaj9": ("F3", ("A3", "C4", "E4", "G4")),
    "C/E": ("E3", ("G3", "C4", "D4", "E4")),
    "Dm7": ("D3", ("A3", "C4", "D4", "F4")),
    "G6": ("G2", ("G3", "B3", "D4", "E4")),
    "Gsus2": ("G2", ("A3", "D4", "G4", "A4")),
}
PROGRESSION = [
    "Cadd9", "G6/B", "Am7", "Em7", "Fmaj9", "C/E", "Dm7", "G6",
    "Cadd9", "G6/B", "Am7", "Gsus2", "Fmaj9", "C/E", "Dm7", "G6",
    "Fmaj9", "G6", "Em7", "Am7", "Dm7", "G6", "C/E", "Gsus2",
    "Cadd9", "Em7", "Am7", "Gsus2", "Fmaj9", "Dm7", "Gsus2", "G6",
]
# Explicitly composed melody: note:quarter-note duration; R is a rest.
# Four eight-bar phrases develop the motif, with space between the answers.
MELODY = [
    "R:0.5 E5:1 G5:0.5 A5:0.5 G5:1 R:0.5",
    "D5:1 E5:0.5 G5:1.5 R:1",
    "E5:1 A5:1 G5:0.5 E5:1 R:0.5",
    "D5:0.5 E5:1 G5:1 R:1.5",
    "A5:1 G5:0.5 E5:1 C5:1 R:0.5",
    "E5:1 D5:0.5 C5:1.5 R:1",
    "D5:1 F5:1 E5:0.5 D5:1 R:0.5",
    "B4:1 D5:1 G5:1 R:1",
    "G5:0.5 E5:1 G5:0.5 A5:1 R:1",
    "G5:1 E5:0.5 D5:1.5 R:1",
    "C6:0.5 A5:1 G5:0.5 E5:1 R:1",
    "D5:1 G5:1 A5:0.5 G5:1 R:0.5",
    "A5:1 C6:0.5 A5:1 G5:1 R:0.5",
    "E5:1 G5:0.5 E5:1 D5:1 R:0.5",
    "F5:1 E5:0.5 D5:1 C5:1 R:0.5",
    "D5:1 B4:0.5 G4:1.5 R:1",
    "R:1 C5:1 E5:1 G5:0.5 R:0.5",
    "B4:1 D5:0.5 G5:1.5 R:1",
    "E5:1 G5:1 B5:0.5 G5:1 R:0.5",
    "A5:1 G5:0.5 E5:1 C5:1 R:0.5",
    "F5:1 A5:0.5 G5:1 F5:1 R:0.5",
    "E5:0.5 D5:1 B4:1 D5:1 R:0.5",
    "E5:1 G5:1 E5:0.5 C5:1 R:0.5",
    "D5:1 A4:1 G4:1 R:1",
    "R:0.5 E5:1 G5:0.5 A5:0.5 G5:1 R:0.5",
    "E5:1 D5:0.5 B4:1.5 R:1",
    "C5:1 E5:1 A5:0.5 G5:1 R:0.5",
    "D5:1 G5:1 A5:0.5 G5:1 R:0.5",
    "A5:1 G5:0.5 E5:1 C5:1 R:0.5",
    "F5:1 E5:0.5 D5:1.5 R:1",
    "A4:1 D5:1 G5:1 R:1",
    "D5:1 B4:1 G4:1.5 R:0.5",
]


def midi(note: str) -> int:
    match = re.fullmatch(r"([A-G])(#?)([0-8])", note)
    if match is None:
        raise ValueError(note)
    letter, sharp, octave = match.groups()
    return 12 * (int(octave) + 1) + {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}[letter] + bool(sharp)


def frequency(pitch: int) -> float:
    return 440.0 * 2 ** ((pitch - 69) / 12)


def smooth(value: float) -> float:
    value = min(1.0, max(0.0, value))
    return value * value * (3 - 2 * value)


@lru_cache(maxsize=48)
def voice(kind: str, pitch: int, held_ms: int) -> array:
    held = held_ms / 1000.0
    release = {"pluck": 1.0, "mallet": 0.45, "flute": 0.18, "pad": 0.6, "bass": 0.3, "bell": 1.2, "wood": 0.06, "shaker": 0.035}[kind]
    length = held + release
    count = round(length * SAMPLE_RATE)
    f = frequency(pitch)
    phase_step = TAU * f / SAMPLE_RATE
    noise = random.Random(SEED + pitch * 17 + held_ms)
    data = array("f")
    breath = 0.0
    for index in range(count):
        t = index / SAMPLE_RATE
        phase = phase_step * index
        end = smooth((length - t) / release)
        if kind == "pluck":
            # Fast-decaying upper partials and rounded attack approximate a
            # lightly picked nylon string, without a harsh synthesized buzz.
            body = math.sin(phase) + 0.28 * math.sin(2 * phase) + 0.09 * math.sin(3 * phase)
            pick = 0.15 * math.sin(4 * phase + 0.13) + 0.07 * math.sin(5 * phase)
            value = smooth(t / 0.008) * (body * math.exp(-t / 0.55) + pick * math.exp(-t / 0.15)) * end
        elif kind == "mallet":
            # A rounded, short wooden-key lead brings rhythmic articulation
            # forward without sharp high-frequency transients.
            tone = math.sin(phase) * math.exp(-t / 0.33)
            tone += 0.26 * math.sin(phase * 2.005) * math.exp(-t / 0.12)
            tone += 0.07 * math.sin(phase * 3.99) * math.exp(-t / 0.06)
            value = tone * smooth(t / 0.005) * end
        elif kind == "wood":
            tone = math.sin(phase) + 0.25 * math.sin(phase * 1.73)
            value = tone * smooth(t / 0.004) * math.exp(-t / 0.023) * end
        elif kind == "shaker":
            sample = noise.uniform(-1, 1)
            breath = 0.65 * breath + 0.35 * sample
            value = (sample - breath) * smooth(t / 0.004) * math.exp(-t / 0.025) * end
        elif kind == "flute":
            vibrato = 0.17 * math.sin(TAU * 4.7 * t) * smooth((t - 0.12) / 0.35)
            p = phase + vibrato
            breath = 0.78 * breath + 0.22 * noise.uniform(-1, 1)
            tone = math.sin(p) + 0.12 * math.sin(2 * p) + 0.025 * math.sin(3 * p)
            value = (tone + 0.022 * breath) * smooth(t / 0.075) * end * (0.98 + 0.02 * math.sin(TAU * 1.1 * t))
        elif kind == "pad":
            tone = 0.53 * math.sin(phase) + 0.25 * math.sin(phase * 0.9985 + 0.4) + 0.22 * math.sin(phase * 1.0017)
            value = tone * smooth(t / 0.55) * end
        elif kind == "bass":
            value = (math.sin(phase) + 0.14 * math.sin(2 * phase)) * smooth(t / 0.035) * math.exp(-t / 1.0) * end
        else:
            value = (math.sin(phase) + 0.17 * math.sin(phase * 2.005) + 0.04 * math.sin(phase * 3.96)) * smooth(t / 0.012) * math.exp(-t / 1.1) * end
        data.append(value)
    return data


def render(work_dir: Path, output: Path, ffmpeg: Path) -> dict:
    if len(PROGRESSION) != BARS or len(MELODY) != BARS:
        raise ValueError("Arrangement must contain exactly 32 bars")
    rng = random.Random(SEED)
    left = array("f", [0.0]) * FRAMES
    right = array("f", [0.0]) * FRAMES
    counts = Counter()

    def add(kind: str, note: str, beat: float, held: float, gain: float, pan: float) -> None:
        data = voice(kind, midi(note), round(held * BEAT * 1000))
        position = round(beat * BEAT * SAMPLE_RATE) % FRAMES
        lgain = gain * math.sqrt((1 - pan) / 2)
        rgain = gain * math.sqrt((1 + pan) / 2)
        # Wrap note tails into the start rather than fading the entire track.
        # This is a periodic arrangement, not a silent-ended excerpt.
        for value in data:
            left[position] += value * lgain
            right[position] += value * rgain
            position += 1
            if position == FRAMES:
                position = 0
        counts[kind] += 1

    for bar, (chord, phrase) in enumerate(zip(PROGRESSION, MELODY)):
        root_note, notes = CHORDS[chord]
        start = bar * BAR_BEATS
        section = bar // 8
        for offset, note_index in zip((0, 0.75, 1.5, 2, 2.75, 3.5), (0, 2, 1, 3, 2, 1)):
            velocity = (0.071 if offset in (0, 2) else 0.057) * rng.uniform(0.92, 1.06)
            add("pluck", notes[note_index], start + offset + rng.uniform(0.004, 0.014), 0.65, velocity, -0.24 + 0.12 * note_index)
        add("bass", root_note, start + 0.015, 1.2, 0.082, -0.05)
        add("bass", root_note, start + 2.02, 1.0, 0.055, 0.05)
        for index, note in enumerate(notes[:3]):
            add("pad", note, start, 4, 0.006 if section != 2 else 0.009, (-0.52, 0.05, 0.50)[index])
        cursor = 0.0
        for token in phrase.split():
            note, beats = token.split(":")
            beats = float(beats)
            if note != "R":
                add("mallet", note, start + cursor + 0.012, beats * 0.65,
                    (0.112 if section in (0, 3) else 0.102) * rng.uniform(0.94, 1.04), 0.08)
                # Brief flute responses replace the former continuous lead.
                if bar % 4 == 3 and cursor >= 1.0:
                    add("flute", note, start + cursor + 0.04, beats * 0.48, 0.026, -0.18)
            cursor += beats
        if abs(cursor - BAR_BEATS) > 1e-8:
            raise ValueError("Melody duration is not four beats in bar %d" % (bar + 1))
        # A light offbeat pulse supplies movement without heavy drums.
        for offset in (1, 3):
            add("wood", "E4", start + offset + 0.01, 0.1, 0.022, -0.20)
        for offset in (0.5, 1.5, 2.5, 3.5):
            add("shaker", "C5", start + offset, 0.09,
                0.010 * rng.uniform(0.85, 1.10), 0.28)
        if bar % 4 == 3:
            add("bell", notes[2], start + 3, 0.7, 0.025, -0.32)
        if bar % 8 == 7:
            print("Composed %d/%d bars" % (bar + 1, BARS), flush=True)

    voice.cache_clear()
    # Sparse stereo early reflections. Circular delays keep the reverb tail
    # continuous across the loop seam, including the first sample.
    wet_left = array("f", [0.0]) * FRAMES
    wet_right = array("f", [0.0]) * FRAMES
    for seconds, gain in ((0.117, 0.07), (0.219, 0.045), (0.331, 0.025)):
        delay = round(seconds * SAMPLE_RATE)
        position = FRAMES - delay
        for index in range(FRAMES):
            wet_left[index] += right[position] * gain
            wet_right[index] += left[position] * gain
            position += 1
            if position == FRAMES:
                position = 0
    raw_peak = 0.0
    square_sum = 0.0
    for index in range(FRAMES):
        left[index] = math.tanh((left[index] + wet_left[index]) * 1.08)
        right[index] = math.tanh((right[index] + wet_right[index]) * 1.08)
        raw_peak = max(raw_peak, abs(left[index]), abs(right[index]))
        square_sum += left[index] ** 2 + right[index] ** 2
    del wet_left, wet_right
    raw_rms = math.sqrt(square_sum / (2 * FRAMES))
    gain = min(0.120 / raw_rms, 0.77 / raw_peak)
    for channel in (left, right):
        for index in range(FRAMES):
            channel[index] *= gain
    seam_step = max(abs(left[-1] - left[0]), abs(right[-1] - right[0]))
    wav_path = work_dir / "lakbay_at_tuklas_master.wav"
    with wave.open(str(wav_path), "wb") as wav:
        wav.setparams((2, 2, SAMPLE_RATE, 0, "NONE", "not compressed"))
        for start in range(0, FRAMES, SAMPLE_RATE):
            chunk = array("h")
            for index in range(start, min(start + SAMPLE_RATE, FRAMES)):
                chunk.extend((round(left[index] * 32767), round(right[index] * 32767)))
            if sys.byteorder != "little":
                chunk.byteswap()
            wav.writeframes(chunk.tobytes())
    subprocess.run([str(ffmpeg), "-hide_banner", "-loglevel", "error", "-y", "-i", str(wav_path),
                    "-c:a", "libvorbis", "-q:a", "5", "-ar", str(SAMPLE_RATE),
                    "-metadata", "title=" + TITLE,
                    "-metadata", "comment=Original HistoryRoll instrumental; locally synthesized, no external samples",
                    str(output)], check=True)
    return {
        "title": TITLE,
        "created_for": "HistoryRoll",
        "created_date": "2026-12-10",
        "source_type": "Original task-specific composition and local procedural synthesis",
        "source_recordings": [],
        "external_samples": [],
        "vocals": False,
        "tempo_bpm": TEMPO,
        "meter": "4/4",
        "key": "C major",
        "bars": BARS,
        "duration_seconds": DURATION,
        "arrangement": "Four developing eight-bar phrases with a rounded wooden-key lead, shorter plucked strings, light wood/shaker pulse, soft bass, sparse flute responses and reduced pads. No heavy drums.",
        "revision": "Lighter sustained layers and clearer rhythm after the first 80 BPM version felt sleepy.",
        "loop_strategy": "Periodic note tails and circular stereo reflections; no whole-track fade or silent gap. Existing AudioManager supplies startup fades and enables Ogg looping.",
        "render_seed": SEED,
        "instrument_event_counts": dict(counts),
        "renderer": "tools/render_historyroll_music.py",
        "renderer_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "master_peak": raw_peak * gain,
        "master_rms": raw_rms * gain,
        "master_seam_step": seam_step,
        "output_resource": "res://assets/audio/music/main_menu.ogg",
        "output_codec": "vorbis",
        "output_sample_rate": SAMPLE_RATE,
        "output_channels": 2,
        "output_bytes": output.stat().st_size,
        "output_sha256": hashlib.sha256(output.read_bytes()).hexdigest(),
        "human_listening_review": False,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ffmpeg", type=Path, required=True)
    parser.add_argument("--work-dir", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=Path(__file__).resolve().parents[1] / "assets/audio/music/main_menu.ogg")
    args = parser.parse_args()
    args.work_dir.mkdir(parents=True, exist_ok=True)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    metadata = render(args.work_dir, args.output, args.ffmpeg)
    args.output.with_name("main_menu_source.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(json.dumps(metadata, indent=2), flush=True)


if __name__ == "__main__":
    main()
