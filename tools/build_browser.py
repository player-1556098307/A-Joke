"""Bundle native HTML and convert existing game art for on-demand HTTP delivery."""
import argparse
import gzip
import json
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import shutil
import subprocess

parser = argparse.ArgumentParser()
parser.add_argument("godot")
parser.add_argument("--project", type=Path, default=Path(__file__).resolve().parents[1])
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
cache = root / ".temp" / "html-qa"
out = root / "builds" / "A-Joke-Browser"
cache.mkdir(exist_ok=True, parents=True)
out.mkdir(exist_ok=True, parents=True)
catalog = cache / "catalog.json"
meshes = [cache/"garden.bin",cache/"sanctum.bin",cache/"motion.bin"]
if not catalog.exists() or not all(p.exists() for p in meshes) or any(p.stat().st_mtime > catalog.stat().st_mtime
                               for d in ("data", "resources", "ui", "assets/sky/heroes/actions", "assets/sky/profiles/cuts",
                                         "tools/browser_catalog.gd", "tools/court_mesh.gd", "tools/court_motion.gd",
                                         "core/sfx_manager.gd", "core/soundscape.gd", "core/battle_voices.gd")
                               for p in ([root/d] if d.endswith(".gd") else (root/d).rglob("*"))
                               if p.suffix in (".gd", ".tres", ".png") or p.name=="battle_status.json"):
    subprocess.run([args.godot, "--headless", "--path", args.project, "--log-file",
                    cache/"catalog.log", "--quit-after", "30", "res://tools/browser_catalog.tscn",
                    "--", catalog, cache], check=True)
for mesh in meshes:
    shutil.copyfile(mesh, out/mesh.name)
for name in ("sigils.svg", "mofeng.svg", "clear_ink.svg", "return_sigils.svg", "record_marks.svg"):
    shutil.copyfile(root/"assets/sky/court"/name, out/name)
for name in ("A-Joke-Serif.ttf", "A-Joke-Sans.ttf", "OFL.txt"):
    shutil.copyfile(root/"assets/sky/interface/fonts"/name, out/name)
data = json.loads(catalog.read_text("utf8"))
jobs = {}


def convert(source, target, *args):
    if not target.exists() or source.stat().st_mtime > target.stat().st_mtime:
        jobs[target] = [source, *args]


def image(path, name, width, quality=80):
    convert(root/path, out/(name+".webp"), "-vf", f"scale={width}:-1:flags=lanczos", "-quality", str(quality))


sky = root/"assets/sky"
image(sky/"interface/duelist_hands.png","duelist-hands",560,96)
shutil.copyfile(sky/"interface/duelist-cards.svg",out/"duelist-cards.svg")
image(sky/"interface/cloud_bridge.png","cloud-bridge",1536,92)
for key, width in [("slate",1024),("peaks",1920),("cloud",1280),("maple",1024)]:
    image(sky/"court"/(key+".png"),"court-"+key,width,90)
for key in ("invocations","rites","accents","techniques"):
    image(sky/"court"/(key+".png"),"fx-"+key,1024,91)
for src, name, width in [("atlas_land","sky",1152), ("nexus_icon","icon",96), ("tower_entry","tower",1152),
                         ("interface/celestial_title","title",576), ("interface/celestial_seals","seals",280),
                         ("gesture_icons","hands",624), ("interface/cel_chamber","chamber",1152),
                         ("gatekeeper","keeper",512)]:
    image(sky/(src+".png"),name,width)
for folder, width in [("heroes",928),("cast",928),("profiles",780),("stages",1280),("arts",768)]:
    for f in (sky/folder).glob("*.png"):
        if f.stem in ("grail_skills", "winter_skills", "cel_lifts", "spire_chasm", "wind_gorge"):
            continue
        if folder == "arts" and not (f.stem.endswith("_skills") or f.stem.startswith("cel_")):
            continue
        if folder == "stages" and (f.parent/"four"/f.name).exists():
            continue
        image(f, f.stem, 400 if f.stem=="ruined_blade" else width)
    if folder in ("stages", "heroes"):
        for f in (sky/folder/"four").glob("*.png"):
            image(f, f.stem, width)
for actor_id, action in data["rig"]["actions"].items():
    image(sky/"heroes/actions"/(actor_id+".png"), action["image"], 1024, 92)
for sheet in {v[0] for v in data["rig"]["victors"].values()}:
    image(sky/"heroes/actions"/(sheet+".png"), sheet, 1024, 92)
for cut in (sky/"profiles/cuts").glob("*.png"):
    image(cut, "cut-"+cut.stem, 1440, 91)
for key, entry in [*data["heroes"].items(), *((v["id"],v) for v in data["enemies"].values())]:
    path = entry.pop("portrait")
    if path:
        image(path.removeprefix("res://"), "face-"+key, 208)
        if key.startswith("enemy"):
            entry["portrait"] = True
for src in (root/"assets/audio/sfx").glob("*.wav"):
    if src.stem != "clockwork":
        convert(src, out/(src.stem+".mp3"), "-ar","32000","-ac","1","-b:a","80k")
for src in (root/"assets/audio/score").glob("*.ogg"):
    if src.stem != "dusk":
        convert(src, out/(src.stem+".mp3"), "-ar","48000","-ac","2","-b:a","160k")
data["lines"] = []
for src in sorted((root/"assets/audio/voice").glob("*.ogg")):
    data["lines"].append(src.stem)
    convert(src, out/("vo_"+src.stem+".mp3"), "-ar","32000","-ac","1","-b:a","80k")


def encode(item):
    target, (source, *flags) = item
    subprocess.run(["ffmpeg","-loglevel","error","-y","-i",source,*flags,target],check=True)


with ThreadPoolExecutor(max_workers=4) as pool:
    list(pool.map(encode, jobs.items()))
print(len(jobs), "assets encoded")
(out/"catalog.json").write_bytes(json.dumps(data,ensure_ascii=False,separators=(",",":")).encode())
for f in (root/"browser").glob("*"):
    if f.suffix in (".html",".css",".js"):
        shutil.copyfile(f, out/f.name)
for f in out.iterdir():
    if f.suffix in (".js",".css",".html",".json",".bin",".svg"):
        (out/(f.name+".gz")).write_bytes(gzip.compress(f.read_bytes(),mtime=0))
print(out)
