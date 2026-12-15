# -*- coding: utf-8 -*-
"""HGW2 LLM agent — 用智谱 glm-4-flash（免费档）驱动的从者 agent
用法（父进程负责拉起）：python -u tools/hgw2_llm_agent.py [--model glm-4-flash] [--key-file .zcode/zhipu_api_key.txt]
密钥来源：--key-file > 环境变量 ZHIPU_API_KEY
任何失败（网络/解析/超时）都降级为合法的保守动作，不阻塞对局。
"""
import argparse
import json
import os
import random
import sys
import urllib.request

API_URL = "https://open.bigmodel.cn/api/paas/v4/chat/completions"
rng = random.Random()

SYSTEM_PROMPT = """你是圣杯战争大逃杀战术游戏中的一个从者(agent)。20x14方格地图，争夺圣杯。
行动纲领（严格按优先级执行）：
1) 发育优先：拾取圣晶石(物资格)提升等级——每次升级三选一(道具/属性/技能强化)；物资点路过必捡；灵脉完成给大量圣晶石。
2) 灵脉必争：只要灵脉已公告或已开启，无论多远都必须赶往灵脉位置——站进圈内攒进度，圈内无其他玩家时进度满即完成，奖励大量圣晶石(≈一次升级)。灵脉全场只有一个，是胜负手。
3) 战斗——积极进攻：射程内敌人必须攻击（用够魔的技能打更高伤害），不能击杀也要压制耗血；血量健康(>60%)时绝不后退逃跑；击杀敌人=回血30%+职阶增益，换血是赚的；守护怪残血时补刀夺符咒。
4) 终局（圣杯开启后）：圣杯5格圈内完全安全不掉血！进圈攻击圣杯，最后一击直接获胜，且每次攻击回魔。绝不要待在圈外流血等死。
5) 每轮都朝当前目标移动，不要原地待机。
规则要点：射程=视野（曼哈顿距离）；敌方隐身不可见；击杀敌人得职阶增益并回血30%；连续3轮不打圣杯会扣魔力上限。
只输出JSON，不要任何解释。格式：{"move_to":[x,y]或null,"level_pick":0或null,"action":{"type":"attack/skill/item","target":{...}}或null}
target格式：{"player":pid}或{"guardian":id}或{"grail":true}或{"cell":[x,y]}(仅AoE)"""


def load_key(args) -> str:
    if args.key_file and os.path.exists(args.key_file):
        with open(args.key_file, encoding="utf-8") as f:
            return f.read().strip()
    return os.environ.get("ZHIPU_API_KEY", "")


def compact(req: dict) -> str:
    """把快照压成 LLM 易读的紧凑文本"""
    snap = req["snapshot"]
    you = snap["you"]
    lines = [
        f"第{snap['day']}天{snap['hour']}点(第{snap['round']}轮) 存活:{snap['alive_pids']}",
        f"你: pid={you['pid']} 职阶={you['kit']} 位置={you['pos']} HP={you['hp']}/{you['hp_max']} "
        f"MP={you['mp']}/{you['mp_max']} 攻={you['atk']} 射程={you['range']} 移动={you['mov']} "
        f"等级={you.get('level',1)} 圣晶石={you.get('quartz',0)}/{you.get('next_level_cost',5)}"
        f"击杀={you['kills']} 职阶增益={you['buffs']} 符咒={you.get('talisman') or '无'}",
    ]
    if you.get("pending_level"):
        opts = you["pending_level"].get("options", [])
        lines.append("★升级三选一(level_pick): " + json.dumps(opts, ensure_ascii=False))
    items = you.get("items", [])
    lines.append("背包%s: %s" % ("(已满)" if len(items) >= 2 else "", items if items else "空"))
    for e in snap.get("enemies", []):
        lines.append(f"可见敌人: pid={e['pid']} 职阶={e['kit']} 位置={e['pos']} HP={e['hp']}/{e['hp_max']}")
    for c in snap.get("crates", []):
        lines.append(f"圣晶石点: 位置={c['pos']}")
    for g in snap.get("guardians", []):
        lines.append(f"守护怪(最后一击得符): id={g['id']} 位置={g['pos']} HP={g['hp']}")
    for l in snap.get("leylines", []):
        if l["active"] and not l["depleted"]:
            lines.append(f"★灵脉已开启(tier{l['tier']}): 位置={l['pos']} 我的进度={l['my_progress']}/{l['fill_need']} 被抢占={l['contested']}")
        elif not l["depleted"]:
            lines.append(f"灵脉(已公告,tier{l['tier']}): 位置={l['pos']}")
    grail = snap.get("grail", {})
    if grail.get("open"):
        lines.append(f"圣杯已开启! 位置={grail['pos']} HP={grail['hp']}")
    for a in snap.get("announcements", [])[-3:]:
        lines.append("公告: " + a["text"])
    legal = req["legal"]
    moves = legal.get("moves", [])
    lines.append(f"可移动格(最多列30个): {moves[:30]}")
    lines.append(f"可攻击目标: {legal.get('attacks', [])}")
    if legal.get("skill"):
        lines.append(f"你的技能(可用): {json.dumps(legal['skill'], ensure_ascii=False)}")
    else:
        lines.append("你的技能: 魔力不足不可用")
    return "\n".join(lines)


