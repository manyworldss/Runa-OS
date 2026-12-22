"""Three sounds for Runa, made from scratch: one family, one key (A), one material
(a fingertip on a small stone bowl). Nothing sampled."""
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, fftconvolve
SR = 44100
rng = np.random.default_rng(22)
# Each mode: times the note, how loud, how long it rings (s). Upper ones die first, so it
# starts with a touch and ends as a plain, round note.
MODES = [(1.0, 1.0, .34), (2.0, .16, .20), (3.01, .10, .09), (4.6, .05, .045)]

def touch(f, level=1.0, ring=1.0, length=1.6):
    t = np.arange(int(length * SR)) / SR
    y = np.zeros_like(t)
    for k, a, d in MODES:
        for cents in (-2.5, 2.5):  # two very slightly apart: warmth, not a beep
            y += .5 * a * np.sin(2 * np.pi * f * k * 2 ** (cents / 1200) * t) * np.exp(-t / (d * ring))
    a = int(.005 * SR)             # 5 ms to come in, so there's no click
    y[:a] *= .5 - .5 * np.cos(np.pi * np.arange(a) / a)
    n = rng.normal(size=int(.02 * SR)) * np.exp(-np.arange(int(.02 * SR)) / (.004 * SR))
    n = sosfilt(butter(2, [900, 3200], 'band', fs=SR, output='sos'), n)
    y[:len(n)] += .10 * n          # the fingertip
    return level * y

def mix(parts, length):
    out = np.zeros(int(length * SR))
    for at, y in parts:
        i = int(at * SR); m = min(len(y), len(out) - i); out[i:i + m] += y[:m]
    return out

def room(y, wet=.10):
    t = np.arange(int(.5 * SR)) / SR
    ir = rng.normal(size=len(t)) * np.exp(-t / .11)
    ir = sosfilt(butter(2, 2600, 'low', fs=SR, output='sos'), ir); ir[:int(.012 * SR)] = 0
    ir /= np.sqrt((ir ** 2).sum())
    return y + wet * fftconvolve(y, ir)[:len(y)]

def finish(y, rms_db=-25):
    f = int(.12 * SR); y = y.copy(); y[-f:] *= np.linspace(1, 0, f) ** 2
    w = int(.2 * SR); loud = max(np.sqrt((y[i:i + w] ** 2).mean()) for i in range(0, len(y) - w, w // 4))
    return y * 10 ** (rms_db / 20) / loud

B4, Cs5, E5, A4, A5 = 493.88, 554.37, 659.26, 440.0, 880.0
sounds = {
    # Caught: a quick low touch, then the note.
    'added': (mix([(0, touch(B4, .45, .5)), (.055, touch(E5, .9, .8))], .75), -24),
    # Put down for good: up a fourth, and home.
    'finished': (mix([(0, touch(E5, .7, .7)), (.115, touch(A5, .75, 1.0)), (.115, touch(A4, .35, 1.3))], 1.15), -24),
    # Each piece lands (Runway's own timing for three: 110 ms apart), then it settles.
    'runway': (mix([(0, touch(E5, .7, .45)), (.11, touch(Cs5, .75, .45)), (.22, touch(B4, .8, .5)),
                    (.40, touch(A4, .75, 1.5)), (.415, touch(Cs5, .42, 1.4)), (.43, touch(E5, .40, 1.4))], 1.7), -24),
}
for name, (y, db) in sounds.items():
    y = finish(room(y), db)
    pk = np.abs(y).max()
    wavfile.write(f'{name}.wav', SR, (np.clip(y, -1, 1) * 32767).astype(np.int16))
    e = np.abs(y); last = np.nonzero(e > pk * .03)[0][-1] / SR
    sp = np.abs(np.fft.rfft(y * np.hanning(len(y)))); fr = np.fft.rfftfreq(len(y), 1 / SR)
    top = [round(float(fr[i])) for i in np.argsort(sp)[::-1][:400] if fr[i] > 50]
    seen = []
    for f in top:
        if all(abs(f - s) > 25 for s in seen): seen.append(f)
    print(f'{name:9} peak {20*np.log10(pk):5.1f} dB  heard for {last:.2f} s  main notes {seen[:4]}  first sample {y[0]:.4f} last {y[-1]:.5f}')
