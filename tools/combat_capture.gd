## 图形验收。以 --fixed-fps 60 启动，-- 后给输出目录和可选的招式编号。
## 每次都由正式主场景处理出拳、扣费、结算、受击和终结。固定时间步只用于录制。
extends Node

const CASES := {
	"rush":["sasuke","千鸟",2,1],
	"flame":["sasuke","豪火球之术",4,2],
	"wind":["naruto_fy","螺旋手里剑",4,2],
	"heal":["sakura","治疗",2,0],
	"gate":["mightgai","夜凯",2,1],
	"finish":["minato","螺旋丸",2,1],
	"crowd":["naruto_fy","螺旋手里剑",8,6],
	"basic":["sakura","普攻",2,1],
	"block":["sasuke","千鸟",2,1],
	"immune":["sasuke","千鸟",2,1],
	"twin":["mightgai","夜凯",2,1],
	"tower":["sasuke","豪火球之术",2,1],
	"combo":["shisui_new","日影舞",4,1],
	"field":["emiya","无限剑制",2,0],
	"pressure":["mightgai","昼虎",2,1],
	"power":["sakura_fy","怪力",2,1],
	"storm":["sasuke2","麒麟",4,2],
	"lance":["sasuke2","千鸟锐枪",2,1],
	"sphere":["naruto","螺旋丸",2,1],
	"breath":["izuna","火遁·豪火球",2,1],
	"seal":["hashirama","明神门",2,1],
	"wood":["edohashirama","仙法·真数千手",4,-1],
	"blade":["shisui","宇智波流·日晕舞",2,1],
	"verdict":["xiye","第七圣典·断罪死",2,1],
	"tails":["minato","漂泊九尾",4,0],
	"doll":["herta","普攻",2,1],
	"prism":["big_herta","魔法",4,2],
	"moth":["oberon","于彼方点缀的梦之童话",2,1],
	"bless":["caster","Around Caliburn",4,1],
	"relay":["shisui","宇智波流·日晕舞",2,1],
	"delayed":["shisui","须佐能乎·斩",2,1],
	"follow":["herta","普攻",4,1],
	"medic":["医疗兵","治疗",4,1],
	"medic_hit":["医疗兵","普攻",2,1],
	"sorcerer":["术师","麻痹术",4,1],
	"berserker":["狂战士","重劈",2,1],
	"assassin":["影刃","暗杀",2,1],
	"guard":["铁盾兵","举盾",2,0],
	"blast":["爆破手","自爆",4,1],
	"rock":["石像鬼","普攻",2,1],
	"bloom":["克罗狄亚","地狱魔杀",2,1],
	"seer":["异种","普攻",4,1],
	"courier":["训练兵","普攻",4,1],
	"warden":["铁盾兵","普攻",4,1],
	"gargoyle":["石像鬼","石化皮肤",2,0],
	"sima":["司马懿（狂）","普攻",2,1],
	"ruin":["破败王者（怒）","普攻",2,1],
	"ruin4":["破败王者（怒）","普攻",4,1],
	"win_ruined_king":["破败王者（怒）","普攻",2,1],
	"fist":["edohashirama","木人之术",4,1],
	"toad":["漩涡鸣人（仙人模式）","蛙组手",4,1],
	"sage":["漩涡鸣人（仙人模式）","仙法·超大玉螺旋丸",4,1],
	"wrath":["宙斯（幻象）","神大罚",2,1],
	"thunder":["宙斯（幻象·二阶段）","神大罚",4,1],
	"summon":["宙斯（幻象）","变异军团",2,0]
}
const OTHERS := ["hashirama","sakura_fy","naruto","sakura","sasuke2","big_herta","oberon"]
var folder:String
var battle:Node
var arena:SkyArena
var errors:=0

func frames(n:int) -> void:
	for i in n:await get_tree().process_frame

func shot(tag:String) -> void:
	if folder=="movie":return
	var image:=get_viewport().get_texture().get_image()
	if image.save_png(folder.path_join(tag+".png"))!=OK:
		push_error("截图写入失败 "+tag)
		errors+=1