def call_llm(prompt: str, model: str, key: str, timeout: int) -> str:
    body = json.dumps({
        "model": model,
        "messages": [
            {"role": "system", "content": SYSTEM_PROMPT},
            {"role": "user", "content": prompt},
        ],
        "temperature": 0.7,
        "max_tokens": 200,
    }, ensure_ascii=False).encode("utf-8")
    r = urllib.request.Request(API_URL, data=body, headers={
        "Authorization": f"Bearer {key}",
        "Content-Type": "application/json",
    })
    with urllib.request.urlopen(r, timeout=timeout) as resp:
        data = json.loads(resp.read().decode("utf-8"))
    return data["choices"][0]["message"]["content"]


def _pick_objective(snap: dict):
    """目标导航的优先级：已开启灵脉 > 圣杯(终局) > 最近物资 > 已公告灵脉(预站位)"""
    for l in snap.get("leylines", []):
        if l.get("active") and not l.get("depleted"):
            return l["pos"]
    g = snap.get("grail", {})
    if g.get("open"):
        return g.get("pos")
    crates = snap.get("crates", [])
    if crates:
        me = snap.get("you", {}).get("pos", [0, 0])
        return min(crates, key=lambda c: _manhattan(c["pos"], me))["pos"]
    for l in snap.get("leylines", []):
        if not l.get("active") and not l.get("depleted"):
            return l["pos"]
    return None


def fallback_action(req: dict) -> dict:
    """LLM 失败/输出被拒时的兜底：不做随机漂移，按行动纲领朝目标移动。
    （有 pending 灵脉奖励先选0；灵脉已开必赴；终局进圈；否则奔最近物资。）"""
    act = {}
    snap = req.get("snapshot", {})
    you = snap.get("you", {})
    if you.get("pending_level"):
        act["level_pick"] = 0
    moves = req.get("legal", {}).get("moves", [])
    target = _pick_objective(snap)
    if target is None or not moves:
        return act
    my_pos = you.get("pos", [0, 0])
    best, best_d = None, _manhattan(my_pos, target)
    for m in moves:
        d = _manhattan(m, target)
        if d < best_d:
            best, best_d = m, d
    if best is not None:
        act["move_to"] = best
    return act


def extract_json(text: str) -> dict:
    """从模型输出中抠出第一个 JSON 对象"""
    start = text.find("{")
    end = text.rfind("}")
    if start < 0 or end <= start:
        return {}
    try:
        obj = json.loads(text[start:end + 1])
        return obj if isinstance(obj, dict) else {}
    except json.JSONDecodeError:
        return {}


def _manhattan(a, b) -> int:
    return abs(a[0] - b[0]) + abs(a[1] - b[1])


def sanitize(action: dict, req: dict) -> dict:
    """只保留协议字段并做合法性粗校验，防 LLM 输出炸局；
    攻击类目标额外按'移动后位置'复核距离（引擎同款规则），消掉越程白给。"""
    snap = req.get("snapshot", {})
    legal = req.get("legal", {})
    out = {}
    mv = action.get("move_to")
    if isinstance(mv, list) and len(mv) == 2 and mv in legal.get("moves", []):
        out["move_to"] = mv
    if isinstance(action.get("level_pick"), int) and 0 <= action["level_pick"] <= 2:
        if snap.get("you", {}).get("pending_level"):
            out["level_pick"] = action["level_pick"]
    act = action.get("action")
    if isinstance(act, dict):
        t = act.get("type")
        tgt = act.get("target")
        if t == "item" and isinstance(act.get("item"), str):
            out["action"] = {"type": "item", "item": act["item"]}
        elif t in ("attack", "skill") and isinstance(tgt, dict):
            my_pos = out.get("move_to") or snap.get("you", {}).get("pos")
            rng = snap.get("you", {}).get("range", 1)
            if my_pos is None:
                my_pos = [0, 0]
            if tgt.get("cell") is not None:
                ok = _manhattan(my_pos, tgt["cell"]) <= rng
            elif tgt.get("grail"):
                ok = snap.get("grail", {}).get("open", False) and _manhattan(my_pos, snap["grail"]["pos"]) <= 5
            else:
                tpos, ok = None, False
                if "player" in tgt:
                    for e in snap.get("enemies", []):
                        if e["pid"] == tgt["player"]:
                            tpos = e["pos"]
                elif "guardian" in tgt:
                    for g in snap.get("guardians", []):
                        if g["id"] == tgt["guardian"]:
                            tpos = g["pos"]
                if tpos is not None:
                    ok = _manhattan(my_pos, tpos) <= rng
            if ok:
                out["action"] = {"type": t, "target": tgt}
    return out


