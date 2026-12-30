#!/usr/bin/env python3
"""«Зоряні гори»: короткі уривки «Pulsewidth» (Aphex Twin, Selected Ambient Works 85–92) для фільму входу (в усіх темах), теми «Зоряні гори» й її «неба-платівки».

Музика належить автору й лейблу R&S Records, тож у репозиторії лише цей скрипт: він бере офіційний запис з каналу лейбла
і ріже уривки в sounds/original/mountains/ — тільки для цього комп'ютера. Без них грають власні звуки теми (sounds/mountains).
Потрібні yt-dlp і ffmpeg.      sfx_mountains.py [уже завантажений файл]

Біт у треці вступає на 24.34 с; крок — 0.5026 с. Фільм входу показує привітання на 5.85 с — уривок починається рівно на стільки раніше.
"""
import os
import subprocess
import sys
import tempfile

URL = "https://www.youtube.com/watch?v=wQyZ0Rn3xRI"
OUT = os.path.expanduser("~/.config/wallpapers_QS/sounds/original/mountains")
KICK, BEAT = 24.34, 0.50263


def cut(src, name, start, dur, fi, fo, gain="-5.5dB"):
    af = f"volume={gain},afade=t=in:d={fi}:curve=hsin,afade=t=out:st={dur - fo}:d={fo}:curve=qsin,alimiter=limit=0.9:level=false"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", f"{start:.4f}", "-t", f"{dur:.4f}", "-i", src, "-af", af,
                    "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "6", f"{OUT}/{name}.ogg"], check=True)


def main():
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as t:
        src = sys.argv[1] if len(sys.argv) > 1 else t + "/src"
        if len(sys.argv) < 2:
            subprocess.run(["yt-dlp", "-q", "-f", "bestaudio", "-o", src, URL], check=True, timeout=180)
        cut(src, "intro", KICK - 5.85, 5.85 + BEAT * 16, 0.9, BEAT * 5)           # фільм входу: біт — разом із привітанням
        cut(src, "welcome", KICK - BEAT * 2, BEAT * 13, 0.5, BEAT * 4)            # вхід без фільму
        cut(src, "theme", KICK - BEAT * 2, BEAT * 13, 0.5, BEAT * 4)              # увімкнули тему
        cut(src, "disc", KICK - 0.012, BEAT * 64, 0.004, 0.004)                   # платівка: 16 тактів, що замикаються в коло
    print("готово:", OUT)


if __name__ == "__main__":
    main()
