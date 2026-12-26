## 两个版本共用的渲染基准。以 --disable-vsync 运行，不使用固定时间步或无头模式。
extends Node

const ROSTER := ["minato","sasuke","big_herta","naruto_fy","sakura","emiya","shisui_new","mightgai"]
const CASTS := [[0,1,"飞雷神"],[1,0,"千鸟"],[3,2,"螺旋手里剑"],[6,5,"日影舞"],
	[0,7,"螺旋丸"],[1,2,"豪火球之术"],[2,4,"魔法"],[5,3,"无限剑制"]]
var arena: SkyArena

func _ready() -> void:
	if DisplayServer.get_name()=="headless" or Engine.max_fps>0:
		push_error("请在不锁帧的图形环境中运行场地基准")
		get_tree().quit(1)
		return
	SettingsManager.reduced_fx=false
	SettingsManager.anim_speed=1.
	SettingsManager.gesture_timeout=120
	SettingsManager.sfx_enabled=false
	var players:=[]
	for id in ROSTER:
		players.append({"character":CharacterRegistry.get_character(id),"name":id,"is_human":true})
	SceneManager.last_game_config={"players":players}
	var battle:=preload("res://scenes/main.tscn").instantiate()
	add_child(battle)
	arena=battle.get_node("GameUI").players_container
	for i in 15:await get_tree().process_frame
	for i in range(1,8):GameManager.submit_odd_even(i,i==7)
	var enemy:=GameManager.get_player(1)
	enemy.ftg_marked_by.assign([0])
	enemy.shield=2.
	arena.cards[1].refresh()
	print("SURFACE ",RenderingServer.get_video_adapter_name()," / ",get_window().size," / ",arena.stage.viewport.size)
	# 编译各类技能材质后再计时。只回放显示事件，避免随机 AI 改变负载。
	for i in CASTS.size():
		cast(i)
		await get_tree().create_timer(.095).timeout
	await get_tree().create_timer(1.5).timeout
	await sample("idle",4.)
	await sample("casts",8.)
	GameManager.end_session()
	battle.queue_free()
	Soundscape.stop_audio()
	SFXManager.stop_audio()
	for i in 15:await get_tree().process_frame
	OS.delay_msec(200)
	get_tree().quit()

func cast(index:int) -> void:
	var a:Array=CASTS[index]
	arena.play_skill([{"attacker_id":a[0],"target_id":a[1],"skill_name":a[2],
		"effect_type":SkillEffect.EffectType.DAMAGE,"result":{"damage_dealt":2.}}])

func sample(tag:String,seconds:float) -> void:
	var values:=PackedFloat64Array()
	var issued:=0
	var start:=Time.get_ticks_usec()
	var prev:=start
	var draws:=0.
	var frames:=Engine.get_frames_drawn()
	while prev-start<seconds*1e6:
		if tag=="casts" and issued<CASTS.size() and prev-start>=issued*1000000:
			cast(issued)
			issued+=1
		await get_tree().process_frame
		var now:=Time.get_ticks_usec()
		values.append(float(now-prev)/1000.)
		prev=now
		draws+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var drawn:=Engine.get_frames_drawn()-frames
	values.sort()
	print("BENCH ",JSON.stringify({"scene":tag,"n":values.size(),"seconds":(prev-start)/1e6,
		"fps":drawn*1e6/(prev-start),"median_ms":values[values.size()/2],"p95_ms":values[int(values.size()*.95)],
		"p99_ms":values[int(values.size()*.99)],"draws":draws/values.size(),"casts":issued}))
