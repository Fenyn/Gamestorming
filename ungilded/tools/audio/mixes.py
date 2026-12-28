"""Sounds put together from several library takes. Used by build_sounds.py as the pack "mix"."""
import numpy as np

RATE = 44100


def uneven(first, apart, pans, until=75):
    """Drips: about `apart` seconds between them, never the same twice."""
    times = np.arange(first, until, apart)
    return [(t + 0.35 * apart * np.sin(2.4 * k * k), pans[k % len(pans)]) for k, t in enumerate(times)]


# beds: (take, dB, highest Hz, pan). They run the whole length and meet at the ends.
# swell: even out the take and let it rise and fall once.
# hits: (take, dB, speed, highest Hz, share of echo, [(second, pan), ...])
MIXES = {
    # The lower ward: crowds behind walls, smoke-heavy air, dripping, creaking timber, a far forge, a dog.
    "amb_ward": dict(
        seconds=76, stereo=True,
        beds=[
            ("crowd:crowd_shouting_0", -27, 520, -0.5),
            ("crowd:crowd_shouting_0", -31, 380, 0.6),
            ("moody:atmoseerie02.mp3", -33, 260, 0.0),
            ("wind:windy_ambiance_0", -34, 500, 0.1),
        ],
        hits=[
            ("smith:blacksmithhammer", -27, 0.92, 1500, 0.8,
             [(t + k * 0.86 + (0.03 if k % 2 else 0), 0.7) for t, n in ((5, 5), (31, 4), (58, 6)) for k in range(n)]),
            ("wet:splash_09", -23, 1.5, 3500, 0.5, uneven(1.7, 3.1, (-0.8, 0.3))),
            ("wet:bubble_02", -27, 1.7, 4000, 0.5, uneven(3.3, 4.7, (0.8, -0.2, 0.5))),
            ("krpg:creak1", -27, 0.55, 1800, 0.4, [(11, -0.6), (49, 0.4)]),
            ("krpg:creak2", -28, 0.5, 1600, 0.4, [(25, 0.8), (68, -0.7)]),
            ("krpg:creak3", -28, 0.5, 1600, 0.4, [(39, -0.3)]),
            ("dog:Dog Bark 3", -23, 0.95, 1100, 0.8, [(20.0, -0.9), (20.45, -0.9), (21.4, -0.9), (53.5, -0.7), (54.0, -0.7)]),
            ("doors:qubodup-DoorClose04", -24, 0.85, 700, 0.6, [(15.5, 0.5), (45, -0.8)]),
        ]),
    # A small stream over stones.
    "amb_stream": dict(seconds=37, stereo=True, beds=[
        ("nature:02_River_High_Flow", -30, 1800, 0.0), ("obj2:sfx100v2_loop_water_02", -26, 5000, -0.4),
        ("wet:loop_water_01", -31, 5000, 0.5)]),
    # The hour after sundown on a hill: wind in the grass, the first crickets, a late quail.
    "amb_evening": dict(
        seconds=71, stereo=True,
        beds=[("wind:windy_ambiance_0", -27, 700, 0.0), ("crickets:crickets_1", -34, 6500, 0.4), ("crickets:crickets_1", -39, 5000, -0.6)],
        hits=[("quail:quail", -27, 0.95, 5000, 0.7, [(9, -0.7), (11.6, -0.7), (47, 0.8), (50.1, 0.8)]),
              ("rustle:rustle04", -36, 0.8, 2500, 0.2, [(22, 0.3), (59, -0.4)])]),
    # A fight starts: a drum, a blade drawn, then a deeper drum as the screen goes black.
    "fight_start": dict(seconds=1.8, hits=[
        ("kimpact:impactSoft_heavy_003", -17, 1.045, 400, 0.35, [(0.0, 0)]),
        ("crea2:stomp_01", -11, 1.045, 700, 0.35, [(0.0, 0)]),
        ("kimpact:impactPunch_heavy_004", -12, 1.595, 1800, 0.35, [(0.0, 0)]),
        ("artisan:sword-unsheathe", -17, 0.6, 5000, 0.3, [(0.14, 0)]),
        ("kimpact:impactSoft_heavy_003", -13, 0.855, 400, 0.45, [(0.55, 0)]),
        ("crea2:stomp_01", -7, 0.855, 700, 0.45, [(0.55, 0)]),
        ("kimpact:impactPunch_heavy_004", -8, 1.305, 1800, 0.45, [(0.55, 0)]),
    ]),
    "crow_twice": dict(seconds=1.6, hits=[("caw:crow_caw", -8, 1.0, 9000, 0.05, [(0.0, 0), (0.75, 0)])]),
    # Birds that take off: wings in a hurry, and a cry from those that have one.
    "crow_leave": dict(seconds=2.0, hits=[
        ("wings:wings_flap_large", -8, 3.0, 5000, 0.0, [(0.0, 0), (0.85, 0)]), ("caw:crow_caw", -10, 1.08, 9000, 0.05, [(0.1, 0), (0.95, 0)])]),
    "bird_flush": dict(seconds=1.2, hits=[
        ("wings:wings_flap_large", -8, 5.5, 7000, 0.0, [(0.0, 0), (0.42, 0)]), ("rustle:rustle10", -14, 1.2, 9000, 0.0, [(0.0, 0)])]),
    "duck_flush": dict(seconds=2.4, hits=[
        ("wet:splash_04", -9, 1.1, 6000, 0.0, [(0.0, 0)]), ("wet:splash_02", -14, 1.2, 6000, 0.0, [(0.35, 0), (0.7, 0)]),
        ("wings:wings_flap_large", -9, 3.8, 6000, 0.0, [(0.1, 0), (0.75, 0), (1.4, 0)])]),
    "heron_croak": dict(seconds=2.4, hits=[
        ("caw:crow_caw", -8, 0.62, 5000, 0.05, [(0.0, 0)]), ("wings:wings_flap_large", -13, 1.4, 3500, 0.0, [(0.5, 0)])]),
    # The stalls: people close by, coins, pots, a crate set down.
    "amb_market": dict(
        seconds=41, stereo=True,
        beds=[("crowd:crowd_shouting_0", -26, 1500, -0.3), ("crowd:crowd_shouting_0", -29, 900, 0.4)],
        hits=[
            ("krpg:handleCoins", -21, 0.9, 6000, 0.1, [(4.2, -0.3), (22.6, 0.2)]),
            ("krpg:handleCoins2", -21, 0.9, 6000, 0.1, [(13.4, 0.3), (34.1, -0.1)]),
            ("krpg:metalPot1", -24, 0.9, 4000, 0.2, [(8.8, 0.5), (29.3, 0.4)]),
            ("krpg:metalPot3", -25, 0.9, 4000, 0.2, [(17.9, 0.6)]),
            ("obj:wooden_01", -21, 0.8, 2500, 0.2, [(10.9, -0.5), (26.2, -0.4), (38.0, 0.1)]),
        ]),
    # Behind the foundry gate: the furnace, bellows, a heavy hammer, iron let down.
    "amb_foundry": dict(
        seconds=26, stereo=True,
        beds=[("hearth:fire", -22, 600, 0.0), ("loops:ambient_01", -26, 300, 0.0), ("crackle:fire-1", -30, 2500, 0.1)],
        hits=[
            ("smith:blacksmithhammer", -17, 0.55, 2200, 0.6, [(t + k * 1.3, -0.2) for t, n in ((1.5, 4), (15.0, 5)) for k in range(n)]),
            ("metal:metal_sheet_02", -22, 0.6, 2000, 0.6, [(9.2, 0.4)]),
            ("metal:metal_falling_01", -23, 0.7, 2000, 0.6, [(23.4, 0.3)]),
        ]),
    # Vats that work by themselves, and hides that drip.
    "amb_tannery": dict(
        seconds=31, stereo=True,
        beds=[("wet:loop_bubbles_02", -27, 900, -0.3), ("wet:loop_bubbles_1", -30, 700, 0.4)],
        hits=[("wet:splash_09", -25, 1.6, 4000, 0.2, uneven(0.8, 2.3, (0.5, -0.4, 0.1), 30))]),
    # The forge heard from the street, through its door.
    "amb_forge": dict(
        seconds=23, stereo=True,
        beds=[("hearth:fire", -30, 400, 0.0)],
        hits=[("smith:blacksmithhammer", -18, 0.95, 1300, 0.4,
               [(t + k * 1.01, 0.0) for t, n in ((1.0, 6), (12.5, 7)) for k in range(n)])]),
    # One stroke of the handle, and the water it lifts.
    "pump_stroke": dict(seconds=0.75, hits=[
        ("krpg:creak2", -14, 1.3, 3500, 0.0, [(0.0, 0)]),
        ("metal:metal_close_01", -20, 0.9, 3000, 0.0, [(0.12, 0)]),
        ("wet:splash_07", -12, 1.1, 5000, 0.0, [(0.18, 0)]),
    ]),
    # A wooden mallet on a hoop driver, with the hollow barrel under it.
    "mallet_a": dict(seconds=0.4, hits=[
        ("metal:wood_hammer_01", -8, 0.85, 5000, 0.1, [(0.0, 0)]), ("kimpact:impactWood_medium_002", -10, 0.9, 1500, 0.1, [(0.0, 0)])]),
    "mallet_b": dict(seconds=0.4, hits=[
        ("metal:wood_hammer_02", -8, 0.85, 5000, 0.1, [(0.0, 0)]), ("kimpact:impactWood_medium_004", -10, 0.95, 1500, 0.1, [(0.0, 0)])]),
    # The handle comes down, then water falls in the trough.
    "pump": dict(seconds=1.7, hits=[
        ("krpg:creak2", -9, 0.8, 5000, 0.0, [(0.0, 0)]),
        ("metal:metal_close_01", -16, 0.8, 4000, 0.0, [(0.35, 0)]),
        ("wet:splash_07", -8, 0.9, 6000, 0.0, [(0.5, 0)]),
    ]),
    "broom_a": dict(seconds=0.6, swell=True, hits=[("gear:arrow-feathers-01", -6, 0.55, 5000, 0.0, [(0.0, 0)])]),
    "broom_b": dict(seconds=0.75, swell=True, hits=[("gear:arrow-grab-from-quiver-05", -6, 0.8, 5000, 0.0, [(0.0, 0)])]),
    # Boots go by outside a shut door: they come near, pass and fade.
    "steps_outside": dict(seconds=3.7, hits=[
        (f"kimpact:footstep_concrete_00{k % 5}", db, 0.78 + 0.03 * (k % 3), hz, 0.45, [(0.02 + 0.5 * k + (0.03 if k % 2 else 0), 0.0)])
        for k, (db, hz) in enumerate(((-23, 380), (-17, 480), (-12, 620), (-9, 760), (-12, 620), (-18, 460), (-25, 340)))]),
    # A lock turns, then a heavy lid.
    # A brick drawn from its place, or pushed back.
    "box_brick": dict(seconds=0.42, swell=True, hits=[("scrape:scrape-1", -8, 1.3, 2600, 0.0, [(0.0, 0)])]),
    # A buckle knocked apart: the snap, and a dull thud under it.
    "buckle_break": dict(seconds=0.75, hits=[
        ("metal:wood_cracking_01", -9, 1.0, 9000, 0.0, [(0.0, 0)]), ("kimpact:impactPunch_heavy_001", -7, 0.6, 420, 0.0, [(0.0, 0)]), ("kimpact:impactSoft_heavy_002", -9, 0.55, 260, 0.05, [(0.01, 0)])]),
    # The key goes in, then the bolt gives.
    "box_unlock": dict(seconds=0.9, hits=[
        ("obj:key_open_02", -12, 0.95, 6000, 0.0, [(0.0, 0)]), ("krpg:metalLatch", -9, 0.75, 4500, 0.05, [(0.42, 0)])]),
    # A lid raised slowly on old hinges, and let down by hand.
    "box_open": dict(seconds=1.1, hits=[("krpg:creak2", -10, 0.85, 2600, 0.05, [(0.0, 0)])]),
    "box_shut": dict(seconds=0.6, hits=[
        ("metal:wood_close_01", -9, 0.9, 1800, 0.05, [(0.0, 0)]), ("krpg:metalLatch", -22, 0.7, 3500, 0.0, [(0.03, 0)])]),
}


