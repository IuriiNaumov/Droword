#!/usr/bin/env python3
from __future__ import annotations

import wave
from pathlib import Path

import numpy as np
from scipy import signal

OUT = Path(__file__).resolve().parents[1] / "Droword" / "Sounds"
RATE = 44100
RNG = np.random.default_rng(7)


class Snd(np.ndarray):
    def __add__(self, other):
        if isinstance(other, np.ndarray) and other.ndim == 1 and len(other) != len(self):
            n = max(len(self), len(other))
            a = np.zeros(n)
            a[: len(self)] += np.asarray(self)
            a[: len(other)] += np.asarray(other)
            return a.view(Snd)
        return np.ndarray.__add__(self, other)

    __radd__ = __add__


def snd(a: np.ndarray) -> Snd:
    return np.asarray(a, dtype=float).view(Snd)


def note(name: str) -> float:
    names = {"C": -9, "C#": -8, "D": -7, "D#": -6, "E": -5, "F": -4, "F#": -3, "G": -2, "G#": -1, "A": 0, "A#": 1, "B": 2}
    pitch, octave = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((names[pitch] + (octave - 4) * 12) / 12)


def shift(freq: float, semitones: float) -> float:
    return freq * 2 ** (semitones / 12)


def t_axis(seconds: float) -> np.ndarray:
    return np.arange(int(RATE * seconds)) / RATE


def env(t: np.ndarray, attack: float, decay: float) -> np.ndarray:
    e = np.exp(-t / decay)
    a = int(RATE * attack)
    if a:
        e[:a] *= np.linspace(0, 1, a) ** 0.6
    return e


def marimba(freq: float, seconds: float = 0.5, decay: float = 0.16) -> np.ndarray:
    t = t_axis(seconds)
    body = np.sin(2 * np.pi * freq * t) * env(t, 0.002, decay)
    over = 0.35 * np.sin(2 * np.pi * freq * 3.98 * t) * env(t, 0.001, decay * 0.18)
    knock = 0.18 * np.sin(2 * np.pi * freq * 9.9 * t) * env(t, 0.0005, 0.008)
    return snd(body + over + knock)


def bell(freq: float, seconds: float = 0.7, decay: float = 0.22, bright: float = 1.0) -> np.ndarray:
    t = t_axis(seconds)
    out = np.zeros_like(t)
    for ratio, amp, life in [(1.0, 1.0, 1.0), (2.0, 0.45 * bright, 0.55), (2.76, 0.22 * bright, 0.4), (5.4, 0.08 * bright, 0.2)]:
        out += amp * np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t / (decay * life))
    return snd(out * env(t, 0.002, 10))


def pop(freq: float, seconds: float = 0.12) -> np.ndarray:
    t = t_axis(seconds)
    sweep = freq * (0.55 + 0.9 * (1 - np.exp(-t / 0.018)))
    phase = 2 * np.pi * np.cumsum(sweep) / RATE
    return snd(np.sin(phase) * env(t, 0.001, 0.035))


def brass(freq: float, seconds: float, decay: float = 0.6) -> np.ndarray:
    t = t_axis(seconds)
    vibrato = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * t) * np.clip(t / 0.25, 0, 1)
    phase = 2 * np.pi * np.cumsum(freq * vibrato) / RATE
    tone = sum((0.9 ** k) / k * np.sin(k * phase) for k in range(1, 9))
    sos = signal.butter(2, min(freq * 6, 9000), "low", fs=RATE, output="sos")
    tone = signal.sosfilt(sos, tone)
    return snd(tone * env(t, 0.025, decay))


def sub_hit(seconds: float = 0.45) -> np.ndarray:
    t = t_axis(seconds)
    sweep = 48 + 90 * np.exp(-t / 0.04)
    phase = 2 * np.pi * np.cumsum(sweep) / RATE
    body = np.sin(phase) * env(t, 0.002, 0.14)
    click = RNG.normal(0, 1, len(t)) * env(t, 0.0005, 0.006) * 0.5
    return snd(body + click)


