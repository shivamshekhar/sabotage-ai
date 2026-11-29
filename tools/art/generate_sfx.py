"""Makes the game's short sound effects (assets/audio/sfx/ui/*.wav and drone/*.wav, mono, 16 bit), synthesised from sine waves and noise, so they are the game's own (see Sfx):

    click.wav         a button is pressed: a short, soft tick
    confirm.wav       the game starts: two rising notes
    drone/alert.wav   a searcher drone spots someone: two quick high beeps
    drone/laser.wav   a searcher drone fires: a short falling zap

Usage (from the repo root; needs numpy):
    python tools/art/generate_sfx.py
"""
import os
import wave

import numpy as np

import art_lib

SFX = os.path.join(art_lib.ROOT, "assets", "audio", "sfx")      # a folder per feature in it
RATE = 44100                    # samples per second


def t_axis(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def envelope(n, attack, release):
    """A fade in over `attack` seconds and out over `release` seconds."""
    env = np.ones(n)
    a, r = int(RATE * attack), int(RATE * release)
    if a:
        env[:a] = np.linspace(0.0, 1.0, a)
    if r:
        env[-r:] = np.minimum(env[-r:], np.linspace(1.0, 0.0, r))
    return env


def tone(freq, seconds, decay):
    t = t_axis(seconds)
    wave_ = np.sin(2 * np.pi * freq * t) + 0.3 * np.sin(2 * np.pi * freq * 2 * t)
    return wave_ * np.exp(-t * decay) * envelope(len(t), 0.004, 0.02)


def click():
    t = t_axis(0.07)
    sweep = np.sin(2 * np.pi * (1500 * t - 9000 * t * t))          # a quick downward chirp
    return sweep * np.exp(-t * 55) * 0.8


def confirm():
    first, second = tone(560, 0.16, 9.0), tone(840, 0.34, 6.0)
    out = np.zeros(len(first) + len(second) - int(RATE * 0.04))
    out[:len(first)] += first
    out[len(first) - int(RATE * 0.04):] += second
    return out * 0.7


def alert():
    beep = tone(1250, 0.09, 6.0)
    gap = np.zeros(int(RATE * 0.04))
    return np.concatenate([beep, gap, tone(1660, 0.12, 6.0)]) * 0.6


def laser():
    t = t_axis(0.22)
    phase = 2 * np.pi * (1900 * t - 3400 * t * t)                # a tone that falls fast
    buzz = np.sin(phase) + 0.5 * np.sign(np.sin(phase * 0.5))
    return buzz * np.exp(-t * 12) * envelope(len(t), 0.002, 0.03)


def save(folder, name, samples):
    peak = max(1e-9, float(np.max(np.abs(samples))))
    data = (samples / peak * 0.85 * 32767).astype(np.int16)
    os.makedirs(os.path.join(SFX, folder), exist_ok=True)
    with wave.open(os.path.join(SFX, folder, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())


def main():
    save("ui", "click", click())
    save("ui", "confirm", confirm())
    save("drone", "alert", alert())
    save("drone", "laser", laser())
    print("done")


if __name__ == "__main__":
    main()
