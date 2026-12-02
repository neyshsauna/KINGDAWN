#!/bin/bash
# Alle Poly-Haven-Fotomodelle für das Spiel neu erzeugen (CC0): bash ph_build.sh
set -e
cd "$(dirname "$0")"
O=../godot/assets/nature_real; P=/tmp/phm
python3 ph_get.py $P fern_02 flower_empodium weed_plant_02 dandelion_01 nettle_plant shrub_02 shrub_04 rock_moss_set_02 stone_01 rock_07 rock_09 dead_tree_trunk tree_stump_01
rm -rf $O; mkdir -p $O
run(){ python3 ph_prep.py $P/$1/$1_1k.gltf $O/$1.glb $2 ${@:3} 2>&1 | grep -E "^export|Error|Traceback|WARNUNG" || true; }
run fern_02 1500 split; run flower_empodium 800 split; run weed_plant_02 1200 split; run dandelion_01 1200 split
run nettle_plant 1500 split; run shrub_02 4500 split; run shrub_04 4500 berries
run rock_moss_set_02 1500 split
run stone_01 1500; run rock_07 2500; run rock_09 2500; run dead_tree_trunk 3000; run tree_stump_01 1500
