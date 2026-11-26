#!/bin/bash
# fp.sh name "env-args" views
cd /home/claude/kingdawn/godot
export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json
timeout 1500 xvfb-run -a -s "-screen 0 1280x720x24" /tmp/claude-0/godot/Godot_v4.5.1-stable_linux.x86_64 --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 1280x720 -- --shot=/tmp/claude-0/godot/$1 ${2:+--env=$2} ${3:+--views=$3} > /tmp/$1.log 2>&1
grep -E "SCRIPT|SHADER|Parse" /tmp/$1.log | head -5
