extends Node

var passed := 0
var failed := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		failed += 1
		print("FAIL: ",msg)
	else:
		passed += 1

func _identity(icon: Texture2D) -> String:
	if icon is AtlasTexture:
		return icon.atlas.resource_path + str(icon.region)
	return icon.resource_path if icon else ""

func _ready() -> void:
	await get_tree().process_frame
	var done := {}
	var actor := SkyActor.new()
	add_child(actor)
	var atlas_count := 0
	for item in CharacterRegistry.list():
		var cd: CharacterData = item.resource
		var id: String = item.id
		actor.setup(cd)
		check(actor.identity == id,"actor id %s" % id)
		check(actor.sheet != null and actor.sheet.resource_path.get_file() == id + ".png","actor sheet %s" % id)
		var unique := {}
		var cards: Array = [null]
		cards.append_array(cd.skills)
		for skill in cards:
			var image := SkillArt.icon(cd,skill)
			var skill_name: String = skill.skill_name if skill else "聚气"
			var key := _identity(image)
			check(not key.is_empty(), "%s %s artwork present" % [id,skill_name])
			if id in SkillArt.ICONS or id in SkillArt.SETS or id in SkillArt.GROUPS or id in SkillArt.SIGILS or id in SkillArt.TWINS:
				check(image is AtlasTexture, "%s %s hand painted" % [id,skill_name])
				check(not unique.has(key), "distinct %s / %s" % [id,skill_name])
				unique[key] = true
				if image is AtlasTexture:
					atlas_count += 1
					if id in SkillArt.TWINS: check(image.atlas.resource_path.ends_with("twins_skills.png"),id+" skill art source")
		done[id] = unique.size()
	var p := PlayerState.new(0,"P",CharacterRegistry.get_character("mightgai"),true)
	check(atlas_count == 99,"all nineteen characters have distinct skill illustrations")
	var tower_slots:={}
	for tower in SkyActor.TOWER_CAST:
		var template:=load(CharacterRegistry.TOWER_DIR+tower+".tres") as CharacterData
		for sk in template.skills:
			if sk.skill_name not in SkillArt.SPIRE:continue
			var icon:=SkillArt.icon(template,sk)
			check(icon is AtlasTexture and icon.atlas.resource_path.ends_with("/spire_skills.png"),tower+" "+sk.skill_name)
			tower_slots[_identity(icon)]=true
	check(tower_slots.size()==16,"tower commands occupy distinct cells")
	for item in [preload("res://resources/characters/skills/回春.tres"),preload("res://resources/characters/skills/斩魂.tres")]:
		check(SkillArt.icon(p.character,item) is AtlasTexture,"tower relic " + item.skill_name)
	var normal := SkillArt.icon(p.character,p.character.skills[0])
	var powered := SkillArt.icon(p.character,p.character.skills[0],true)
	check(_identity(normal) != _identity(powered),"transformed basic uses new art")
	var gate_icons := {}
	for action in [p.character.skills[0],null,GameManager._get_skill_by_name(p,"昼虎"),GameManager._get_skill_by_name(p,"分身"),preload("res://resources/characters/skills/夜凯.tres"),preload("res://resources/characters/skills/夕象.tres")]:
		var slot := _identity(SkillArt.icon(p.character,action,true))
		check(not gate_icons.has(slot),"distinct transformed card %s" % slot)
		gate_icons[slot] = true
	actor.setup(p.character,true)
	actor.set_identity(p.character,true)
	check(actor.identity == "mightgai_gate" and actor.left,"alternate appearance preserves facing")
	actor.set_identity(p.character,false)
	check(actor.identity == "mightgai" and actor.left,"backtrack restores correct character")
	p.clone_count = 1
	var night := preload("res://resources/characters/skills/夜凯.tres")
	var twin := ActionRules.effective(p,night)
	check(twin.skill_name == "双龙戏珠","clone changes variant")
	check(_identity(SkillArt.icon(p.character,night,true)) != _identity(SkillArt.icon(p.character,twin,true)),"distinct variant illustration")
	var emiya := CharacterRegistry.get_character("emiya")
	var owner := CharacterRegistry.get_character("naruto")
	var borrowed := GameManager._get_skill_by_name(PlayerState.new(1,"T",owner,true),"螺旋丸")
	check(_identity(SkillArt.icon(emiya,borrowed)) == _identity(SkillArt.icon(owner,borrowed)),"projection retains source")
	var minato := CharacterRegistry.get_character("minato")
	check(_identity(SkillArt.icon(minato,preload("res://resources/characters/skills/螺旋丸.tres"))) != _identity(SkillArt.icon(owner,borrowed)),"different characters, same named skill")
	var edo := PlayerState.new(0,"E",CharacterRegistry.get_character("edohashirama"),true)
	var basic := GameManager._get_skill_by_name(edo,"木人之术")
	edo.energy = 3
	check(ActionRules.effective(edo,basic) == basic,"low energy keeps single target")
	edo.energy = 4
	check(ActionRules.targets_all(ActionRules.effective(edo,basic)), "four energy upgrade is area")
	print("ART_CHECK ",done," atlas=",atlas_count)
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
