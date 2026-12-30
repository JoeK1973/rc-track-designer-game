"""Records the race announcer's calls (assets/audio/calls): each car's number as
it's let go at a heat's start, and "Car 3 finished". See race_voice.gd for why.

The voice is Kokoro's "Fable" (Joe's pick): https://huggingface.co/hexgrad/Kokoro-82M,
Apache 2.0. In an empty folder, not in this repository:

    python -m venv env
    env/Scripts/python -m pip install kokoro-onnx soundfile
    (kokoro-v1.0.onnx and voices-v1.0.bin into model/, from the release
     "model-files-v1.0" of https://github.com/thewh1teagle/kokoro-onnx)
    env/Scripts/python <this file> model <the game>/assets/audio/calls [a folder for .wav copies]

Put right by hand here: Fable's "six" starts with a weak s, so it gets the one from
his "seven", a little harder; and the voice adds thumps and clicks after some
words, so each is cut where the word itself ends.
"""
import os
import sys

import numpy as np
import soundfile as sf
from kokoro_onnx import Kokoro

WORDS = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
STEP = 0.01
S_GAIN = 1.35  # the s borrowed from "seven"

k = Kokoro(os.path.join(sys.argv[1], "kokoro-v1.0.onnx"), os.path.join(sys.argv[1], "voices-v1.0.bin"))
out = sys.argv[2]
copies = sys.argv[3] if len(sys.argv) > 3 else None
RATE = 24000


def raw(text):
    a, rate = k.create(text, voice="bm_fable", speed=1.0, lang="en-gb")
    assert rate == RATE
    a = np.asarray(a, dtype=np.float64).flatten()
    return a / np.abs(a).max()


def env(a, lo, hi):
    n = int(STEP * RATE)
    w = np.hanning(2 * n)
    f = np.fft.rfftfreq(2 * n, 1 / RATE)
    m = (f >= lo) & (f < hi)
    return np.array([np.sqrt((np.abs(np.fft.rfft(a[i:i + 2 * n] * w))[m] ** 2).sum()) for i in range(0, len(a) - 2 * n, n)])


def voice_of(a):
    return env(a, 60, 3500)


def hiss_of(a):
    return env(a, 3500, 11000)


def end_of(a, hissing):
    """The sample the word ends at. hissing: it ends in an s or a t."""
    v, h = voice_of(a), hiss_of(a)
    top = v.max()
    if hissing:
        last = int(np.where(h > 0.015 * top)[0][-1]) + 1
    else:
        # Where the voice first dies away for good (60 ms) after its loudest: all after that is noise.
        last = int(np.argmax(v))
        while last < len(v) - 6 and v[last:last + 6].max() > 0.05 * top:
            last += 1
    return min(len(a), int((last + 2) * STEP * RATE))


def s_of(a):
    """Where the s at the start rises, and where it hands over to the vowel."""
    h, low = hiss_of(a), env(a, 100, 1000)
    v = int(np.argmax(low > 0.25 * low.max()))
    p = int(np.argmax(h[:v]))
    on = int(np.argmax(h[:v] > 0.3 * h[p]))
    end = p
    while end < v and h[end] > 0.35 * h[p]:
        end += 1
    n = int(STEP * RATE)
    return on * n, end * n


def tidy(a, hissing, attack=0.004):
    a = a[:end_of(a, hissing)]
    first = np.where(np.abs(a) > 0.02 * np.abs(a).max())[0][0]
    a = a[max(0, first - int(0.003 * RATE)):].copy()
    n, m = int(attack * RATE), int(0.02 * RATE)
    a[:n] *= np.linspace(0, 1, n)
    a[-m:] *= np.cos(np.linspace(0, np.pi / 2, m)) ** 2
    return a


def level(clips, peak=0.9):
    """All as loud as each other, by the voice in them, and none clipped."""
    for name, a in clips.items():
        v = env(a, 100, 1000)
        clips[name] = a / np.sqrt((v[v > 0.2 * v.max()] ** 2).mean())
    most = max(np.abs(a).max() for a in clips.values())
    return {name: a * peak / most for name, a in clips.items()}


def six():
    a, seven = raw("Six."), raw("Seven.")
    on, end = s_of(seven)
    _, after = s_of(a)
    n = int(0.012 * RATE)
    s, rest = seven[on:end + n] * S_GAIN, a[after:]
    w = np.sin(np.linspace(0, np.pi / 2, n)) ** 2
    return np.concatenate([s[:-n], s[-n:] * (1 - w) + rest[:n] * w, rest[n:]])


def show(name, a):
    v, h = voice_of(a), hiss_of(a)
    top = v.max()
    both = np.maximum(v, h) / top
    # (a gap, then something quiet, at the very end: a stray noise got through)
    print("%-12s %.2f s, peak %.2f, ends: %s" % (name, len(a) / RATE, np.abs(a).max(), " ".join("%2d" % min(99, round(100 * x)) for x in both[-24:])))


os.makedirs(out, exist_ok=True)
clips = {}
for i, word in enumerate(WORDS):
    clips["%d" % (i + 1)] = tidy(six() if word == "six" else raw(word.capitalize() + "."), word in ("six", "eight"))
    clips["finished_%d" % (i + 1)] = tidy(raw("Car %s finished." % word), True)
for name, a in level(clips).items():
    show(name, a)
    sf.write(os.path.join(out, name + ".ogg"), a, RATE, format="OGG", subtype="VORBIS")
    if copies:
        os.makedirs(copies, exist_ok=True)
        sf.write(os.path.join(copies, name + ".wav"), a, RATE, subtype="PCM_16")
if copies:  # (every number a second apart, as in a heat, then every "finished")
    a = level(clips)
    line = [np.pad(a["%d" % n], (0, RATE - len(a["%d" % n]))) for n in range(1, 13)]
    line += [np.pad(a["finished_%d" % n], (0, 2 * RATE - len(a["finished_%d" % n]))) for n in range(1, 13)]
    sf.write(os.path.join(copies, "all.wav"), np.concatenate(line), RATE, subtype="PCM_16")
