"""Run the offline Godot and browser regression suite in a new project copy."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess as sp
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
FOLDERS = ("addons", "assets", "browser", "core", "data", "resources", "scenes", "server", "tests", "tools", "ui")
ROOMS = "ABTFPN"
FAULTS = {
    "overlap": "开始按钮与返回按钮重叠", "scroll": "滚动区底部与槽位条重叠", "z": "返回按钮未置顶",
    "missing_start": "未找到开始按钮", "missing_scroll": "未找到滚动区", "missing_back": "未找到返回按钮",
    "missing_slot": "未找到槽位条", "missing_selection": "调整窗口后选中角色不在视野内",
}
MARKERS = {
    "browser_checkpoint_test": "Browser checkpoint FAIL=0",
    "room_lifecycle_test": "Room lifecycle FAIL=0",
    "terminal_rejoin": "Terminal rejoin FAIL=0",
    "tower_layout_check": "SUMMARY toolbar checks failed=0",
    "match_trace_test": "MATCH_TRACE_OK",
    "hgw2_test": r"\d+ 通过 / 0 失败",
    "hgw2_bridge_test": r"\d+ 通过 / 0 失败",
}
ERRORS = r"^(?:SCRIPT ERROR:|ERROR:|FATAL:|V2_FAIL|.*状态不同步|.*完整帧恢复差异)"
FAILURES = r"^FAIL\b(?![=]0\b)|\bFAIL=[1-9]|failed=[1-9]|[1-9]\d* 失败"


def read(path):
    return path.read_text(encoding="utf8", errors="replace")


def save(path, obj):
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=1), encoding="utf8")


def check(ok, reason):
    if not ok:
        raise RuntimeError(reason)


def check_log(name, code, log, marker, fault=None):
    error = re.search(ERRORS + ("" if fault else "|" + FAILURES), log, re.M)
    check(not error, f"{name}: {error[0] if error else ''}")
    if fault:
        failures = re.findall(r"^FAIL: (.*)", log, re.M)
        count = 3 if fault == "missing_selection" else 1
        check(code == 1 and len(failures) == count and all(s.startswith(FAULTS[fault]) for s in failures)
              and f"SUMMARY toolbar checks failed={count}" in log, f"{name}: unexpected fault result")
    else:
        check(code == 0, f"{name}: exit {code}")
        check(re.search(marker, log, re.M), f"{name}: missing {marker}")


def records(log, prefix):
    return [json.loads(s[len(prefix):]) for s in log.splitlines() if s.startswith(prefix)]


class Regression:
    def __init__(self, args):
        self.out = args.out.resolve()
        self.baseline = args.baseline.resolve() if args.baseline else None
        self.godot = shutil.which(args.godot)
        check(self.godot and shutil.which("node"), "Godot and Node.js required")
        self.godot = str(Path(self.godot).resolve())
        self.project = self.out / "project"
        self.logs = self.out / "logs"
        self.runs = {}
        self.results = {}

    def env(self, name):
        profile = self.out / "profiles" / name
        profile.mkdir(parents=True, exist_ok=True)
        return dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile),
                    XDG_DATA_HOME=str(profile), XDG_CONFIG_HOME=str(profile), XDG_CACHE_HOME=str(profile),
                    GAME_SERVER_IP="127.0.0.1", PYTHONIOENCODING="utf-8")

    def prepare(self):
        self.project.mkdir()
        self.logs.mkdir()
        for folder in FOLDERS:
            shutil.copytree(ROOT / folder, self.project / folder, ignore=shutil.ignore_patterns("__pycache__", "*.pyc"))
        for file in ("project.godot", "icon.svg", "icon.svg.import", "export_presets.cfg", "deploy_server.py"):
            shutil.copy2(ROOT / file, self.project / file)
        save(self.out / "files.json", {p.relative_to(self.project).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
                                      for p in sorted(self.project.rglob("*")) if p.is_file()})
        for name, command in (("godot", self.godot), ("node", "node")):
            self.results[name] = self.run(name, [command, "--version"], r"\d+\.\d+").strip()
        self.run("import", self.engine("import", "--import"), "loading_editor_layout", timeout=240)

    def engine(self, name, *args):
        return [self.godot, "--headless", "--path", str(self.project),
                "--log-file", str(self.logs / (name + ".log")), *args]

    def run(self, name, cmd, marker, timeout=90, fault=None):
        row = self.runs[name] = {"cmd": cmd}
        path = self.logs / (name + ".txt")
        start = time.monotonic()
        with path.open("wb") as stream:
            try:
                row["exit"] = sp.run(cmd, cwd=self.project, env=self.env(name), stdout=stream, stderr=sp.STDOUT,
                                     timeout=timeout, creationflags=getattr(sp, "CREATE_NO_WINDOW", 0)).returncode
            except sp.TimeoutExpired:
                row["exit"] = "timeout"
        row["seconds"] = round(time.monotonic() - start, 2)
        log = read(path)
        check_log(name, row["exit"], log, marker, fault)
        if path.with_suffix(".log").exists():
            check_log(name, row["exit"], read(path.with_suffix(".log")), "", fault)
        row["ok"] = True
        print(name, row["exit"], row["seconds"], flush=True)
        return log

    def scene(self, name):
        resource = "tests/" + ("net/" if name == "terminal_rejoin" else "") + name + ".tscn"
        args = ["res://" + resource]
        marker = MARKERS.get(name, r"PASS=[1-9]\d*\s+FAIL=0\b")
        if name in ("classic_sim", "tower_sim", "match_trace_test", "hgw_sim", "hgw2_sim"):
            args = ["--fixed-fps", "30", *args]
        if name in ("classic_sim", "hgw_sim", "hgw2_sim"):
            args += ["--", "--games", "50" if name == "classic_sim" else "5", "--seed", "103"]
            if name != "classic_sim":
                args += ["--scale", "40"]
            marker = "^SIM_SUMMARY: "
        elif name == "tower_sim":
            marker = "^TOWER_SUMMARY: "
        elif name == "terminal_rejoin":
            args += ["--", "--offline", "--loopback"]
        log = self.run(name, self.engine(name, *args), marker, timeout=180)
        if name.endswith("_sim"):
            tower = name == "tower_sim"
            rows = records(log, "FLOOR " if tower else "SIM_RESULT: ")
            summaries = records(log, "TOWER_SUMMARY: " if tower else "SIM_SUMMARY: ")
            count = {"classic_sim": 200, "tower_sim": 48}.get(name, 5)
            check(len(rows) == count and len(summaries) == 1 and summaries[0]["games"] == count, name)
            if tower:
                check(summaries[0]["failed"] == 0 and all(x["complete"] and not x["guard"] and
                      x["stats"] == x["players"] for x in rows), name)
            elif name == "classic_sim":
                check(summaries[0]["incomplete"] == 0 and all(x["complete"] for x in rows), name)
            self.results[name] = rows
        elif name == "match_trace_test":
            rows = records(log, "MATCH_TRACE ")
            check([x["mode"] for x in rows if x["outcome"]] == ["classic", "tower"], name)
            self.results[name] = rows

    def layout_fault(self, fault):
        name = "fault_" + fault
        cmd = self.engine(name, "res://tests/tower_layout_check.tscn", "--", "--fault", fault)
        self.run(name, cmd, "", fault=fault)

    def network(self):
        # The twelve clients must not compete with an import or independent Godot tests.
        rooms = self.out / "rooms"
        self.run("enet", [sys.executable, "tools/test_rooms.py", self.godot, "--rooms", ROOMS,
                          "--out", str(rooms)], "V2_PASS", timeout=None)
        for name in ["server"] + [tag + seat for tag in ROOMS for seat in "01"]:
            check_log(name, 0, read(rooms / (name + ".txt")), "就绪" if name == "server" else f"V2_PASS {name}")
            check_log(name, 0, read(rooms / (name + ".log")), "")
        self.scene("terminal_rejoin")
        for script in sorted((self.project / "browser").glob("*.js")):
            self.run("syntax_" + script.stem, ["node", "--check", str(script)], "")
        self.run("events", ["node", "tests/browser_events.mjs"], "Browser events OK")
        self.run("impact", ["node", "tests/web_impact.mjs"], "Web impact OK")
        self.run("checkpoint", ["node", "tests/browser_checkpoint.mjs"], "Browser checkpoint key ownership OK")
        services = {}
        try:
            for name, args, ready in [("server", ["--offline", "--loopback"], "就绪"),
                                      ("browser", ["--browser"], "[Browser] ready")]:
                cmd = self.engine(name, "res://server/server_main.tscn", "--", *args)
                self.runs[name] = {"cmd": cmd}
                path = self.logs / (name + ".txt")
                with path.open("wb") as stream:
                    services[name] = sp.Popen(cmd, cwd=self.project, env=self.env(name), stdout=stream,
                                               stderr=sp.STDOUT, creationflags=getattr(sp, "CREATE_NO_WINDOW", 0))
                end = time.monotonic() + 30
                while ready not in read(path):
                    check(services[name].poll() is None and time.monotonic() < end, name + " not ready")
                    time.sleep(0.25)
            log = self.run("web", ["node", "tests/browser_rooms.mjs", "ws://127.0.0.1:17779"],
                           "Web clones and knockdown OK", timeout=150)
            check(log.count(" OK") == 7, "Web cases missing")
            check(all(p.poll() is None for p in services.values()), "Unexpected server exit")
        finally:
            for p in services.values():
                if p.poll() is None:
                    p.terminate()
                    p.wait(timeout=10)
        for name in services:
            for ext in (".txt", ".log"):
                check_log(name, 0, read(self.logs / (name + ext)), "")
            self.runs[name].update(ok=True, stopped=True)

    def execute(self):
        self.prepare()
        self.run("deploy_checks", [sys.executable, "-B", "-m", "unittest", "discover",
                                   "-s", "tests", "-p", "test_deploy_server.py"], r"^OK$")
        self.network()
        self.results["scenes"] = sorted(f.stem for f in (self.project / "tests").glob("*.tscn"))
        # 断线恢复依赖实际网络时限，不能与压力模拟争用同一时段。
        self.scene("reconnect_lifecycle_test")
        with ThreadPoolExecutor(max_workers=3) as pool:
            list(pool.map(self.scene, (name for name in self.results["scenes"] if name!="reconnect_lifecycle_test")))
            list(pool.map(self.layout_fault, FAULTS))
        catalog = self.out / "catalog.json"
        self.run("catalog", self.engine("catalog", "res://tools/browser_catalog.tscn", "--", str(catalog), str(self.out)), "")
        self.run("web_motion", ["node", "tests/web_actor_motion.mjs", str(self.out)], "Web motion OK")
        assets = json.loads(read(catalog))
        heroes = assets["heroes"]
        check(assets["rig"]["bones"] == 16 and "finish" in assets["rig"]["clips"], "Missing Web poses")
        check(all((self.out / file).stat().st_size for file in ("garden.bin","sanctum.bin","motion.bin")), "Missing Web geometry")
        check(assets["conditions"] == json.loads(read(self.project / "data/battle_status.json")), "Status schema mismatch")
        check(heroes and all(h["skills"] for h in heroes.values()), "Incomplete Web catalog")
        self.results["heroes"] = heroes
        save(self.out / "results.json", self.results)
        if self.baseline:
            previous = json.loads(read(self.baseline / "results.json"))
            check(json.loads(read(self.baseline / "summary.json"))["ok"], "Failed baseline")
            for key in sorted(previous.keys() | self.results.keys()):
                a, b = previous.get(key), self.results.get(key)
                # New scenes have already passed. A missing baseline scene must still fail.
                if key == "scenes" and set(a) < set(b):
                    print("Additional scenes:", sorted(set(b) - set(a)))
                    continue
                if a == b:
                    continue
                index = None
                if isinstance(a, list) and isinstance(b, list):
                    index = next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
                    a, b = a[index:index+1], b[index:index+1]
                save(self.out / "difference.json", {"suite": key, "index": index, "before": a, "after": b})
                raise RuntimeError(f"Baseline differs at {key} [{index}], see difference.json")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("godot")
    parser.add_argument("--out", type=Path, default=ROOT / ".temp" / "regression" / time.strftime("%Y%m%d-%H%M%S"))
    parser.add_argument("--baseline", type=Path, help="Previous successful output directory")
    run = Regression(parser.parse_args())
    check(not any(run.out.is_relative_to(ROOT / d) for d in FOLDERS), "Output inside project inputs")
    run.out.mkdir(parents=True, exist_ok=False)
    print("Output:", run.out, flush=True)
    summary = {"ok": False, "baseline": str(run.baseline) if run.baseline else None, "runs": run.runs}
    try:
        run.execute()
        summary["ok"] = True
        print("REGRESSION_OK", flush=True)
    finally:
        save(run.out / "summary.json", summary)


if __name__ == "__main__":
    main()
