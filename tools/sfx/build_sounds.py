# Baut aus den ElevenLabs-Takes (assets/sfx/takes) die spielfertigen Sounds (assets/sfx/<key>.ogg).
# Anderen Take nehmen: in PICKS die Nummer aendern, "py tools/sfx/build_sounds.py <key>" starten, Datei neu hochladen,
# ID in src/shared/Config/Global.luau eintragen. Ohne Namen baut das Skript alles neu.
# Braucht numpy, scipy, soundfile und ffmpeg (Pfad in der Umgebungsvariable FFMPEG oder im PATH).
import json
import os
import subprocess
import sys
import tempfile
from math import gcd

import numpy as np
import soundfile as sf
from scipy.ndimage import maximum_filter1d, uniform_filter1d
from scipy.signal import butter, resample_poly, sosfiltfilt

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "sfx")
TAKES = os.path.join(OUT, "takes")
FFMPEG = os.environ.get("FFMPEG", "ffmpeg")
SR = 44100

# key -> (Art, Take). once: einmal, loop: nahtlose Schleife, song: Musik im Takt geschleift, film: Musik ohne Schleife
PICKS = {
    # Oberflaeche
    "uiClick": ("once", "uiClick_1"), "uiOpen": ("once", "uiOpen_2"), "uiClose": ("once", "uiClose_1"), "buy": ("once", "buy_1"),
    "upgrade": ("once", "upgrade_1"), "gems": ("once", "gems_2"), "denied": ("once", "denied_1"), "stepOk": ("once", "stepOk_1"),
    "hintPing": ("once", "hintPing_1"), "timeTick": ("once", "timeTick_1"), "timeUp": ("once", "timeUpB_1"), "timeStart": ("mix", "timeStart_1"),
    # Teppich
    "spray": ("loop", "waterLoop_2"), "soapPour": ("cut", "soapLoop_3"), "squeegeeLoop": ("loop", "squeegeeLoop_1"), "foamPlop": ("once", "foamPlopB_3"),
    "mudPop": ("once", "mudPop_1"), "unroll": ("once", "unroll_3"), "rollUp": ("once", "rollUp_2"), "grab": ("once", "grab_3"),
    "carpetThud": ("once", "carpetThud_1"), "allClean": ("once", "allClean_1"), "sale": ("once", "sale_2"), "conveyor": ("once", "conveyor_1"),
    # Ereignisse
    "questDone": ("once", "questDone_1"), "rareFound": ("once", "rareFound_1"), "eventStart": ("once", "eventStart_2"), "confetti": ("once", "confetti_3"),
    "sparkleTrail": ("once", "sparkleTrail_3"), "tada": ("once", "tada_1"), "cheer": ("once", "cheer_1"), "crowdWow": ("once", "crowdWow_1"),
    "kidsLaugh": ("once", "kidsLaugh_2"), "aww": ("once", "aww_1"), "newsJingle": ("once", "newsJingle_1"), "fireworks": ("once", "fireworks_2"),
    "buildUp": ("once", "buildUp_3"), "foamParty": ("once", "foamParty_1"),
    # Maeuse, Maschinen, Umgebung
    "mouseSqueak": ("once", "mouseSqueak_2"), "mousePoof": ("once", "mousePoof_1"), "mouseRun": ("loop", "mouseRun_1"), "robotLoop": ("loop", "robotLoop_1"),
    "robotBeep": ("once", "robotBeep_1"), "droneLoop": ("loop", "droneLoopB_1"), "forkliftLoop": ("loop", "forkliftLoop_1"), "forkliftBeep": ("once", "forkliftBeep_1"),
    "craneLoop": ("loop", "craneLoop_1"), "washerLoop": ("loop", "washerLoop_1"), "washerDone": ("once", "washerDone_1"), "fountainLoop": ("loop", "fountainLoop_1"),
    "ambYard": ("loop", "ambYard_1"), "ambHall": ("loop", "ambHall_1"),
    # Film
    "truckArrive": ("once", "truckArrive_2"), "truckDump": ("once", "truckDump_2"), "truckHorn": ("once", "truckHorn_1"), "truckReverse": ("once", "truckReverse_1"),
    "avalanche": ("once", "avalanche_2"), "dustCloud": ("once", "dustCloud_1"), "birdsFly": ("once", "birdsFly_1"), "scooterLoop": ("loop", "scooterLoop_1"),
    "scooterStop": ("once", "scooterStop_2"), "scooterHorn": ("once", "scooterHorn_1"), "gateOpen": ("once", "gateOpen_2"), "lightsOn": ("once", "lightsOn_1"),
    "titleHit": ("once", "titleHit_1"), "toothbrushHero": ("once", "toothbrushHero_1"), "carpetGlow": ("loop", "carpetGlow_1"), "whoosh": ("once", "whoosh_2"),
    "boing": ("once", "boing_1"), "uhOh": ("once", "uhOh_1"), "churchBells": ("once", "churchBells_1"), "opaSneeze": ("once", "opaSneeze_3"),
    "opaRun": ("once", "opaRun_1"), "counterRattle": ("once", "counterRattle_1"), "phoneRing": ("once", "phoneRing_3"),
    # Musik
    "musicMain": ("film", "teenLofi_1"), "musicMain2": ("film", "teenHouse_1"), "musicMain3": ("film", "teenJazz_1"),
    "musicMain4": ("film", "teenSynth_1"), "musicMain5": ("film", "teenTrap_1"), "musicGolden": ("song", "teenFunk_1"),
    "musicFoam": ("song", "teenPhonk_1"), "musicMice": ("song", "teenSneak_1"), "musicRush": ("song", "teenDnb_1"),
    "musicWaltz": ("film", "musicWaltz_1"), "musicFilm": ("film", "teenFilm_1"),
}
FRONT = {"musicFilm": 2.105}  # Sekunden, die vorne wegfallen (der Drop faellt dann auf den Beginn der Rollerfahrt)

