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
	var catalog := {"heroes":{},"enemies":{},"icons":{},"blessings":{},"labels":SkillArt.LABELS,"moves":SkyActor.MOVES}
	var names := ["聚气","飞雷神拔除","花树界降临","木龙之术","回春","斩魂"]
	names.append_array(CharacterRegistry.EXTRA_OWNERS.keys())
	for cd in CharacterRegistry.ENTRIES:
		for sk in cd.resource.skills:
			if not names.has(sk.skill_name): names.append(sk.skill_name)
	for cd in CharacterRegistry.ENTRIES:
		var c: CharacterData = cd.resource
		var entry := {"name":c.character_name,"short":CharacterRegistry.short_name(c),"grade":c.grade,
			"hp":c.max_hp,"role":cd.role,"tags":c.tags,"skills":[],"portrait":c.portrait.resource_path,
			"profile":ProfileArt.IDS.find(cd.id),"sprite":ResourceLoader.exists(SkyActor.ART+cd.id+".png")}
		for sk in c.skills:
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
			catalog.enemies[c.source_path()] = {"id":id,"name":c.character_name,
				"portrait":c.portrait.resource_path if c.portrait else "",
				"sprite":SkyActor.TOWER_CAST.get(c.character_name,"")}
	var out := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	out.store_string(JSON.stringify(catalog,"",false))
	out.close()
	get_tree().quit()
