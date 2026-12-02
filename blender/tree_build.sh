#!/bin/bash
# Alle Spielbäume neu erzeugen: bash tree_build.sh  (Rinde: Poly Haven bark_brown_02/pine_bark, Blätter: island_tree_02 – CC0)
set -e
cd "$(dirname "$0")"
T=/tmp/tree; O=../godot/assets/trees; mkdir -p $T $O
for n in bark_brown_02 pine_bark; do for k in diff nor_gl; do [ -f $T/${n}_${k}.jpg ] || curl -s -m 60 -o $T/${n}_${k}.jpg "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/$n/${n}_${k}_1k.jpg"; done; done
for n in island_tree_02_leaves_diff_1k island_tree_02_leaves_alpha_1k; do [ -f $T/$n.png ] || curl -s -m 60 -o $T/$n.png "https://dl.polyhaven.org/file/ph-assets/Models/png/1k/island_tree_02/$n.png"; done
python3 - <<'P'
from PIL import Image
for a,b in [('bark_brown_02','bark'),('pine_bark','pine')]:
  for k,s in [('diff','diff'),('nor_gl','nor')]:
    Image.open(f'/tmp/tree/{a}_{k}.jpg').convert('RGB').resize((512,512),Image.LANCZOS).save(f'/tmp/tree/{b}_{s}.jpg',quality=90)
P
python3 twig_cards.py $T/island_tree_02_leaves_diff_1k.png $T/island_tree_02_leaves_alpha_1k.png $T
rm -f $O/*.glb
for i in 1 2 3; do
  python3 tree_gen.py laub $i $O/oak_$i.glb $T | grep -E "^export|rror" || true
  python3 tree_gen.py nadel $i $O/pine_$i.glb $T | grep -E "^export|rror" || true
  python3 tree_gen.py laub $i $O/oak_${i}_lod.glb $T lod | grep -E "^export|rror" || true
  python3 tree_gen.py nadel $i $O/pine_${i}_lod.glb $T lod | grep -E "^export|rror" || true
done
for i in 1 2; do python3 tree_gen.py tot $((i+20)) $O/dead_$i.glb $T | grep -E "^export|rror" || true; done