def read(name):
    y, sr = sf.read(os.path.join(TAKES, name + ".mp3"), always_2d=True)
    if sr != SR:
        g = gcd(sr, SR)
        y = resample_poly(y, SR // g, sr // g, axis=0)
    return y


def loud(y):
    """RMS der lauten Teile in dB; ein Hochpass nimmt das Rumpeln aus der Messung"""
    m = sosfiltfilt(butter(2, 120, "hp", fs=SR, output="sos"), y.mean(axis=1))
    n = SR // 20
    if len(m) < n:
        return 20 * np.log10(np.sqrt((m ** 2).mean()) + 1e-9)
    env = np.sqrt((m[: len(m) // n * n].reshape(-1, n) ** 2).mean(axis=1) + 1e-14)
    db = 20 * np.log10(env)
    return float(20 * np.log10(np.sqrt((env[db > db.max() - 14] ** 2).mean())))


def limit(y, ceiling=0.84):
    need = np.maximum(1.0, np.abs(y).max(axis=1) / ceiling)
    n = SR // 500
    hold = maximum_filter1d(need, size=2 * n + 1)
    release = maximum_filter1d(need, size=SR // 25 + 1)
    gain = 1 / uniform_filter1d(np.maximum(hold, 1 + (release - 1) * 0.5), size=2 * n + 1)
    return np.clip(y * gain[:, None], -0.94, 0.94)


def level(y, target):
    peak = 20 * np.log10(np.abs(y).max() + 1e-9)
    return limit(y * 10 ** (min(target - loud(y), 5.5 - peak, 46) / 20))


def fade(y, start, end):
    a, b = int(start * SR), int(end * SR)
    y = y.copy()
    y[:a] *= np.linspace(0, 1, a)[:, None]
    y[-b:] *= (np.linspace(1, 0, b) ** 1.5)[:, None]
    return y


def trim(y):
    n = SR // 200
    env = np.abs(y).max(axis=1)[: len(y) // n * n].reshape(-1, n).max(axis=1)
    db = 20 * np.log10(env + 1e-9)
    a = max(0, np.where(db > db.max() - 42)[0][0] * n - SR // 250)
    b = min(len(y), (np.where(db > db.max() - 48)[0][-1] + 1) * n + int(SR * 0.03))
    y = y[a:b]
    return fade(y, min(0.002, len(y) / SR / 8), min(0.03, len(y) / SR / 4))


def seamless(y, seconds):
    x = int(SR * seconds)
    t = np.linspace(0, np.pi / 2, x)[:, None]
    out = y[x:].copy()
    out[-x:] = y[len(y) - x:] * np.cos(t) + y[:x] * np.sin(t)
    return out


def beat_loop(y):
    """Schleife im Takt: die Laenge, bei der Rhythmus und Harmonie dem Anfang am aehnlichsten sind"""
    m, hop, size = y.mean(axis=1), 441, 4096
    count = (len(m) - size) // hop
    f = np.fft.rfftfreq(size, 1 / SR)
    edges = np.geomspace(80, 8000, 41)
    band = [np.where((f >= a) & (f < b))[0] for a, b in zip(edges[:-1], edges[1:])]
    pitch = np.round(12 * np.log2(np.maximum(f, 1) / 440)).astype(int) % 12
    use = (f > 110) & (f < 2500)
    tone, chroma = np.zeros((count, 40)), np.zeros((count, 12))
    for i in range(count):
        s = np.abs(np.fft.rfft(m[i * hop: i * hop + size] * np.hanning(size)))
        tone[i] = [s[k].sum() for k in band]
        chroma[i] = np.bincount(pitch[use], weights=s[use], minlength=12)
    tone = np.log1p(tone * 10)
    flux = np.maximum(0, np.diff(tone, axis=0, prepend=tone[:1])).sum(axis=1)
    chroma /= np.linalg.norm(chroma, axis=1, keepdims=True) + 1e-6
    w, best = 600, None

    def alike(a, b):
        a, b = a - a.mean(axis=0), b - b.mean(axis=0)
        return float((a * b).sum() / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-9))

    for start in (0, 100, 200, 400):
        rows = sorted(((alike(flux[start:start + w], flux[start + n:start + n + w]), n) for n in range(int(count * 0.72), count - w - start)), reverse=True)
        for r, n in rows[:60]:
            c = float((chroma[start:start + w] * chroma[start + n:start + n + w]).sum(axis=1).mean())
            score = r + 0.8 * c + 0.7 * alike(tone[start:start + w], tone[start + n:start + n + w])
            if best is None or score > best[0]:
                best = (score, start * hop, n * hop, r)
    _, start, n, rhythm = best
    # auf Samples genau: Kreuzkorrelation der ersten 1.5 s
    a, span = m[start:start + int(1.5 * SR)], SR // 50
    b = m[start + n - span:start + n - span + len(a) + 2 * span]
    size = 1 << int(np.ceil(np.log2(len(a) + len(b))))
    n += int(np.argmax(np.fft.irfft(np.fft.rfft(b, size) * np.conj(np.fft.rfft(a, size)), size)[: len(b) - len(a)])) - span
    x = min(SR // 2, len(y) - start - n)
    t = np.linspace(0, np.pi / 2, x)[:, None]
    out = y[start:start + n].copy()
    out[:x] = y[start + n:start + n + x] * np.cos(t) + y[start:start + x] * np.sin(t)
    print(f"    Schleife {n / SR:.2f} s, Rhythmus passt zu {rhythm:.0%}")
    return out


def build(key):
    kind, take = PICKS[key]
    y = read(take)
    if kind == "loop":
        return level(seamless(y, 1.5 if len(y) > 7.5 * SR else 0.35), -24)
    if kind == "song":
        return level(beat_loop(y), -19)
    if kind == "film":
        return level(fade(y[int(FRONT.get(key, 0) * SR):], 0.004, 0.3), -19)
    if kind == "cut":  # Seifenguss: 1.35 s aus der Schleife
        a = int(1.25 * SR)
        return level(fade(np.concatenate([y, y])[a:a + int(1.35 * SR)], 0.02, 0.4), -17)
    if kind == "mix":  # Startpfiff und Glocke
        a, b = level(trim(y), -17), level(trim(read("hintPing_1")), -17)
        at = int(0.72 * SR)
        out = np.zeros((at + len(b), 2))
        out[: len(a)] += a
        out[at:] += b
        return level(out, -17)
    return level(trim(y), -17)


def write(key, y, quality="5"):
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "a.wav")
        sf.write(wav, y, SR, subtype="PCM_16")
        path = os.path.join(OUT, key + ".ogg")
        subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-i", wav, "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", quality, path], check=True)
    print(f"{key:16s} {len(y) / SR:7.2f} s  laut {loud(y):6.1f} dB  {os.path.getsize(path) // 1024} KB")


if __name__ == "__main__":
    want = sys.argv[1:]
    for key in want or PICKS:
        if key in PICKS:
            write(key, build(key))
