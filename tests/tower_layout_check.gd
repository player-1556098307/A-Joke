## 塔选人布局检查：返回按钮存在性/可见性/遮挡检测
extends Node

var _fail_count: int = 0

func _fail(message: String) -> void:
	_fail_count += 1
	print("FAIL: ", message)

func _finish() -> void:
	print("SUMMARY toolbar checks failed=",_fail_count)
	get_tree().quit(1 if _fail_count else 0)

func _ready() -> void:
	print("=== 塔选人布局检查 ===")
	await get_tree().process_frame
	var frame := Control.new()
	frame.size = Vector2(960, 540)
	add_child(frame)
	var sel = (load("res://scenes/tower/tower_select.tscn") as PackedScene).instantiate()
	frame.add_child(sel)
	await get_tree().process_frame

	# 回归脚本单独启动负例，确认前置检查失败不会被后续成功覆盖。
	var args := OS.get_cmdline_user_args()
	var fault := args[1] if args.size() == 2 and args[0] == "--fault" else ""
	var saved: Vector2
	match fault:
		"overlap":
			saved = sel._start_btn.position
			sel._start_btn.position = sel._back.position
		"scroll":
			saved = sel._roster.size
			sel._roster.size.y += 200
		"z": sel._back.z_index = 99
		"missing_start": sel._start_btn.name = "NoStart"
		"missing_scroll": sel._roster.name = "NoScroll"
		"missing_back": sel._back.text = "NoBack"
		"missing_slot": sel._slot_buttons.clear()

	# 1. 查找返回按钮
	var back: Button = null
	for c in sel.get_children():
		if c is Button and c.text == "← 返回":
			back = c
			break
	print("返回按钮存在: ", back != null)
	var start_btn := sel.get_node_or_null("Start") as Button
	var scroll := sel.find_child("CharacterList",true,false) as SkyRoster
	if back == null:
		_fail("未找到返回按钮")
	if not start_btn:
		_fail("未找到开始按钮")
	if not scroll:
		_fail("未找到滚动区")
	if sel._slot_buttons.is_empty() or not is_instance_valid(sel._slot_buttons[0]):
		_fail("未找到槽位条")
	if _fail_count:
		_finish()
		return

	print("返回按钮 visible=", back.visible, " pos=", back.position, " size=", back.size)
	print("返回按钮 z_index=", back.z_index)
	print("返回按钮 global_rect=", back.get_global_rect())

	# 2. 开始按钮应靠右，不与返回按钮重叠
	print("开始按钮 global_rect=", start_btn.get_global_rect())
	if start_btn.get_global_rect().intersects(back.get_global_rect()):
		_fail("开始按钮与返回按钮重叠")
	else:
		print("PASS: 开始按钮与返回按钮不重叠")

	# 3. 滚动区底部不得超过槽位条顶部
	var s_rect := scroll.get_global_rect()
	print("滚动区 global_rect=", s_rect, " 底部=", s_rect.end.y)
	if s_rect.end.y > sel._slot_buttons[0].get_global_rect().position.y:
		_fail("滚动区底部与槽位条重叠")
	else:
		print("PASS: 滚动区底部不重叠")

	# 4. z_index 置顶
	if back.z_index >= 100:
		print("PASS: 返回按钮 z_index 置顶")
	else:
		_fail("返回按钮未置顶")

	match fault:
		"overlap": sel._start_btn.position = saved
		"scroll": sel._roster.size = saved
		"z": sel._back.z_index = 100
		"missing_selection": sel._roster._selected = null

	for window in [Vector2(960,540),Vector2(1200,540),Vector2(960,720)]:
		frame.size = window
		await get_tree().process_frame
		await get_tree().process_frame
		if sel.size != window:
			_fail("选人界面尺寸未跟随窗口 %s" % window)
		if not is_instance_valid(start_btn) or not is_instance_valid(scroll) or not is_instance_valid(back):
			_fail("调整窗口后缺少控件 %s" % window)
			continue
		var picked: Control = scroll._items.get(scroll._selected)
		if not is_instance_valid(picked) or not scroll.get_global_rect().grow(1).encloses(picked.get_global_rect()):
			_fail("调整窗口后选中角色不在视野内 %s" % window)
		if back.z_index<100 or not back.visible or not start_btn.visible:
			_fail("返回按钮未置顶或按钮不可见 %s" % window)
		var bounds: Rect2 = sel.get_global_rect()
		if not bounds.encloses(start_btn.get_global_rect()) or start_btn.get_global_rect().intersects(back.get_global_rect()):
			_fail("开始按钮越界或与返回按钮重叠 %s" % window)
		for btn in sel._slot_buttons:
			if not is_instance_valid(btn) or not bounds.encloses(btn.get_global_rect()) or scroll.get_global_rect().intersects(btn.get_global_rect()):
				_fail("槽位缺失、越界或与滚动区重叠 %s" % window)
	_finish()
