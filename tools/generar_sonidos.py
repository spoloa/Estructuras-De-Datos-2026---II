"""Genera los efectos de sonido nuevos (escopeta, bazuca, dash y bomba de humo).

Uso (desde la carpeta del proyecto):   python tools/generar_sonidos.py
Necesita numpy y scipy. Escribe los .wav en assets/sfx (mono, 16 bits, 22050 Hz, igual que
los demás efectos). Si algún sonido no te gusta, cambia los números de su función y vuelve
a ejecutarlo: Godot lo vuelve a importar solo.
"""
import os
import wave

import numpy as np
from scipy import signal

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx")
rng = np.random.default_rng(7)  # semilla fija: siempre salen los mismos sonidos


def t_axis(seconds):
    return np.arange(int(SR * seconds)) / SR


def noise(seconds):
    return rng.uniform(-1.0, 1.0, int(SR * seconds))


def lowpass(x, cutoff, order=3):
    b, a = signal.butter(order, cutoff / (SR / 2), "low")
    return signal.lfilter(b, a, x)


def highpass(x, cutoff, order=3):
    b, a = signal.butter(order, cutoff / (SR / 2), "high")
    return signal.lfilter(b, a, x)


def bandpass(x, low, high, order=3):
    b, a = signal.butter(order, [low / (SR / 2), high / (SR / 2)], "band")
    return signal.lfilter(b, a, x)


def decay(t, tau, attack=0.002):
    """Entra rápido (attack) y se apaga exponencialmente (tau)."""
    return np.minimum(t / attack, 1.0) * np.exp(-t / tau)


def sweep(t, f_start, f_end, tau_sweep):
    """Seno cuya frecuencia baja (o sube) de f_start a f_end."""
    freq = f_end + (f_start - f_end) * np.exp(-t / tau_sweep)
    return np.sin(2 * np.pi * np.cumsum(freq) / SR)


def place(base, x, start):
    """Suma el sonido x dentro de base a partir del segundo start."""
    i = int(start * SR)
    n = min(len(x), len(base) - i)
    if n > 0:
        base[i:i + n] += x[:n]


def finish(x, name, peak=0.85):
    x = np.tanh(x * 1.4)                      # saturación suave: más "cuerpo", sin recortes feos
    x = x / np.max(np.abs(x)) * peak
    fade = int(SR * 0.01)
    x[-fade:] *= np.linspace(1, 0, fade)      # evita el "clic" al final
    data = (x * 32767).astype(np.int16)
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("escrito", os.path.normpath(path), "%.2f s" % (len(x) / SR))


def shotgun():
    """Estampido grave y ancho + eco + el 'chac-chac' de recargar la corredera."""
    t = t_axis(0.8)
    boom = sweep(t, 140, 45, 0.05) * decay(t, 0.10) * 1.0
    blast = lowpass(noise(0.8), 5500) * decay(t, 0.045) * 1.1
    crack = bandpass(noise(0.8), 1500, 5000) * decay(t, 0.018) * 0.8
    tail = lowpass(noise(0.8), 1300) * decay(t, 0.20, 0.01) * 0.35
    x = boom + blast + crack + tail
    for start, gain in ((0.38, 0.30), (0.49, 0.26)):    # los dos clics de la corredera
        tc = t_axis(0.09)
        click = bandpass(noise(0.09), 1800, 5500) * decay(tc, 0.012, 0.0005)
        click += np.sin(2 * np.pi * 780 * tc) * decay(tc, 0.018, 0.0005) * 0.5
        place(x, click * gain, start)
    finish(x, "shotgun.wav")


def bazooka():
    """Golpe sordo de lanzamiento + silbido del motor del cohete que se aleja."""
    t = t_axis(1.1)
    thump = sweep(t, 170, 32, 0.07) * decay(t, 0.13) * 1.1
    pop = lowpass(noise(1.1), 2500) * decay(t, 0.05) * 0.8
    motor_env = np.minimum(t / 0.10, 1.0) * np.exp(-t / 0.42)
    flutter = 1 + 0.35 * np.sin(2 * np.pi * 34 * t)
    motor = lowpass(noise(1.1), 1100) * motor_env * flutter * 0.9
    hiss = highpass(noise(1.1), 2500) * np.minimum(t / 0.06, 1.0) * np.exp(-t / 0.20) * 0.30
    rumble = lowpass(noise(1.1), 220, 2) * decay(t, 0.50, 0.02) * 1.4
    finish(thump + pop + motor + hiss + rumble, "bazooka.wav")


def dash():
    """Un 'fiuuum' corto de aire."""
    t = t_axis(0.30)
    n = noise(0.30)
    low = lowpass(n, 900)
    high = bandpass(n, 1800, 6000)
    mix = np.clip(t / 0.30, 0, 1)                      # empieza grave y termina agudo
    body = low * (1 - mix) + high * mix
    env = np.sin(np.pi * np.clip(t / 0.30, 0, 1)) ** 1.5
    finish(body * env, "dash.wav", 0.7)


def smoke():
    """'Puf' de bomba de humo: soplido, pequeño estallido y niebla que se disipa."""
    t = t_axis(0.65)
    whoosh = bandpass(noise(0.65), 600, 3500) * np.sin(np.pi * np.clip(t / 0.18, 0, 1)) ** 2 * (t < 0.18)
    puff_t = np.clip(t - 0.06, 0, None)
    puff = lowpass(noise(0.65), 2200) * decay(puff_t, 0.11, 0.004) * (t >= 0.06) * 1.2
    pop = sweep(puff_t, 260, 70, 0.04) * decay(puff_t, 0.07) * (t >= 0.06) * 0.8
    fog = highpass(noise(0.65), 3200) * np.sin(np.pi * np.clip((t - 0.08) / 0.5, 0, 1)) ** 2 * 0.25
    finish(whoosh * 0.7 + puff + pop + fog, "smoke.wav", 0.8)


if __name__ == "__main__":
    shotgun()
    bazooka()
    dash()
    smoke()
