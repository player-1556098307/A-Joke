"""Local ENet integration. One loopback listener and independent client profiles."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import time

parser = argparse.ArgumentParser()
parser.add_argument("godot")
parser.add_argument("--project", type=Path, default=Path(__file__).resolve().parents[1])
parser.add_argument("--out", type=Path, default=Path(".temp/room-tests"))
parser.add_argument("--rooms", default="ABT", help="A support duel, B reconnect duel, T co-op, F full 2v2 UI, P five-player hand selection, N curtain choice and replay protection")
args = parser.parse_args()
args.out = args.out.resolve()
args.out.mkdir(exist_ok=True, parents=True)
processes = {}
outputs = {}

def start(name, scene, options):
    path = args.out / (name + ".txt")
    profile = args.out / "profiles" / name
    profile.mkdir(parents=True, exist_ok=True)
    outputs[name] = path
    cmd = [args.godot, "--headless", "--path", str(args.project.resolve()),
           "--log-file", str(path.with_suffix(".log")), scene, "--"] + options
    with path.open("wb") as out:
        processes[name] = subprocess.Popen(cmd, stdout=out, stderr=subprocess.STDOUT,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
            env=dict(os.environ, GAME_SERVER_IP="127.0.0.1", APPDATA=str(profile),
                     LOCALAPPDATA=str(profile), XDG_DATA_HOME=str(profile)))

def log(name):
    return outputs[name].read_text(encoding="utf8", errors="replace")

def wait_for(name, token, seconds):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        found = re.search(token, log(name))
        if found:
            return found
        if processes[name].poll() is not None:
            break
        time.sleep(0.25)
    raise RuntimeError(f"{name}: missing {token}\n{log(name)[-1250:]}")

try:
    start("server","res://server/server_main.tscn",["--offline","--loopback"])
    wait_for("server", "就绪", 25)
    def scene(tag):
        return "res://tests/net/lobby_flow.tscn" if tag == "F" else "res://tests/net/room_peer.tscn"
    for tag in args.rooms:
        start(tag+"0", scene(tag), [tag,"0","new"])
    codes = [wait_for(tag+"0", r"V2_ROOM (\w+)", 30)[1] for tag in args.rooms]
    if len(set(codes)) != len(codes):
        raise RuntimeError("Duplicate room codes")
    for tag, code in zip(args.rooms, codes):
        start(tag+"1", scene(tag), [tag,"1",code])
    end = time.monotonic() + 126
    while time.monotonic() < end:
        if all(p.poll() is not None for n,p in processes.items() if n != "server"):
            break
        if any("SCRIPT ERROR" in log(n) or "V2_FAIL" in log(n) for n in processes):
            break
        time.sleep(0.5)
    time.sleep(2.3)
    problems = []
    for n,p in processes.items():
        txt = log(n)
        errors = [s for s in txt.splitlines() if s.startswith(("ERROR:", "SCRIPT ERROR:", "V2_FAIL"))]
        print(n, p.poll(), [s for s in txt.splitlines() if "V2_" in s or "销毁房间" in s], flush=True)
        if errors or (n == "server" and p.poll() is not None) or (n != "server" and (p.poll() != 0 or "V2_PASS" not in txt)):
            print("\n".join(errors[:5]), txt[-360:], flush=True)
            problems.append(n)
    if problems:
        raise SystemExit("Failed: " + str(problems))
finally:
    for p in processes.values():
        if p.poll() is None:
            p.terminate()
            p.wait(timeout=8)
