extends RefCounted
## 慈悲尖塔祝福注入的共享逻辑（服务器 TowerMatchHost 与客户端 tower_battle 共用，
## 避免两端实现漂移）。仅操作 PlayerState 字段，不依赖场景/UI。


## 战斗中退场不改变开局 player_id。按存档位置消费，不能按剩余人数重排。
static func consume_passive(per_player: Array, id: int, blessing: String) -> void:
	var key: String = {"免死金牌":"immortal_medal","涅槃":"niepan"}.get(blessing,"")
	if key.is_empty() or id<0 or id>=per_player.size() or not per_player[id] is Array:
		return
	for buff in per_player[id]:
		if buff is Dictionary and buff.get("id")==key and not buff.get("_consumed",false):
			buff["_consumed"] = true
			break

## 回溯可能撤销消耗，也可能撤销一次回溯。只对齐已持有道具的消费状态。
static func restore_passives(players: Array, per_player: Array) -> void:
	for p: PlayerState in players:
		if p.team_id != 1 or p.player_id < 0 or p.player_id >= per_player.size():
			continue
		for buff in per_player[p.player_id]:
			var id: String = buff.get("id","")
			if id not in ["immortal_medal","niepan"]:
				continue
			var available := p.immortal_medal if id == "immortal_medal" else p.niepan_active
			if available:
				buff.erase("_consumed")
			else:
				buff["_consumed"] = true

static func clean_spent(players: Array, per_player: Array) -> void:
	for p: PlayerState in players:
		var id := p.player_id
		if p.team_id!=1 or id<0 or id>=per_player.size() or not per_player[id] is Array:
			continue
		var buffs: Array = per_player[id]
		for i in range(buffs.size()-1,-1,-1):
			var buff = buffs[i]
			if not buff is Dictionary: continue
			var spent := false
			match buff.get("id",""):
				"soul_slash": spent = "斩魂" in p.limited_skills_used
				"spring": spent = "回春" in p.limited_skills_used
				"immortal_medal","niepan": spent = buff.get("_consumed",false)
			if spent: buffs.remove_at(i)

## 只在新一层的角色创建后注入。联机镜像直接应用收到的敌方列表，不再次抽取。
static func apply_floor(tower: TowerManager, per_player: Array, enemy_rolls: Array) -> void:
	var bonus := tower.get_small_enemy_attack_bonus(tower.get_current_floor())
	for p in tower.battle.get_alive_players():
		if p.team_id == 1 and p.player_id < per_player.size() and per_player[p.player_id] is Array:
			for buff in per_player[p.player_id]:
				apply_buff(p,buff)
		elif p.team_id == 2 and bonus > 0:
			p.damage_bonus_basic += bonus
	for roll in enemy_rolls:
		var enemy := tower.battle.get_player(roll.get("player_id",-1))
		if enemy and enemy.team_id == 2:
			for buff in roll.get("buffs",[]):
				apply_buff(enemy,buff)
	if tower.battle._match_record:
		for p in tower.battle.get_alive_players():
			var stats: PlayerMatchStats = tower.battle._match_record.player_stats.get(p.player_id)
			if stats:
				stats.max_hp = p.get_max_hp()

## 应用单个祝福到 PlayerState
static func apply_buff(p: PlayerState, buff: Dictionary) -> void:
	if buff.get("_consumed",false): return
	match buff.get("id", ""):
		"blade_power", "blade_power_2":
			p.damage_bonus_basic += buff.get("value", 1.0)
		"charge_bonus":
			p.charge_bonus += buff.get("value", 1)
		"shield_wall":
			p.damage_reduction += buff.get("value", 1.0)
		"regen", "regen_2":
			p.regen_per_round += buff.get("value", 1.0)
		"clone":
			p.clone_count += buff.get("value", 1)
		"swift", "swift_2":
			p.add_energy(buff.get("value", 2))
		"protect", "protect_2":
			p.shield += buff.get("value", 2)
		"vitality", "vitality_2":
			var max_bonus: float = buff.get("value", 3.0)
			p.max_hp_bonus += max_bonus
			p.hp += max_bonus  # 同步补血
		"lifesteal":
			p.lifesteal_per_hit += buff.get("value", 1.0)
		"soul_slash":
			# 一次性技能祝福：将斩魂加入 unlocked_skills（防重复）
			add_limited_skill(p, "斩魂", "res://resources/characters/skills/斩魂.tres")
		"spring":
			# 一次性技能祝福：将回春加入 unlocked_skills（防重复）
			add_limited_skill(p, "回春", "res://resources/characters/skills/回春.tres")
		"immortal_medal":
			# 免死金牌：一次性被动，免疫一次致命伤害
			p.immortal_medal = true
		"pojun":
			# 破军：普攻可暴击
			p.pojun_active = true
		"bati":
			# 霸体：免疫一切控制效果
			p.bati_active = true
		"niepan":
			# 涅槃：死亡时以半血重生（一次性被动）
			p.niepan_active = true


## 一次性技能祝福：将限定技加入玩家 unlocked_skills（防重复，每层注入幂等）
static func add_limited_skill(p: PlayerState, skill_name: String, skill_path: String) -> void:
	for existing in p.unlocked_skills:
		if existing != null and existing.skill_name == skill_name:
			return
	var skill_res := load(skill_path) as SkillData
	if skill_res == null:
		push_warning("[塔] 一次性技能祝福资源加载失败：%s" % skill_path)
		return
	# 技能数据只读，使用记录属于 PlayerState。保留路径供重连和跨层同步。
	p.unlocked_skills.append(skill_res)
