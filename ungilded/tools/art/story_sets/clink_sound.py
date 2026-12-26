"""Makes the sound of two pewter cups touching: a small knock and a short dull ring. Our own work.
Run: python tools/art/story_sets/clink_sound.py  ->  assets/audio/cup_clink.tres and out/cup_clink.wav to listen to."""
import base64, pathlib, wave
import numpy as np

RATE = 44100
HERE = pathlib.Path(__file__).parent
ROOT = HERE.parents[2]
n = int(RATE * .5)
t = np.arange(n) / RATE
rise = np.clip(t / .0012, 0, 1)
# Two cups, each with its own few partials, none of them long.
ring = sum(a * np.sin(2 * np.pi * hz * t + p) * np.exp(-t / d) for hz, a, d, p in [
    (1480, .34, .075, 0), (1655, .28, .065, .8), (2890, .22, .050, 1.7), (3240, .16, .042, .4), (4710, .09, .026, 2.1), (6120, .04, .016, 1.1)])
# The wine in them takes the edge off: a low knock under the ring.
knock = .30 * np.sin(2 * np.pi * 410 * t) * np.exp(-t / .018)
noise = np.random.default_rng(5).standard_normal(n)
noise = np.convolve(noise, np.ones(9) / 9, "same") * np.exp(-t / .004)
mix = (ring + knock + .12 * noise) * rise * np.clip((t[-1] - t) / .1, 0, 1)
# A third of the blade's peak, which is .85.
pcm = (mix / np.abs(mix).max() * .28 * 32767).astype("<i2").tobytes()

out = HERE / "out"
out.mkdir(exist_ok=True)
with wave.open(str(out / "cup_clink.wav"), "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(pcm)
(ROOT / "assets/audio/cup_clink.tres").write_text('[gd_resource type="AudioStreamWAV" format=4]\n\n; Made by tools/art/story_sets/clink_sound.py.\n\n[resource]\n'
    f'data = PackedByteArray("{base64.b64encode(pcm).decode()}")\nformat = 1\nmix_rate = {RATE}\n', encoding="utf8", newline="\n")
print(len(pcm), "bytes")
