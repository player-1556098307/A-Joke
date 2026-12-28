## 只在构建时运行，导出网页实际使用的角色说明和美术索引。
extends Node

func crop(tex: Texture2D) -> Array:
	if not tex is AtlasTexture: return []
	var rect := (tex as AtlasTexture).region.grow(3)
	var dims := (tex as AtlasTexture).atlas.get_size()
	return [tex.atlas.resource_path.get_file().get_basename(),
		roundi(rect.position.x / rect.size.x),roundi(rect.position.y / rect.size.y),
		roundi(dims.x/rect.size.x),roundi(dims.y/rect.size.y)]

func _ready() -> void:
	if OS.get_cmdline_user_args().size()>1:
		preload("res://tools/court_mesh.gd").bake(self,OS.get_cmdline_user_args()[1])
	var catalog := {"heroes":{},"enemies":{},"icons":{},"blessings":{},"labels":SkillArt.LABELS,"moves":SkyActor.MOVES,"seats":{}}
	if OS.get_cmdline_user_args().size()>1:
		catalog.rig=preload("res://tools/court_motion.gd").bake(self,OS.get_cmdline_user_args()[1])
	catalog.rush=SkyArena.RUSH_SKILLS
	catalog.melee=SkyActor.ALIGNMENT.keys().filter(SkyActor.Motion.melee)
	catalog.chain=ArenaFX.CHAIN
	catalog.contacts={}
	catalog.tiers={}
	for key in ArenaFX.SIGNATURE_TIMES.keys()+ArenaFX.ULTIMATE_TIMES.keys():
		register_timing(catalog,key)
	catalog.conditions=ArenaUnit.Tags.schema
	catalog.contactBadges=GameUI.CONTACT_BADGES
	catalog.skills={}
	catalog.markCosts={}
	catalog.portraits={}
	catalog.cuts={}
	catalog.itemCuts=SkillArt.ITEM_CUTS
	for id in SkillArt.ITEM_CUTS.values():catalog.cuts[id]="cut-"+id
	for id in ProfileArt.IDS:
		if FileAccess.file_exists("res://assets/sky/profiles/cuts/"+id+".png"):catalog.cuts[id]="cut-"+id
		var eye:=SkillCutin.eye(id)
		catalog.portraits[id]=["stand_%02d"%(1+ProfileArt.IDS.find(id)/2),eye.x/1254.,eye.y/1254.,eye.z/1254.]
	catalog.cast = Soundscape.CAST
	catalog.openers = GameManager.voices.OPENERS
	catalog.voiceMoves = GameManager.voices.MOVES
	catalog.impact=roundi(ArenaFX.IMPACT*1000)
	catalog.interval=roundi(ArenaFX.INTERVAL*1000)
	catalog.volumes = SFXManager._VOLUMES
	catalog.elements = {}
	catalog.signatures=ArenaFX.SIGNATURES
	catalog.throws=ArenaFX.THROWS
	catalog.motifs=preload("res://ui/court/impact.gd").MOTIF
	catalog.runes=preload("res://ui/court/impact.gd").ICON
	catalog.colors={}
	for family in ArenaFX.COLORS:catalog.colors[family]="#"+ArenaFX.COLORS[family].to_html(false)
	catalog.tints={}
	for key in ArenaFX.TINT:catalog.tints[key]="#"+ArenaFX.TINT[key].to_html(false)
	catalog.limited=[]
	catalog.heavy=[]
	for file in DirAccess.get_files_at("res://resources/characters/skills"):
		if file.ends_with(".tres"):
			var skill:=load("res://resources/characters/skills/"+file) as SkillData
			if skill:register_skill(catalog,skill)
	for family in ArenaFX.ELEMENTS:
		for skill_name in ArenaFX.ELEMENTS[family]:
			catalog.elements[skill_name] = family
	for count in BattleCourt.SEATS:
		catalog.seats[count] = BattleCourt.SEATS[count].map(func(v: Vector3): return [v.x,v.y,v.z])
	var names := ["聚气","飞雷神拔除","花树界降临","木龙之术","回春","斩魂"]
	names.append_array(CharacterRegistry.EXTRA_OWNERS.keys())
	for cd in CharacterRegistry.ENTRIES:
		for sk in cd.resource.skills:
			if not names.has(sk.skill_name): names.append(sk.skill_name)
	for cd in CharacterRegistry.ENTRIES:
		var c: CharacterData = cd.resource
		var entry := {"name":c.character_name,"short":CharacterRegistry.short_name(c),"grade":c.grade,
			"hp":c.max_hp,"role":cd.role,"tags":c.tags,"skills":[],"portrait":c.portrait.resource_path,
			"profile":ProfileArt.IDS.find(cd.id),"sprite":ResourceLoader.exists(SkyActor.sheet_path(cd.id))}
		for sk in c.skills:
			register_skill(catalog,sk)
			entry.skills.append({"name":sk.skill_name,"description":sk.description,"cost":sk.energy_cost,
				"passive":sk.is_passive,"min":sk.min_range,"max":sk.max_range,"limited":sk.is_limited})
		catalog.heroes[cd.id] = entry
		var icons := {}
		for key in names:
			var art := crop(SkillArt.named(c,key))
			if art: icons[key] = art
		catalog.icons[cd.id] = icons
	for key in SkillArt.BLESSINGS:
		catalog.blessings[key] = crop(SkillArt.blessing(key))
	for file in DirAccess.get_files_at("res://resources/characters/tower"):
		if file.ends_with(".tres"):
			var c := load("res://resources/characters/tower/"+file) as CharacterData
			var id := "enemy"+str(catalog.enemies.size())
			var sprite:String=SkyActor.TOWER_CAST.get(c.character_name,"")
			var icons:={}
			for sk in c.skills:
				register_timing(catalog,sk.skill_name,sk)
				if sk.skill_name in SkillArt.SPIRE:icons[sk.skill_name]=crop(SkillArt.icon(c,sk))
			if sprite and icons:catalog.icons[sprite]=icons
			if sprite and FileAccess.file_exists("res://assets/sky/profiles/cuts/"+sprite+".png"):
				catalog.cuts[sprite]="cut-"+sprite
			catalog.enemies[c.source_path()] = {"id":id,"name":c.character_name,
				"portrait":c.portrait.resource_path if c.portrait else "",
				"sprite":sprite}
	var out := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	out.store_string(JSON.stringify(catalog,"",false))
	out.close()
	get_tree().quit()

func register_skill(catalog:Dictionary,skill:SkillData) -> void:
	register_timing(catalog,skill.skill_name,skill)
	if skill.resource_path:catalog.skills[skill.resource_path]=skill.skill_name
	if skill.ftg_cost:catalog.markCosts[skill.skill_name]=skill.ftg_cost
	if skill.is_limited and skill.skill_name not in catalog.limited:catalog.limited.append(skill.skill_name)
	if (skill.energy_cost>=4 or skill.is_limited) and skill.skill_name not in catalog.heavy:
		catalog.heavy.append(skill.skill_name)

func register_timing(catalog:Dictionary,key:String,skill:SkillData=null) -> void:
	var rank:=ArenaFX.tier(key,skill)
	catalog.tiers[key]=rank
	catalog.contacts[key]=roundi(ArenaFX.contact(key,rank)*1000.)
