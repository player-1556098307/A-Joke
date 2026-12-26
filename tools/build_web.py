"""Build the lightweight Web client with Godot 4.7, FFmpeg and Node.js."""
import argparse
import fnmatch
import gzip
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import zipfile

parser = argparse.ArgumentParser()
parser.add_argument("godot", type=Path)
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
work = root / ".temp" / "web-build"
project = work / "project"
dest = root / "builds" / "A-Joke-Web-Lite"
project.mkdir(parents=True, exist_ok=True)
dest.mkdir(parents=True, exist_ok=True)
media = {
    "battle": ["assets/sky/heroes/*", "assets/sky/profiles/*", "assets/sky/arts/*skills.png",
               "assets/sky/stages/*court.png"],
    "tower": ["assets/sky/cast/*", "assets/sky/stages/spire*", "assets/sky/arts/cel_*",
              "assets/sky/arts/blessing*", "assets/sky/gatekeeper.png", "assets/sky/tower_entry.png",
              "assets/sky/interface/cel_chamber.png"],
}


def encode(src, dst, *opts):
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", src, *opts, dst], check=True)


def engine(tag, *options):
    log = work / (tag + ".txt")
    with log.open("wb") as f:
        run = subprocess.run([args.godot, "--headless", "--path", project, "--log-file",
                              work / (tag + ".log"), *options], stdout=f, stderr=subprocess.STDOUT)
    if run.returncode or re.search(r"^(?:SCRIPT )?ERROR:", log.read_text("utf8", errors="replace"), re.M):
        raise SystemExit("Godot failed. See " + str(log))


def matches(name, filters):
    return any(fnmatch.fnmatchcase(name, pattern) for pattern in filters)


def texture_options(name, settings):
    limit = 256 if name.startswith("resources/") else 640
    if "/heroes/" in name or "/cast/" in name:
        limit = 800
    elif "/stages/" in name or name.endswith(("atlas_land.png", "tower_entry.png")):
        limit = 1152
    elif "/interface/" in name or "gesture_icons" in name:
        limit = 512
    for key, value in {"compress/mode": 1, "compress/lossy_quality": 0.68,
                       "mipmaps/generate": "false", "process/size_limit": limit}.items():
        settings = re.sub("^" + key + "=.*", f"{key}={value}", settings, flags=re.M)
    return settings


preset = (root / "export_presets.cfg").read_text("utf8").split("[preset.3]")[1]
filters = re.search('exclude_filter="([^"]*)"', preset).group(1)
exclude = [part.strip() for part in filters.split(",")]
packed = {key: [] for key in media}
files = subprocess.check_output(["git", "ls-files", "-z", "--", "assets", "core", "scenes", "ui",
                                 "server", "data", "resources", "addons/com.heroiclabs.nakama"], cwd=root)
audio = {p.relative_to(root).as_posix() for p in (root/"assets/audio").glob("*/*")
         if p.name.endswith((".ogg", ".ogg.import", ".wav", ".wav.import"))}
for name in sorted(set(files.decode().strip("\0").split("\0")) | audio):
    original = re.sub(r"\.(import|uid)$", "", name)
    if matches(original, exclude) or name.endswith((".tmp", ".md")):
        continue
    src, dst = root / name, project / name
    if name.startswith("assets/audio/score/"):
        if name.endswith(".ogg") and (not (dest / src.name).exists() or src.stat().st_mtime > (dest / src.name).stat().st_mtime):
            shutil.copy2(src, dest / src.name)
        continue
    dst.parent.mkdir(parents=True, exist_ok=True)
    if name.endswith(".import"):
        for group, globs in media.items():
            if matches(original, globs):
                packed[group].append(name)
    if name.lower().endswith((".png.import", ".jpg.import", ".jpeg.import")):
        content = texture_options(name, src.read_text("utf8")).encode()
        if not dst.exists() or dst.read_bytes() != content:
            dst.write_bytes(content)
    elif not dst.exists() or dst.read_bytes() != src.read_bytes():
        shutil.copy2(src, dst)

cfg = (root / "project.godot").read_text("utf8")
cfg = re.sub(r'^(config/icon|boot_splash/image)=.*\n', "", cfg, flags=re.M)
cfg = re.sub(r'enabled=PackedStringArray\("res://addons/.*', "enabled=PackedStringArray()", cfg)
(project / "project.godot").write_bytes(cfg.encode())
extra = ", ".join(pattern for globs in media.values() for pattern in globs)
preset = preset.replace("preset.3.options", "preset.0.options").replace(filters, filters + ", " + extra)
preset = preset.replace('custom_features=""', 'custom_features="web_packs"')
(project / "export_presets.cfg").write_text("[preset.0]" + preset, "utf8")
engine("import", "--import")
for group, names in packed.items():
    with zipfile.ZipFile(dest / (group + ".zip"), "w", zipfile.ZIP_DEFLATED) as bundle:
        for name in names:
            path = re.search(r'^path="res://([^"]+)"', (project / name).read_text("utf8"), re.M)[1]
            bundle.write(project / name, name)
            bundle.write(project / path, path)
engine("export", "--export-release", "Web", dest / "index.html")
for src, name, width in [("atlas_land", "sky", 960), ("interface/celestial_title", "title", 480),
                         ("interface/celestial_seals", "seals", 256),
                         ("nexus_icon", "icon", 96)]:
    encode(root / "assets" / "sky" / (src + ".png"), dest / (name + ".webp"),
           "-vf", f"scale={width}:-1", "-quality", "72")
for name in ("index.js", "index.pck", "index.wasm"):
    src = dest / name
    (dest / (name + ".gz")).write_bytes(gzip.compress(src.read_bytes(), compresslevel=7, mtime=0))
wasm = dest / "index.wasm"
cache = work / (hashlib.sha256(wasm.read_bytes()).hexdigest() + ".br")
if not cache.exists():
    subprocess.run(["node", "-e", "const fs=require('fs'),z=require('zlib');"
                    "fs.writeFileSync(process.argv[2],z.brotliCompressSync(fs.readFileSync(process.argv[1]),"
                    "{params:{[z.constants.BROTLI_PARAM_QUALITY]:10}}))", wasm, cache], check=True)
shutil.copyfile(cache, dest / "index.wasm.br")
shell = (root / "tools" / "web_shell.html").read_text("utf8")
config = re.search(r"const GODOT_CONFIG = (.*);", (dest / "index.html").read_text("utf8"))[1]
sizes = {group: (dest / (group + ".zip")).stat().st_size for group in media}
(dest / "index.html").write_text(shell.replace("$CONFIG", config).replace("$SIZES", json.dumps(sizes)), "utf8")
for name in ["index.pck.gz", "index.wasm.br", "battle.zip", "tower.zip", "sky.webp", "title.webp"]:
    print(name, (dest / name).stat().st_size)
