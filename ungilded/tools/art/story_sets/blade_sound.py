"""Makes the sound of the blade for the execution cut: a rush of air, steel ringing, a dull end. Our own work.
Run: python tools/art/story_sets/blade_sound.py  ->  assets/audio/blade_cut.tres and out/blade_cut.wav to listen to."""
import base64, pathlib, wave
import numpy as np

RATE = 44100
HERE = pathlib.Path(__file__).parent
ROOT = HERE.parents[2]
rng = np.random.default_rng(17)
n = int(RATE * 1.5)
t = np.arange(n) / RATE

def band(noise, lo, hi):
    f = np.fft.rfft(noise)
    hz = np.fft.rfftfreq(len(noise), 1 / RATE)
    f *= np.exp(-((np.log(np.maximum(hz, 1)) - np.log((lo * hi) ** .5)) / (np.log(hi / lo) / 2)) ** 2)
    out = np.fft.irfft(f, len(noise))
    return out / np.abs(out).max()

def hump(peak, rise, fall):
    return np.where(t < peak, np.exp(-((t - peak) / rise) ** 2), np.exp(-(t - peak) / fall))

noise = rng.standard_normal(n)
# The air: low, then bright as the edge passes.
air = .55 * band(noise, 500, 2200) * hump(.050, .024, .035) + .8 * band(rng.standard_normal(n), 2500, 9000) * hump(.075, .016, .030)
# The steel: partials with no common root, the high ones dying first, one pair close enough to beat.
ring = sum(a * np.sin(2 * np.pi * hz * t + p) * np.exp(-np.maximum(t - .078, 0) / d) for hz, a, d, p in [
    (2310, .30, .34, 0), (2322, .22, .30, 1), (3870, .26, .24, 2), (5640, .20, .16, .5), (7910, .13, .10, 1.4), (10350, .08, .06, 2.2)])
ring *= np.clip((t - .070) / .004, 0, 1)
# The end: short and low.
thud = np.sin(2 * np.pi * (62 * t + 9 * np.exp(-np.maximum(t - .115, 0) * 26) )) * np.clip((t - .115) / .003, 0, 1) * np.exp(-np.maximum(t - .115, 0) / .075)
dull = band(rng.standard_normal(n), 120, 700) * np.clip((t - .113) / .002, 0, 1) * np.exp(-np.maximum(t - .113, 0) / .030)
mix = air + .55 * ring + .8 * thud + .45 * dull
# A small stone room after it.
room = np.zeros(n)
for delay, gain in [(.023, .22), (.037, .17), (.059, .13), (.083, .09), (.121, .06), (.170, .04)]:
    k = int(delay * RATE)
    room[k:] += gain * mix[:-k]
mix = np.tanh((mix + room) * 1.1)
mix *= np.clip((t[-1] - t) / .25, 0, 1)
pcm = (mix / np.abs(mix).max() * .85 * 32767).astype("<i2").tobytes()

out = HERE / "out"
out.mkdir(exist_ok=True)
with wave.open(str(out / "blade_cut.wav"), "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(pcm)
target = ROOT / "assets/audio/blade_cut.tres"
target.parent.mkdir(exist_ok=True)
target.write_text('[gd_resource type="AudioStreamWAV" format=4]\n\n; Made by tools/art/story_sets/blade_sound.py.\n\n[resource]\n'
    f'data = PackedByteArray("{base64.b64encode(pcm).decode()}")\nformat = 1\nmix_rate = {RATE}\n', encoding="utf8", newline="\n")
peak = np.abs(mix).argmax() / RATE
print(f"{len(pcm)} bytes, loudest at {peak:.3f} s, rms {np.sqrt((mix**2).mean()):.3f}")
