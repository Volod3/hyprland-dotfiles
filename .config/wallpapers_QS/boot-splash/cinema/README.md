# Фільм «Чорна діра»
Кадри рахує відеокарта з `scene.frag` (промені світла гнуться за Шварцшильдом) і `post.frag` (сяйво, плівкова крива).

    gcc -O2 shrender.c -o shrender -lEGL -lGLESv2 -lm
    ./shrender scene.frag post.frag 1920 1080 60 0 582 8 | ffmpeg -f rawvideo -pix_fmt rgb24 -s 1920x1080 -r 60 -i - -vf fade=in:0:14 -c:v libx264 -crf 20 -pix_fmt yuv420p ../../bg_welcome/intro.mp4

`still.frag` — нерухома камера для заставки Plymouth (`-3…3 с`, друга половина замикається в коло), `make_frames.py` пакує кадри.
Встановити заставку: `sudo ../install`, повернути як було: `sudo ../install remove`.