func setup_case(tag:String,case:Array) -> void:
	var win:=tag.begins_with("win_")
	var players:=[]
	var tower_path:="res://resources/characters/tower/%s.tres"%case[0]
	var tower:=tag=="tower" or ResourceLoader.exists(tower_path)
	for i in case[2]:
		var cd:CharacterData=load(tower_path) if tower and i==0 and tag!="tower" else CharacterRegistry.get_character(case[0] if i==0 else OTHERS[i-1])
		var team:int=1+i/2 if tag=="medic" else 0
		players.append({"name":CharacterRegistry.short_name(cd),"character":cd,"is_human":true,"team_id":team})
	SceneManager.last_game_config={"players":players,"tower_mode":tower,"allow_watch":case[2]>2}
	battle=preload("res://scenes/main.tscn").instantiate()
	var ui:GameUI=battle.get_node("GameUI")
	if tower:ui.ready.connect(ui.apply_tower_theme)
	add_child(battle)
	arena=ui.players_container
	await frames(6)
	var actor:=GameManager.get_player(0)
	var target:=GameManager.get_player(1 if case[3]<0 or tag=="tails" else case[3])
	if tag in ["gate","twin","win_mightgai_gate"]:
		actor.gate_count=7
		GameManager._process_gate_open(actor)
		if tag=="twin":actor.clone_count=1
	if tag=="combo":
		actor.phantom_count=3
		GameManager.hiroari_targets_required.disconnect(ui._on_hiroari_targets_required)
	if tag=="storm":actor.unlocked_skills.append(preload("res://resources/characters/skills/kirin.tres"))
	if tag=="verdict":actor.hp=3.
	if tag in ["wrath","thunder"]:actor.hp=20.
	if tag in ["follow","medic"]:target.hp=5.
	if tag=="sima":actor.fury_marks=3
	if tag=="finish":target.hp=2.
	if win:target.hp=.5
	if tag=="heal":actor.hp=4.
	if tag=="block":target.shield=3.
	if tag=="immune":target.invincible_turns=2
	var skill:=GameManager._get_skill_by_name(actor,case[1])
	if not skill:
		push_error("没有技能 "+tag)
		errors+=1
		return
	actor.energy=4 if tag=="relay" else skill.energy_cost
	ui._refresh_all_cards()
	await frames(48)
	shot(tag+"-idle")
	if case[2]>=5:
		for p in GameManager._players:GameManager.submit_odd_even(p.player_id,p==actor)
	else:
		for p in GameManager._players:GameManager.submit_gesture(p.player_id,1 if p==actor else 2)
	GameManager._resolve_timer.stop()
	GameManager._on_resolve_timer_timeout()
	if case[0]=="emiya":ui._submit_project_choice(-1,"")
	if case[0]=="oberon":
		ui._dismiss_target_pick_dialog()
		GameManager.submit_night_curtain(0,false)
	await frames(40)
	var old_hp:=target.hp
	if tag=="verdict":seed(1)
	if not GameManager.submit_action(0,PlayerState.ActionType.USE_SKILL,actor.get_all_skills().find(skill),case[3]):
		push_error("提交失败 %s %s"%[tag,GameManager._current_phase])
		errors+=1
		return
	if tag=="combo":GameManager.submit_hiroari_targets(0,[1,2,3,1])
	if tag=="blade":ui._submit_hiano_interrupt(0,0)
	if tag=="relay":ui._submit_hiano_interrupt(0,2)
	if case[0]=="caster" and skill.energy_cost>0:
		ui._dismiss_target_pick_dialog()
		GameManager.submit_lake_blessing(0,0)
	if win and tower:
		# 测试直接进入 Main，缺少外层的楼层切换。仅在对局判胜后请求同一个收尾镜头。
		var result:=GameManager._match_record
		arena.stage.finish(result.winner_id,result.winning_team_id)
	print("RELEASE ",tag," frame=",Engine.get_process_frames()," skill=",case[1]," hp=",target.hp," cost=",skill.energy_cost," balance=",actor.energy," at=",arena._impact_remaining)
	var contact:=arena._impact_remaining
	if arena.stage.fx.shots:contact=arena.stage.fx.shots.back().end
	var hit:=ceili(contact*60.-.00001)
	if hit==0:hit=23
	var taps:={9:"windup",hit-5:"launch",hit+1:"impact",hit+9:"wave",hit+36:"recover"}
	if hit>22:taps[hit-10]="drive"
	if hit>35:taps[roundi(hit*.43)]="reveal"
	if hit>48:taps[hit-16]="coil"
	if arena.stage.finale:
		taps[hit+52]="victory"
		taps[hit+89]="salute"
	if win:
		if not arena.stage.finale:
			push_error("未判胜 "+tag)
			errors+=1
		taps={hit+1:"impact",hit+63:"victory"}
	var sync:={}
	var card:ArenaUnit=arena.cards[target.player_id]
	if tag in ["combo","blade","relay","follow"]:
		for i in arena.stage.fx.shots.size():
			var step:=ceili(arena.stage.fx.shots[i].end*60.-.00001)
			taps[step]="cut%d"%i
	if tag in ["ruin","ruin4"]:
		taps.merge({4:"plant",9:"raise",18:"thrust",29:"brake",32:"lower",50:"return"},true)
	var tail:=floori(arena.stage.finale.END*60.)-7 if arena.stage.finale else 0
	for i in (hit+tail if tail else maxi(98,hit+84)):
		await get_tree().process_frame
		if not sync.has("life") and card.shown_hp()!=old_hp:sync.life=i+1
		if not sync.has("effect") and arena.stage.fx.pulses.any(func(p):return p.kind!="clone"):sync.effect=i+1
		if not sync.has("pose") and card.actor._move in ["hit","wound","fall","block"]:sync.pose=i+1
		if not sync.has("label"):
			for item in arena.get_children():
				if item is Label and item.visible and not item.text.begins_with("燃烧") and item.text!="分身消散":
					sync.label=i+1
					break
		if taps.has(i+1):shot(tag+"-"+taps[i+1])
		# 固定时间截帧和按各技能实际接触点的截帧分开，方便比较调速前后。
		if not win and i+1 in [24,48]:shot(tag+"-t"+str(i+1))
	print("TIMING ",tag," ",JSON.stringify(sync))

