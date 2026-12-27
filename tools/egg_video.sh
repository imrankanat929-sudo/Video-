#!/bin/bash
# Видео сцены яйца со звуками из sounds/: tools/egg_video.sh <новая папка в out> <яйцо> <вид> <фон.png>
# Lune 0.8.9 под нагрузкой иногда зависает на записи файлов, поэтому timeout и повтор.
cd "$(dirname "$0")/.." || exit 1
d=out/$1
mkdir -p out && mkdir "$d" || exit 1 # только новая папка: старые кадры не перемешаются
cp "$4" "$d/bg.png" || exit 1
for try in 1 2 3; do timeout 20 lune run tests/client_test "$d" scene "$2" "$3" && break; done
for k in 0 1 2; do node tools/preview.mjs "$d" scene bg.png $k 3 & done; wait
python3 - "$d" <<'P'
import json, os, subprocess, sys
d = sys.argv[1]
sounds = [q for q in json.load(open(d + "/sounds.json")) if os.path.exists(f"sounds/{q['name']}.ogg")]
inputs = [x for q in sounds for x in ("-i", f"sounds/{q['name']}.ogg")]
chain = [f"[{i + 1}:a]adelay={int(q['at'] * 1000)}:all=1[a{i}]" for i, q in enumerate(sounds)]
mix = "".join(f"[a{i}]" for i in range(len(sounds))) + f"amix=inputs={len(sounds)}:normalize=0,alimiter=limit=0.9,apad[o]"
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "30", "-i", d + "/f_%04d.jpg", *inputs,
    "-filter_complex", ";".join(chain + [mix]), "-map", "0:v", "-map", "[o]", "-shortest", "-c:v", "libx264", "-crf", "20",
    "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k", d + "/v.mp4"], check=True)
P
