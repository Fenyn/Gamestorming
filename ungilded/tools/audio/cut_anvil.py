"""python tools/audio/cut_anvil.py <library folder> [--ffmpeg PATH]: cut single strikes out of BigSoundBank's "Anvil #2" for build_sounds.py.

Five full blows and three light taps, each from a strike of its own in one recording. The ring's one loud note is turned down,
the top is rounded off and the ring dies sooner, so the anvil sounds as if it stands in a small room with a wooden block under it.
"""
import argparse, os, subprocess, wave
import numpy as np

RATE = 44100
FOLDER = "SFX/BigSoundBank/anvil-2"
# Seconds into the recording where each strike lands.
BLOWS = {"a": 1.21, "b": 2.25, "c": 13.50, "d": 17.01, "e": 19.77}
TAPS = {"a": 5.65, "b": 6.35, "c": 17.99}
RING_HZ = 2520


def shape(sound, tap):
    spectrum = np.fft.rfft(sound, RATE * 2)
    f = np.maximum(np.fft.rfftfreq(RATE * 2, 1 / RATE), 1.0)
    db = -11 * np.exp(-(np.log2(f / RING_HZ) / 0.16) ** 2)
    db += 9 / (1 + (f / 700) ** 2)
    db -= 10 * np.log10(1 + (f / (2600 if tap else 4200)) ** 4)
    db -= 10 * np.log10(1 + (70 / f) ** 4)
    out = np.fft.irfft(spectrum * 10 ** (db / 20))[:len(sound)]
    t = np.arange(len(out)) / RATE
    return out * np.exp(-t * (7.5 if tap else 4.0)) * np.minimum(1, t / 0.0008) * np.clip((t[-1] - t) / 0.12, 0, 1)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("library")
    ap.add_argument("--ffmpeg", default="ffmpeg")
    a = ap.parse_args()
    folder = os.path.join(a.library, FOLDER)
    raw = subprocess.run([a.ffmpeg, "-v", "error", "-i", os.path.join(folder, "source", "anvil_2.flac"), "-ac", "1", "-ar", str(RATE),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    whole = np.frombuffer(raw, np.float32).astype(float)
    for kind, table, seconds in (("blow", BLOWS, 0.95), ("tap", TAPS, 0.5)):
        for name, at in table.items():
            near = whole[int((at - 0.03) * RATE):int((at + 0.03) * RATE)]
            start = int((at - 0.03) * RATE) + int(np.argmax(np.abs(near) > 0.25 * np.abs(near).max())) - RATE // 500
            sound = shape(whole[start:start + int(seconds * RATE)], kind == "tap")
            with wave.open(os.path.join(folder, f"{kind}_{name}.wav"), "wb") as out:
                out.setparams((1, 2, RATE, 0, "NONE", ""))
                out.writeframes((sound * 0.9 / np.abs(sound).max() * 32767).astype("<i2").tobytes())


main()
