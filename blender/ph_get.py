"""Poly-Haven-Modelle (CC0) als glTF 1k herunterladen: python3 ph_get.py <ziel> name1 name2 …
Legt <ziel>/<name>/<name>_1k.gltf mit .bin und Texturen an (Pfadstruktur wie in der glTF-Datei)."""
import json, os, subprocess, sys
dst = sys.argv[1]
for name in [a for a in sys.argv[2:] if a != "-f"]:
    d = os.path.join(dst, name)
    if os.path.exists(os.path.join(d, name + "_1k.gltf")) and "-f" not in sys.argv:
        continue
    os.makedirs(d, exist_ok=True)
    info = json.loads(subprocess.run(["curl", "-s", "-m", "30", "https://api.polyhaven.com/files/" + name], capture_output=True, text=True).stdout)
    g = info["gltf"]["1k"]["gltf"]
    files = {name + "_1k.gltf": g["url"]}
    files.update({k: v["url"] for k, v in g["include"].items()})
    # Alpha liegt bei Poly Haven nur im .blend-Paket: für Blätter dazuholen (ph_prep packt es in die Farbtextur)
    for k, v in info.get("blend", {}).get("1k", {}).get("blend", {}).get("include", {}).items():
        if "alpha" in k or "opacity" in k: files["textures/" + k.split("/")[-1]] = v["url"]
    for rel, url in files.items():
        p = os.path.join(d, rel); os.makedirs(os.path.dirname(p), exist_ok=True)
        subprocess.run(["curl", "-s", "-m", "180", "-o", p, url], check=True)
    print("ok", name)
