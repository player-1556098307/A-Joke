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
if not catalog.exists() or any(p.stat().st_mtime > catalog.stat().st_mtime
                               for d in ("data", "resources", "ui", "tools/browser_catalog.gd")
                               for p in ([root/d] if d.endswith(".gd") else (root/d).rglob("*"))
                               if p.suffix in (".gd", ".tres")):
    subprocess.run([args.godot, "--headless", "--path", args.project, "--log-file",
                    cache/"catalog.log", "--quit-after", "30", "res://tools/browser_catalog.tscn",
                    "--", catalog], check=True)
data = json.loads(catalog.read_text("utf8"))
jobs = {}


def convert(source, target, *args):
    if not target.exists() or source.stat().st_mtime > target.stat().st_mtime:
        jobs[target] = [source, *args]


def image(path, name, width, quality=80):
    convert(root/path, out/(name+".webp"), "-vf", f"scale={width}:-1:flags=lanczos", "-quality", str(quality))


sky = root/"assets/sky"
for src, name, width in [("atlas_land","sky",1152), ("nexus_icon","icon",96), ("tower_entry","tower",1152),
                         ("interface/celestial_title","title",576), ("interface/celestial_seals","seals",280),
                         ("interface/eclipse_hands","palms",448), ("gesture_icons","hands",624),
                         ("interface/lobby_portal","portal",768), ("interface/cel_chamber","chamber",1152),
                         ("gatekeeper","keeper",512)]:
    image(sky/(src+".png"),name,width)
for folder, width in [("heroes",928),("cast",928),("profiles",780),("stages",1280),("arts",768)]:
    for f in (sky/folder).glob("*.png"):
        if folder == "arts" and not (f.stem.endswith("_skills") or f.stem.startswith("cel_")):
            continue
        image(f, f.stem, width)
for key, entry in [*data["heroes"].items(), *((v["id"],v) for v in data["enemies"].values())]:
    path = entry.pop("portrait")
    if path:
        image(path.removeprefix("res://"), "face-"+key, 208)
for src in (root/"assets/audio/sfx").glob("*.wav"):
    if src.stem != "clockwork":
        convert(src, out/(src.stem+".mp3"), "-ar","24000","-ac","1","-b:a","64k")
for src in (root/"assets/audio/score").glob("*.ogg"):
    if src.stem != "dusk":
        convert(src, out/(src.stem+".mp3"), "-ar","24000","-ac","1","-b:a","64k")
convert(root/"assets/audio/bgm/zeus_phase2_bgm.mp3",out/"zeus.mp3","-ar","24000","-ac","1","-b:a","56k")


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
    if f.suffix in (".js",".css",".html",".json"):
        (out/(f.name+".gz")).write_bytes(gzip.compress(f.read_bytes(),mtime=0))
print(out)
