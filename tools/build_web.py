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
effects = [f"assets/sky/court/{name}.png" for name in ("accents", "invocations", "rites", "techniques")]
tower_art = ["assets/sky/arts/spire_skills.png"] + [
    f"assets/sky/profiles/cuts/{name}.png" for name in ("zeus_phase1", "zeus_phase2", "spring", "soul_slash")]
actions = root / "assets/sky/heroes/actions"
tower_art += [p.relative_to(root).as_posix() for p in sorted(actions.glob("*.png"))
              if (root / "assets/sky/cast" / p.name).is_file() or re.fullmatch(r"victors_[6-9]", p.stem)]
media = {
    "tower": ["assets/sky/cast/*", "assets/sky/stages/spire*", "assets/sky/arts/cel_*",
              "assets/sky/arts/blessing*", "assets/sky/gatekeeper.png", "assets/sky/tower_entry.png",
              "assets/sky/interface/cel_chamber.png", *tower_art],
    "battle": ["assets/sky/heroes/*", "assets/sky/profiles/*", "assets/sky/arts/*skills.png",
               "assets/sky/stages/*court.png", *effects],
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


# WebGL 的首次链接会同步编译每个实例和深度变体。沿用原网格、编号及着色器正文，
# 仅在导出目录按效果拆分。地圈和碎片属于公共层，其他层只提交本族的主形。
def split_shaders(gd, brush, sources):
    names = re.findall(r'"(\w+)"', gd.split('const FAMILY:=[', 1)[1].split(']', 1)[0])
    routes = dict(re.findall(r'"(\w+)"\s*:\s*"(\w+)"', gd.split('const WEB_LAYERS:={', 1)[1].split('}', 1)[0]))
    ids = re.findall(r'const int (\w+)=(\d+);', brush)
    assert len(set(names)) == len(names) and set(routes).issubset(names)
    assert sorted(int(v) for _, v in ids) == list(range(len(names)))
    groups = {k: routes.get(names[int(i)], 'common') for k, i in ids}
    hidden = '\t\tw=.0;\n\t\tfade=.0;\n'
    for name, src in sources.items():
        lane = 'i<3.' if name == 'impact' else 'i>=12.'
        start = src.index('\tif(' + lane + '){')
        head = src.index('\n\t}else if(kind==', start)+1
        tail = src.index('\n\t}\n', head)
        parts = re.split(r'^\t\}else(?: if\(([^\n]+)\))?\{\n', src[head:tail], flags=re.M)
        assert not parts[0] and parts[-2] is None
        cases = list(zip(parts[1::2], parts[2::2]))
        for group in sorted(set(groups.values())):
            unused = {k for k, g in groups.items() if g == group}
            gate = lane + (' || i>=17.' if name == 'impact' else '')
            text = src[:head] if group == 'common' else src[:start] + '\tif(' + gate + '){\n' + hidden
            for test, code in cases:
                if test:
                    assert re.fullmatch(r'kind==\w+(?: \|\| kind==\w+)*', test)
                choices = re.findall(r'kind==(\w+)', test) if test else sorted(unused)
                members = [k for k in choices if groups[k] == group]
                if not members:
                    continue
                assert set(members).issubset(unused)
                unused.difference_update(members)
                text += '\t}else if(' + ' || '.join('kind==' + k for k in members) + '){\n' + code.rstrip() + '\n'
            assert not unused
            text += '\t}else{\n' + hidden.rstrip() + src[tail:]
            yield name + '-' + group + '.gdshader', text


def texture_options(name, settings):
    limit = 256 if name.startswith("resources/") else 640
    if "/heroes/" in name or "/cast/" in name or name.removesuffix(".import") in effects:
        limit = 800
    elif "/profiles/cuts/" in name or "/stages/" in name or name.endswith(("atlas_land.png", "tower_entry.png")):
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
files = set(files.decode().strip("\0").split("\0"))
files.add("core/battle_voices.gd")
# Local art previews can precede git add. Include only runtime files for existing hero sheets.
heroes = {Path(name).stem for name in files if name.startswith("assets/sky/heroes/") and name.endswith(".png")}
art = effects + tower_art + [f"{folder}/{hero}.png" for folder in ("assets/sky/heroes/actions", "assets/sky/profiles/cuts")
                 for hero in heroes if (root / folder / (hero + ".png")).is_file()]
art += [p.relative_to(root).as_posix() for p in actions.glob("victors_[1-5].png")]
# 尖塔新图集与现有肖像同名。缺图时仍使用角色自身的肖像。
art += [f"assets/sky/cast/{p.name}" for p in (root/"resources/portraits").glob("*.png")
        if (root/"assets/sky/cast"/p.name).is_file()]
art.extend(["assets/sky/cast/ruined_blade.png","assets/sky/cast/staves.png"])
scripts = ["ui/court/" + name for name in ("framing.gd", "key_art.gd", "held_item.gd", "echo.gdshader", "invocation.gdshader",
                                         "lens.gdshader", "relic.gdshader")]
fresh = []
for name in sorted(set(art + scripts)):
    files.add(name)
    sidecar = name + (".import" if name.endswith(".png") else ".uid")
    if (root / sidecar).is_file():
        files.add(sidecar)
    elif name.endswith(".png"):
        fresh.append(sidecar)
audio = {p.relative_to(root).as_posix() for p in (root/"assets/audio").glob("*/*")
         if p.name.endswith((".ogg", ".ogg.import", ".wav", ".wav.import"))}
for name in sorted(files | audio):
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
                break
    if name.lower().endswith((".png.import", ".jpg.import", ".jpeg.import")):
        content = texture_options(name, src.read_text("utf8")).encode()
        if not dst.exists() or dst.read_bytes() != content:
            dst.write_bytes(content)
    elif not dst.exists() or dst.read_bytes() != src.read_bytes():
        shutil.copy2(src, dst)

court = project / "ui/court"
shaders = {key: (court / (key + ".gdshader")).read_text("utf8") for key in ("impact", "volley")}
for file, text in split_shaders((court / "impact.gd").read_text("utf8"),
                                (court / "brush.gdshaderinc").read_text("utf8"), shaders):
    (court / file).write_text(text, encoding="utf8")

cfg = (root / "project.godot").read_text("utf8")
cfg = re.sub(r'^(config/icon|boot_splash/image|_mcp_game_helper)=.*\n', "", cfg, flags=re.M)
cfg = re.sub(r'enabled=PackedStringArray\("res://addons/.*', "enabled=PackedStringArray()", cfg)
# WebGL 的着色器在首次提交时同步链接。仅精简网页版的光源循环和逐像素反射。
cfg = cfg.replace("[rendering]", """[rendering]
limits/opengl/max_lights_per_object=2
limits/opengl/max_renderable_lights=16
limits/opengl/max_renderable_elements=4096
shading/overrides/force_vertex_shading=true
shading/overrides/force_blinn_over_ggx=true
shading/overrides/force_lambert_over_burley=true""")
(project / "project.godot").write_bytes(cfg.encode())
extra = ", ".join(pattern for globs in media.values() for pattern in globs)
preset = preset.replace("preset.3.options", "preset.0.options").replace(filters, filters + ", " + extra)
preset = preset.replace('custom_features=""', 'custom_features="web_packs"')
(project / "export_presets.cfg").write_text("[preset.0]" + preset, "utf8")
engine("import", "--import")
# Freshly drawn PNGs get their first import metadata in the staging project only.
if fresh:
    for name in sorted(fresh):
        group = next(key for key, globs in media.items() if matches(name.removesuffix(".import"), globs))
        packed[group].append(name)
        dst = project / name
        dst.write_bytes(texture_options(name, dst.read_text("utf8")).encode())
    engine("import-art", "--import")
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