def _reflex_kill(action: dict, req: dict) -> dict:
    """必杀反射：LLM 没下攻击令、但当前存在稳杀目标时替它出手（站桩击杀，丢弃移动）。
    LLM 负责战略走位，反射层只接管送到嘴边的击杀——零风险的战术补刀。"""
    if action.get("action"):
        return action
    legal = req.get("legal", {})
    snap = req.get("snapshot", {})
    you = snap.get("you", {})
    atk = you.get("atk", 0)
    skill = legal.get("skill", {}) or {}
    dmg_skill = atk + skill.get("damage_bonus", 0)
    can_skill = you.get("mp", 0) >= skill.get("cost", 99)
    for t in legal.get("attacks", []):
        if "player" not in t:
            continue
        for e in snap.get("enemies", []):
            if e["pid"] != t["player"]:
                continue
            hp = e.get("hp", 99)
            if hp <= atk:
                return {"level_pick": action.get("level_pick"),
                        "action": {"type": "attack", "target": t}}
            if can_skill and hp <= dmg_skill:
                return {"level_pick": action.get("level_pick"),
                        "action": {"type": "skill", "target": t}}
    # 二级反射：血量健康(>50%)却消极时，对射程内血量最低的敌人开火——强制执行教条第3条
    hp_ratio = float(you.get("hp", 0)) / max(1, int(you.get("hp_max", 1)))
    if hp_ratio > 0.5:
        best_t, best_hp = None, 99
        for t in legal.get("attacks", []):
            if "player" not in t:
                continue
            for e in snap.get("enemies", []):
                if e["pid"] == t["player"] and int(e.get("hp", 99)) < best_hp:
                    best_t, best_hp = t, int(e.get("hp", 99))
        if best_t is not None:
            kind = "skill" if (can_skill and skill) else "attack"
            return {"level_pick": action.get("level_pick"),
                    "action": {"type": kind, "target": best_t}}
    # 三级教条：灵脉争夺期间必赴——不在圈内且没在攻击时，接管移动为"向灵脉靠近"
    for l in snap.get("leylines", []):
        if not (l.get("active") and not l.get("depleted")):
            continue
        me = you.get("pos", [0, 0])
        if _manhattan(me, l["pos"]) <= 2:
            break  # 已在圈内，正常行动
        mv = action.get("move_to")
        cur_d = _manhattan(me, l["pos"])
        new_d = _manhattan(mv, l["pos"]) if mv else cur_d
        if new_d < cur_d:
            break  # LLM 已在靠近，尊重其路线
        best, best_d = None, cur_d
        for m in req.get("legal", {}).get("moves", []):
            d = _manhattan(m, l["pos"])
            if d < best_d:
                best, best_d = m, d
        if best is not None:
            action = {"level_pick": action.get("level_pick"), "move_to": best}
        break
    return action


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", default="glm-4-flash")
    ap.add_argument("--key-file", default=".zcode/zhipu_api_key.txt")
    ap.add_argument("--timeout", type=int, default=20)
    args = ap.parse_args()
    key = load_key(args)
    if not key:
        print("HGW2_LLM_AGENT: 无API密钥，全部使用兜底动作", file=sys.stderr)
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
        action = fallback_action(req)
        if key:
            try:
                raw = call_llm(compact(req), args.model, key, args.timeout)
                action = sanitize(extract_json(raw), req) or action
            except Exception as e:  # noqa: BLE001 — 任何失败都兜底
                print(f"HGW2_LLM_AGENT: LLM调用失败({e})，使用兜底动作", file=sys.stderr)
        action = _reflex_kill(action, req)
        sys.stdout.write(json.dumps({"action": action}, ensure_ascii=False) + "\n")
        sys.stdout.flush()


if __name__ == "__main__":
    main()