def noise_band(seconds: float, low: float, high: float, rising: bool = True) -> np.ndarray:
    n = int(RATE * seconds)
    raw = RNG.normal(0, 1, n)
    out = np.zeros(n)
    block = 512
    steps = max(1, n // block)
    zi = None
    for i in range(steps + 1):
        start, end = i * block, min(n, (i + 1) * block)
        if start >= end:
            break
        p = i / steps
        center = low * (high / low) ** (p if rising else 1 - p)
        sos = signal.butter(2, [center * 0.7, min(center * 1.4, RATE / 2 - 100)], "band", fs=RATE, output="sos")
        if zi is None:
            zi = signal.sosfilt_zi(sos) * 0
        chunk, zi = signal.sosfilt(sos, raw[start:end], zi=zi)
        out[start:end] = chunk
    return snd(out)


def shimmer(seconds: float, count: int, base: float, seed: int, level: float = 0.35) -> np.ndarray:
    rng = np.random.default_rng(seed)
    out = np.zeros(int(RATE * seconds))
    pent = [0, 2, 4, 7, 9, 12, 14, 16]
    for i in range(count):
        at = int(RATE * (0.02 + i * seconds * 0.7 / count))
        tone = bell(shift(base, rng.choice(pent)), 0.35, 0.07, 0.3) * level * (1 - i / (count * 1.6))
        end = min(len(out), at + len(tone))
        out[at:end] += tone[: end - at]
    return snd(out)


def coins(seconds: float, count: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    out = np.zeros(int(RATE * seconds))
    for i in range(count):
        at = int(RATE * (i * seconds * 0.6 / count + rng.uniform(0, 0.02)))
        f = rng.uniform(2600, 3600)
        t = t_axis(0.22)
        tone = (np.sin(2 * np.pi * f * t) + 0.6 * np.sin(2 * np.pi * f * 1.48 * t)) * env(t, 0.0008, 0.05) * 0.3
        end = min(len(out), at + len(tone))
        out[at:end] += tone[: end - at]
    return snd(out)


def pulse(freq: float, seconds: float = 0.3, decay: float = 0.12, width: float = 0.32, cutoff: float = 6.0) -> np.ndarray:
    t = t_axis(seconds)
    phase = np.cumsum(np.full_like(t, freq)) / RATE
    wave_ = np.where((phase % 1.0) < width, 1.0, -1.0)
    sos = signal.butter(2, min(freq * cutoff, 12000), "low", fs=RATE, output="sos")
    return snd(signal.sosfilt(sos, wave_) * env(t, 0.0015, decay))


def soft_buzz(freq: float, seconds: float = 0.22, decay: float = 0.1, drop: float = 0.0) -> np.ndarray:
    t = t_axis(seconds)
    f = freq * (1 - drop * t / seconds)
    phase = 2 * np.pi * np.cumsum(f) / RATE
    tone = sum((0.8 ** k) / k * np.sin(k * phase) for k in range(1, 7))
    sos = signal.butter(2, 900, "low", fs=RATE, output="sos")
    return snd(signal.sosfilt(sos, tone) * env(t, 0.004, decay))


def kalimba(freq: float, seconds: float = 0.6, decay: float = 0.22) -> np.ndarray:
    t = t_axis(seconds)
    tone = (np.sin(2 * np.pi * freq * t)
            + 0.18 * np.sin(2 * np.pi * freq * 5.4 * t) * np.exp(-t / 0.03)
            + 0.08 * np.sin(2 * np.pi * freq * 2 * t))
    return snd(tone * env(t, 0.002, decay))


def pad(freqs: list[float], seconds: float = 1.1, attack: float = 0.06, decay: float = 0.5) -> np.ndarray:
    t = t_axis(seconds)
    tone = sum(np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * f * 1.003 * t) for f in freqs) / len(freqs)
    return snd(tone * env(t, attack, decay))


def soften(sound: np.ndarray, cutoff: float) -> np.ndarray:
    sos = signal.butter(2, cutoff, "low", fs=RATE, output="sos")
    return signal.sosfilt(sos, sound)


def run(start: str, steps: list[int], gap: float, at: float = 0.0, seconds: float = 0.45, decay: float = 0.16, level: float = 0.65) -> list[tuple[float, np.ndarray]]:
    return [(at + i * gap, kalimba(shift(note(start), s), seconds, decay) * level) for i, s in enumerate(steps)]


def mix(*parts: tuple[float, np.ndarray]) -> np.ndarray:
    end = max(int(RATE * at) + len(s) for at, s in parts)
    out = np.zeros(end)
    for at, s in parts:
        start = int(RATE * at)
        out[start:start + len(s)] += s
    return out


def room(sound: np.ndarray, wet: float = 0.16, tail: float = 0.5) -> np.ndarray:
    t = t_axis(tail)
    ir = RNG.normal(0, 1, len(t)) * np.exp(-t / (tail / 5))
    sos = signal.butter(1, 5000, "low", fs=RATE, output="sos")
    ir = signal.sosfilt(sos, ir)
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    padded = np.concatenate([sound, np.zeros(len(t))])
    verb = signal.fftconvolve(padded, ir)[: len(padded)]
    return padded * (1 - wet) + verb * wet


def finish(sound: np.ndarray, peak: float) -> np.ndarray:
    sound = sound - np.mean(sound)
    nonzero = np.where(np.abs(sound) > np.abs(sound).max() * 0.002)[0]
    if len(nonzero):
        sound = sound[: nonzero[-1] + int(RATE * 0.02)]
    fade = min(len(sound), int(RATE * 0.03))
    sound[-fade:] *= np.linspace(1, 0, fade)
    sound = np.tanh(sound / (np.abs(sound).max() + 1e-9) * 1.2) / np.tanh(1.2)
    return sound * peak


def write(name: str, sound: np.ndarray, peak: float = 0.55, wet: float = 0.2, cutoff: float = 3400) -> None:
    data = (finish(room(soften(sound, cutoff), wet), peak) * 32767).astype("<i2")
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())
    print(f"{name:20s} {len(data) / RATE:.2f}s")


