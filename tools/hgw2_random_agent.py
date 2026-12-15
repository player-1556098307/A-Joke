# -*- coding: utf-8 -*-
"""HGW2 随机 agent — 外部进程桥协议参考实现
用法（父进程负责拉起）：python -u tools/hgw2_random_agent.py
协议：stdin 每行一个 JSON 请求 {"type":"decide","you":pid,"snapshot":{...},"legal":{...}}
      stdout 回一行 {"action": {...}}
动作结构：{"move_to":[x,y]?, "level_pick":0..2?, "action":{"type":...,"target":...}?}
"""
import json
import random
import sys

rng = random.Random()


def decide(req: dict) -> dict:
    legal = req.get("legal", {})
    act = {}
    moves = legal.get("moves", [])
    if moves and rng.random() < 0.8:
        act["move_to"] = rng.choice(moves)
    if req.get("snapshot", {}).get("you", {}).get("pending_level"):
        act["level_pick"] = rng.randrange(3)
    attacks = legal.get("attacks", [])
    skill = legal.get("skill", {})
    if attacks and rng.random() < 0.7:
        target = rng.choice(attacks)
        # 有技能且够魔时一半概率用技能（AoE 技能目标改为 cell）
        if skill and rng.random() < 0.5:
            if skill.get("aoe"):
                tgt = dict(target)
                cell = tgt.get("cell")
                if cell is None:
                    # 就近选个敌人位置当落点
                    enemies = req.get("snapshot", {}).get("enemies", [])
                    cell = enemies[0]["pos"] if enemies else req["snapshot"]["you"]["pos"]
                act["action"] = {"type": "skill", "target": {"cell": cell}}
            else:
                act["action"] = {"type": "skill", "target": target}
        else:
            act["action"] = {"type": "attack", "target": target}
    return act


def main() -> None:
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            req = json.loads(line)
        except json.JSONDecodeError:
            continue
        if req.get("type") != "decide":
            continue
        resp = {"action": decide(req)}
        sys.stdout.write(json.dumps(resp, ensure_ascii=False) + "\n")
        sys.stdout.flush()


if __name__ == "__main__":
    main()
