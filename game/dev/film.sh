#!/bin/bash
# bash dev/film.sh <every> name:view ...   -> dev/film/<name>_<view>.jpg strips and .gif
cd "$(dirname "$0")/.."; mkdir -p dev/film; touch dev/film/.gdignore; E=$1; shift
one(){ n=${2%%:*}; v=${2##*:}; timeout 100 /d/Programs/Godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --fixed-fps 30 res://main.tscn -- --dev film $n $v $1 easy 2>&1 | grep -A2 "SCRIPT ERR" | head -6
../tools/.venv/Scripts/python - $n $v $1 <<'P'
import sys,glob
from PIL import Image
n,v,e=sys.argv[1:]; I=[Image.open(f).convert('RGB') for f in sorted(glob.glob(f'dev/film/{n}_{v}_??.png'))]; w,h=I[0].size; S=Image.new('RGB',(w*8,h*3))
for i,m in enumerate(I[:24]): S.paste(m,((i%8)*w,(i//8)*h))
S.thumbnail((2000,2000)); S.save(f'dev/film/{n}_{v}.jpg',quality=88); I[0].save(f'dev/film/{n}_{v}.gif',save_all=True,append_images=I[1:],duration=int(e)*33,loop=0)
P
}
export -f one; printf '%s\n' "$@" | xargs -P 2 -I{} bash -c "one $E {}"