def takes(mix):
    return sorted({row[0] for part in ("beds", "hits") for row in mix.get(part, ())})


def lowpass(a, hz):
    f = np.fft.rfftfreq(len(a), 1 / RATE)
    return np.fft.irfft(np.fft.rfft(a) / np.sqrt(1 + (f / hz) ** 6), len(a))


def trimmed(a):
    loud = np.abs(a) > np.abs(a).max() * 0.02
    return a[loud.argmax():len(a) - loud[::-1].argmax()]


def level(a, db):
    window = min(len(a), RATE // 20)
    return a * 10 ** (db / 20) / np.sqrt(np.convolve(a * a, np.ones(window) / window, "same").max())


def looped(a, length):
    """The take laid end to end with crossfades, so that the last sample runs into the first."""
    fade = min(RATE * 2, len(a) // 4)
    ramp = np.sqrt(np.linspace(0, 1, fade))
    count = max(1, int(np.ceil(length / (len(a) - fade))))
    step = length // count
    piece = a[:step + fade].copy()
    piece[:fade] *= ramp
    piece[-fade:] *= ramp[::-1]
    out = np.zeros(length)
    for k in range(count):
        np.add.at(out, (np.arange(len(piece)) + k * length // count) % length, piece)
    return out


def render(mix, read):
    """read(take) gives a take as mono samples. Returns samples by channels."""
    length = int(mix["seconds"] * RATE)
    out = np.zeros((length, 2))
    echo = np.zeros((length, 2))
    sides = lambda pan: np.array([np.sqrt((1 - pan) / 2), np.sqrt((1 + pan) / 2)])
    for k, (take, db, hz, pan) in enumerate(mix.get("beds", ())):
        a = lowpass(looped(np.roll(read(take), k * RATE * 7), length), hz)
        a *= 10 ** (db / 20) / np.sqrt((a * a).mean())
        out += a[:, None] * sides(pan)
    for take, db, speed, hz, wet, places in mix.get("hits", ()):
        a = trimmed(read(take))
        a = np.interp(np.arange(0, len(a) - 1, speed), np.arange(len(a)), a)
        if mix.get("swell"):
            a = np.resize(a, length)
            a = a / (np.sqrt(np.convolve(a * a, np.ones(RATE // 100) / (RATE // 100), "same")) + 1e-4)
            a = lowpass(a, hz) * np.sin(np.linspace(0, np.pi, length)) ** 2
        a = level(lowpass(np.pad(a, (0, RATE // 10)), hz), db)
        for at, pan in places:
            where = int(at * RATE) + np.arange(len(a))
            if not mix.get("stereo"):
                where, piece = where[where < length], a[:(where < length).sum()]
            else:
                where, piece = where % length, a
            for bus, share in ((out, 1 - wet * 0.6), (echo, wet)):
                np.add.at(bus, where, piece[:, None] * sides(pan) * share)
    if echo.any():
        rng = np.random.default_rng(7)
        tail = rng.standard_normal((length, 2)) * np.exp(-np.arange(length) / (RATE * 0.45))[:, None]
        tail /= np.sqrt((tail ** 2).sum(0))
        out += np.fft.irfft(np.fft.rfft(echo, axis=0) * np.fft.rfft(tail, axis=0), length, axis=0)
    return out if mix.get("stereo") else out.sum(1, keepdims=True)
