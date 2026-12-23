#!/bin/bash
# bash dev/look.sh <out.jpg> <cols> <w|d|wd> shot...   screenshots of both renderers in one sheet (web and desktop run side by side)
cd "$(dirname "$0")/.."; O=$1; C=$2; R=$3; shift 3; GD=/d/Programs/Godot/Godot_v4.8-stable_win64_console.exe; T=dev/look; mkdir -p $T; touch $T/.gdignore; F=()
for r in $(echo $R | grep -o .); do
  a=(); [ $r = w ] && a=(--rendering-method gl_compatibility)
  ( OUT=$r timeout 150 $GD "${a[@]}" res://main.tscn -- --dev shots easy "$@" 2>&1 | grep -E "SCRIPT ERROR|SHADER ERROR|at: .*(gd|gdshader)|^ *[0-9]+ .*error" | head -12 ) &
  for s in "$@"; do F+=($T/${r}_$s.png); done
done; wait
../tools/.venv/Scripts/python - "$O" $C "${F[@]}" <<'P'
import sys,os
from PIL import Image
o,c,*f=sys.argv[1:]; c=int(c); w=1920//c; I=[Image.open(x).convert('RGB') for x in f if os.path.exists(x)]; h=w*9//16; S=Image.new('RGB',(w*c,h*-(-len(I)//c)))
for i,m in enumerate(I): S.paste(m.resize((w,h),1),((i%c)*w,(i//c)*h))
S.save(o,quality=88)
P