func _ready() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()=="headless":
		push_error("需要真实图形环境及截图目录")
		get_tree().quit(1)
		return
	folder=args[0]
	if folder!="movie":DirAccess.make_dir_recursive_absolute(folder)
	SettingsManager.gesture_timeout=120
	SettingsManager.anim_speed=1.
	SettingsManager.reduced_fx=false
	SettingsManager.volumes.music=0.
	SettingsManager.volumes.voice=0.
	SettingsManager.volumes.ambience=0.
	Soundscape.apply_levels()
	SFXManager.set_enabled(folder=="movie")
	print("CAPTURE ",RenderingServer.get_video_adapter_name()," ",get_window().size)
	for tag in (args.slice(1) if args.size()>1 else CASES.keys()):
		var sample:Array=CASES.get(tag,[])
		if tag.begins_with("win_") and tag.trim_prefix("win_") in ProfileArt.IDS:
			var hero:String=tag.trim_prefix("win_")
			sample=["mightgai" if hero=="mightgai_gate" else hero,"普攻",2,1]
		if sample.is_empty():
			push_error("未知样本 "+tag)
			errors+=1
			continue
		await setup_case(tag,sample)
		GameManager.end_session()
		battle.queue_free()
		await frames(3)
	Soundscape.stop_audio()
	SFXManager.stop_audio()
	await frames(5)
	OS.delay_msec(200)
	print("CAPTURE_DONE errors=",errors)
	get_tree().quit(1 if errors else 0)
