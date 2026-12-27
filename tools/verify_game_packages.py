"""Verify the Godot export manifest of the Windows, Linux and Android packages."""
import argparse
import hashlib
from pathlib import Path
import struct
import zipfile

RETIRED = ("hgw/", "hgw2/", "hgw_", "hgw2_", "grail_war", "grail_cast", "grail_skills", "winter_skills",
           "river_night", "city_art.", "board_gestures.", "city_tiles.", "dusk.ogg", "talisman_health.jpg",
            "clockwork_stage.", "clockwork.wav", "arena_sky.png", "arena_tower.png", "cel_lifts.png",
            "wind_gorge.png", "spire_chasm.png", "blessings.png")
REQUIRED = ("scenes/main_menu.tscn", "scenes/character_select.tscn", "scenes/main.tscn",
            "scenes/net/lobby.tscn", "scenes/net/room.tscn", "scenes/tower/tower_select.tscn",
            "scenes/tower/tower_battle.tscn", "scenes/tower/gatekeeper.gd", "scenes/game_over.tscn", "server/server_main.tscn",
            "ui/battle_court.gd", "ui/four_ground.gdshader", "ui/four_actor.gdshader", "ui/blessing_card.gd", "ui/profile_art.gd",
            "ui/court/stage.gd", "ui/court/garden.gd", "ui/court/impact.gd", "ui/court/sanctum.gd",
            "ui/court/hero.gdshader", "ui/court/stone.gdshader", "ui/court/glass.gdshader",
            "ui/mofeng.gd","ui/battle_status_panel.gd","ui/four_tags.gd","ui/battle_trim.gd",
            "assets/sky/court/mofeng.svg.import","assets/sky/court/sigils.svg.import","data/battle_status.json",
            "assets/sky/court/clear_ink.svg.import",
            "assets/sky/court/return_sigils.svg.import","assets/sky/court/sole_brush.svg.import",
            "assets/sky/court/record_marks.svg.import",
            "ui/battle_log_row.gd","ui/return_ink.gdshader","ui/reveal_glove.gdshader",
            "ui/actor_rig.gd","ui/actor_motion.gd","ui/court/figure.gd","ui/court/finale.gd","ui/court/wind.gd",
            *(f"ui/court/{name}.gdshader" for name in ("drifting","finale","portrait","volley","impact","orb","aura","horizon","grove","contact","wind_silk")),
            *(f"assets/sky/court/{name}.png.import" for name in ("slate", "maple", "peaks", "cloud")),
            "assets/sky/interface/fonts/OFL.txt", "assets/sky/interface/duelist_hands.png.import",
            "assets/sky/interface/duelist-cards.svg.import",
            "assets/sky/interface/cloud_bridge.png.import",
            *(f"assets/sky/stages/{name}.png.import" for name in ("four/sun_court", "four/dusk_court", "four/stellar_court", "spire_nave", "spire_eclipse")),
            *(f"assets/sky/heroes/four/{name}.png.import" for name in ("big_herta", "oberon")),
            *(f"assets/sky/arts/cel_{i:02}.png.import" for i in range(1, 6)),
            *(f"assets/sky/profiles/stand_{i:02}.png.import" for i in range(1, 11)))


def manifest(path):
    if path.suffix == ".apk":
        with zipfile.ZipFile(path) as apk:
            bad = apk.testzip()
            if bad:
                raise ValueError(f"{path}: invalid archive member {bad}")
            return [n[7:] for n in apk.namelist() if n.startswith("assets/")]
    with path.open("rb") as f:
        origin = 0
        if path.suffix == ".exe":
            f.seek(-12, 2)
            size, magic = struct.unpack("<Q4s", f.read(12))
            if magic != b"GDPC":
                raise ValueError("No embedded PCK")
            origin = path.stat().st_size - 12 - size
        f.seek(origin)
        magic, fmt = struct.unpack("<4sI", f.read(8))
        if magic != b"GDPC" or fmt != 4:
            raise ValueError("Need a Godot format 4 PCK")
        f.seek(origin+32)
        directory, = struct.unpack("<Q", f.read(8))
        f.seek(origin+directory)
        count, = struct.unpack("<I", f.read(4))
        names = []
        for _ in range(count):
            length, = struct.unpack("<I", f.read(4))
            if not 0 < length < 8192:
                raise ValueError("Invalid path in pack index")
            names.append(f.read(length).rstrip(b"\0").decode("utf-8"))
            f.seek(36, 1)
        return names


def check(path):
    names = manifest(path)
    excluded = [n for n in names if any(part in n.lower() for part in RETIRED) or
                n.startswith(("tests/", "prototype/", "tools/", "addons/godot_ai/", "ui/references/", "voice_refs/"))]
    missing = [scene for scene in REQUIRED if not any(n in (scene,scene+".remap") for n in names)]
    print(path.name, path.stat().st_size, len(names), "resources", "missing", missing,
          "retired or development resources", len(excluded))
    if excluded:
        print(excluded[:8])
    return not missing and not excluded


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("folder", type=Path, nargs="?", default=Path("builds/A-Joke-2.0"))
    root = parser.parse_args().folder
    targets = [root/"A-Joke.exe",root/"A-Joke-Android.apk",root/"server"/"ajoke.pck"]
    success = [check(p) for p in targets]
    if not all(success):
        raise SystemExit(1)
    targets.append(root/"server"/"ajoke.x86_64")
    with (root/"SHA256SUMS.txt").open("w", encoding="ascii") as f:
        for p in targets:
            with p.open("rb") as content:
                digest = hashlib.sha256()
                for block in iter(lambda: content.read(1024*1024), b""):
                    digest.update(block)
            print(digest.hexdigest(), p.relative_to(root).as_posix(), sep="  ", file=f)
