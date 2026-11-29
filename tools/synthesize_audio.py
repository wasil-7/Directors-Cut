"""Original procedural arcade score and character stings; no external samples."""
from array import array
import math
from pathlib import Path
import random
import wave

OUT = Path(__file__).resolve().parents[1] / "client/assets/audio"
RATE = 22050
TAU = math.tau
rng = random.Random(73)


def write(name, samples, loop=False):
    peak = max(1.0, max(abs(x) for x in samples))
    data = array("h", (int(max(-0.99, min(0.99, x / peak * .88)) * 32767) for x in samples))
    with wave.open(str(OUT / (name + ".wav")), "wb") as file:
        file.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        file.writeframes(data.tobytes())


def note(buffer, start, duration, frequency, volume=.2, bright=False):
    first = int(start * RATE)
    count = min(int(duration * RATE), len(buffer) - first)
    for j in range(max(0, count)):
        t = j / RATE
        env = min(1, t / .006) * max(0, 1 - j / count) ** 1.8
        tone = math.sin(TAU * frequency * t)
        if bright:
            tone += .3 * math.sin(TAU * frequency * 2 * t) + .13 * math.sin(TAU * frequency * 3 * t)
        buffer[first + j] += tone * env * volume


def soundtrack():
    beat = 60 / 124
    samples = [0.0] * int(32 * beat * RATE)
    melody = [69,72,76,75,74,72,71,68,69,76,79,76,74,72,71,72]
    roots = [45,41,48,43,45,41,48,43]
    for bar, root in enumerate(roots):
        for b in range(4):
            at = (bar * 4 + b) * beat
            note(samples, at, beat * .7, 440 * 2 ** ((root - 69) / 12), .28, True)
            # Syncopated major/minor stabs and swung, short chip notes.
            for interval in [12,15 if bar % 4 == 0 else 16,19]:
                note(samples, at + beat * .52, beat * .22, 440 * 2 ** ((root + interval - 69) / 12), .045)
            for half in range(2):
                midi = melody[(bar * 8 + b * 2 + half) % len(melody)]
                note(samples, at + half * beat * .56, beat * .27, 440 * 2 ** ((midi - 69) / 12), .18, True)
            first = int(at * RATE)
            for j in range(min(int(.14 * RATE), len(samples) - first)):
                t = j / RATE
                kick = math.sin(TAU * (60 * t + .05 * (1 - math.exp(-t * 60)))) * math.exp(-t * 35)
                snare = rng.uniform(-1, 1) * math.exp(-t * 45) if b % 2 else 0
                samples[first + j] += .23 * kick + .085 * snare
            for half in range(2):
                first = int((at + half * beat / 2) * RATE)
                for j in range(min(int(.035 * RATE), len(samples) - first)):
                    samples[first + j] += rng.uniform(-1, 1) * math.exp(-j / RATE * 160) * .035
    write("battle_loop", samples, True)


def sting(name, seconds):
    result = []
    low = 0.0
    for i in range(int(seconds * RATE)):
        t = i / RATE
        u = t / seconds
        env = min(1, t / .009) * (1 - u) ** .65
        noise = rng.uniform(-1, 1)
        low = .96 * low + .04 * noise
        if name == "vader":
            sound = .65 * math.sin(TAU * 52 * t) + low * 3 * max(0, math.sin(math.pi * u)) + .2 * math.sin(TAU * 104 * t)
        elif name == "thanos":
            sound = sum(math.sin(TAU * f * t) * math.exp(-u * (n + 1)) / (n + 1) for n, f in enumerate([174,277,431,679])) + noise * math.exp(-t * 110) * 1.5
        elif name == "joker":
            f = 790 + 240 * math.sin(TAU * 7 * t)
            sound = (math.sin(TAU * f * t) + .5 * math.sin(TAU * f * 1.05946 * t)) * (.55 + .45 * math.sin(TAU * 12 * t))
        elif name == "voldemort":
            f = 310 * (1 - .55 * u)
            sound = .5 * math.sin(TAU * f * t) + .3 * math.sin(TAU * f * 1.414 * t) + .22 * (noise - low)
        elif name == "uno":
            f = 660 if u < .32 else 880
            sound = (math.sin(TAU * f * t) + .35 * math.sin(TAU * 2 * f * t)) * (.35 + .65 * abs(math.sin(TAU * 2.8 * u)))
        elif name.startswith("hero"):
            root = {"hero_iron_man": 440, "hero_batman": 196, "hero_luke": 330, "hero_harry": 660}.get(name, 440)
            f = root * (1 + .4 * u)
            sound = .65 * math.sin(TAU * f * t) + .25 * math.sin(TAU * f * 1.5 * t) + .15 * math.sin(TAU * f * 2 * t)
        elif name in ["victory", "defeat"]:
            step = min(3, int(u * 4))
            f = (440 * 2 ** (step / 4)) if name == "victory" else 260 * 2 ** (-step / 4)
            sound = math.sin(TAU * f * t) + .2 * math.sin(TAU * f * 2 * t)
        elif name == "play":
            sound = noise * math.exp(-t * 40) + .6 * math.sin(TAU * 160 * t) * math.exp(-t * 28)
        elif name == "draw":
            sound = .5 * (noise - low) * math.sin(math.pi * u) + .4 * math.sin(TAU * (210 + 500 * u) * t)
        else:
            f = {"ui_hover": 1240, "ui_click": 880, "ui_back": 440}.get(name, 180)
            sound = .7 * math.sin(TAU * f * (1 - u * .3) * t)
        result.append(math.tanh(sound) * env * .8)
    write(name, result)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    soundtrack()
    for name, seconds in {"ui_hover": .045, "ui_click": .1, "ui_back": .18, "uno": .8, "vader": 1.3, "thanos": 1.3, "joker": 1.0, "voldemort": 1.4, "play": .13, "draw": .22, "hero": .6, "hero_iron_man": .65, "hero_batman": .65, "hero_luke": .7, "hero_harry": .7, "victory": .9, "defeat": .9, "ability": .3}.items():
        sting(name, seconds)
    print("Original loop and 18 stings generated")