def chord(freqs: list[float], voice, at: float = 0.0, **kw) -> tuple[float, np.ndarray]:
    total = snd(np.zeros(1))
    for f in freqs:
        total = total + voice(f, **kw)
    return at, total / max(1, len(freqs)) * 1.6


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("sfx_*.wav"):
        old.unlink()

    pairs = [("C5", "G5"), ("D5", "A5"), ("E5", "B5"), ("G5", "D6"), ("A5", "E6")]
    for step, (low, high) in enumerate(pairs):
        parts = [
            (0.0, kalimba(note(low), 0.4, 0.14) * 0.8),
            (0.085, kalimba(note(high), 0.7, 0.25) * 0.85),
        ]
        if step >= 2:
            parts.append((0.085, pad([shift(note(low), -12), shift(note(high), -12)], 0.6, 0.02, 0.22) * 0.25))
        write(f"sfx_correct_{step}", mix(*parts), 0.55, cutoff=3800)

    write("sfx_streak_5", mix(*run("G4", [0, 5, 9, 12], 0.075),
                              (0.3, kalimba(note("D6"), 0.8, 0.28) * 0.6),
                              (0.3, pad([note("G3"), note("B3"), note("D4")], 0.9, 0.03, 0.35) * 0.4)), 0.58, cutoff=3800)

    write("sfx_streak_10", mix(*run("C5", [0, 2, 4, 7, 9, 12], 0.07),
                               (0.42, sub_hit(0.3) * 0.25),
                               (0.42, pad([note("C4"), note("E4"), note("G4"), note("B4")], 1.1, 0.03, 0.45) * 0.5),
                               (0.42, kalimba(note("E6"), 0.9, 0.3) * 0.55)), 0.6, cutoff=3800)

    write("sfx_almost", mix((0.0, kalimba(note("A4"), 0.35, 0.12) * 0.7),
                            (0.09, kalimba(note("C5"), 0.55, 0.2) * 0.7)), 0.48)

    write("sfx_wrong", mix((0.0, kalimba(note("D4"), 0.25, 0.08) * 0.8),
                           (0.13, kalimba(note("A3"), 0.4, 0.13) * 0.8),
                           (0.13, pad([note("A2"), note("E3")], 0.4, 0.02, 0.14) * 0.3)), 0.5, cutoff=1800)

    write("sfx_match", mix((0.0, kalimba(note("E5"), 0.25, 0.08) * 0.7),
                           (0.05, kalimba(note("A5"), 0.35, 0.12) * 0.6)), 0.45)

    write("sfx_finish", mix(*run("C5", [0, 2, 4, 7, 9, 12], 0.08, seconds=0.5, decay=0.18),
                            (0.5, sub_hit(0.35) * 0.3),
                            (0.5, pad([note("F3"), note("A3"), note("C4"), note("E4")], 1.3, 0.05, 0.55) * 0.55),
                            (0.5, kalimba(note("G5"), 1.0, 0.35) * 0.5)), 0.6, wet=0.22)

    write("sfx_levelup", mix(*run("C4", [0, 4, 7, 12, 16, 19, 24], 0.07, level=0.6),
                             (0.5, sub_hit(0.4) * 0.35),
                             (0.5, pad([note("C4"), note("G4"), note("E5")], 1.5, 0.05, 0.65) * 0.55),
                             (0.5, kalimba(note("C6"), 1.1, 0.38) * 0.5),
                             (0.75, kalimba(note("G5"), 0.8, 0.3) * 0.35)), 0.6, wet=0.24)

    write("sfx_sparkle", mix(*run("E6", [0, -3, -5], 0.07, seconds=0.4, decay=0.15, level=0.5)), 0.38, cutoff=4200)

    ladder = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26]
    for i, semis in enumerate(ladder):
        write(f"sfx_tick_{i}", kalimba(shift(note("C4"), semis), 0.25, 0.07), 0.3 + 0.012 * i, wet=0.1)

    write("sfx_land", mix((0.0, sub_hit(0.4) * 0.7),
                          (0.0, kalimba(note("C3"), 0.4, 0.14) * 0.6),
                          (0.0, pad([note("C3"), note("G3")], 0.35, 0.005, 0.12) * 0.4)), 0.5, cutoff=1600)

    write("sfx_result_perfect", mix(*run("C5", [0, 2, 4, 7, 9, 12, 14, 16], 0.06, seconds=0.45, decay=0.16, level=0.55),
                                    (0.5, sub_hit(0.5) * 0.35),
                                    (0.5, pad([note("C4"), note("E4"), note("G4"), note("C5")], 1.8, 0.05, 0.8) * 0.6),
                                    (0.5, kalimba(note("E6"), 1.2, 0.4) * 0.45),
                                    (0.72, kalimba(note("C6"), 1.0, 0.35) * 0.4),
                                    (0.94, kalimba(note("G6"), 1.0, 0.35) * 0.3)), 0.6, wet=0.26)

    write("sfx_result_great", mix(*run("C5", [0, 4, 7], 0.1, seconds=0.5, decay=0.18),
                                  (0.32, pad([note("C4"), note("E4"), note("G4")], 1.2, 0.04, 0.5) * 0.55),
                                  (0.32, kalimba(note("C6"), 0.9, 0.32) * 0.5)), 0.56, wet=0.22)

    write("sfx_result_good", mix((0.0, pad([note("F3"), note("A3"), note("C4")], 0.6, 0.03, 0.25) * 0.6),
                                 (0.0, kalimba(note("A4"), 0.5, 0.18) * 0.5),
                                 (0.28, pad([note("E3"), note("G3"), note("C4"), note("E4")], 1.0, 0.03, 0.4) * 0.6),
                                 (0.28, kalimba(note("G4"), 0.8, 0.28) * 0.5)), 0.5, wet=0.22)

    write("sfx_result_try", mix(*run("G4", [0, -3, -7], 0.11, seconds=0.35, decay=0.12),
                                (0.42, kalimba(note("D4"), 0.3, 0.1) * 0.6),
                                (0.52, kalimba(note("G4"), 0.7, 0.24) * 0.7),
                                (0.52, pad([note("G3"), note("B3"), note("D4")], 0.8, 0.03, 0.3) * 0.35)), 0.48, wet=0.2)

    roll_times = [0.00, 0.11, 0.20, 0.28, 0.35, 0.41, 0.46, 0.50]
    roll_notes = [0, 2, 4, 7, 9, 12, 14, 16]
    write("sfx_lesson_card", mix(*[(at, kalimba(shift(note("C4"), roll_notes[i]), 0.3, 0.09) * (0.35 + 0.06 * i)) for i, at in enumerate(roll_times)],
                                 (0.6, sub_hit(0.45) * 0.4),
                                 (0.6, pad([note("C4"), note("E4"), note("G4"), note("C5")], 1.2, 0.04, 0.5) * 0.6),
                                 (0.6, kalimba(note("E5"), 0.9, 0.32) * 0.5),
                                 (1.1, kalimba(note("G5"), 0.4, 0.14) * 0.4),
                                 (1.16, kalimba(note("C6"), 0.7, 0.25) * 0.45)), 0.58, wet=0.22)


if __name__ == "__main__":
    main()
