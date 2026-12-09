extends SceneTree
## 實際啟動主場景、以真實滑鼠事件操作並截圖。
## godot --path . -s res://tests/shots.gd -- <輸出資料夾>

var out := ""
var main: Control


func _init() -> void:
	out = OS.get_cmdline_user_args()[0]
	run()


func shot(n: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))


func click(pos: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = pos
		e.global_position = pos
		root.push_input(e, true)
		await process_frame


func until(cond: Callable, sec := 60.0) -> bool:
	var t := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t > sec * 1000:
			printerr("TIMEOUT")
			return false
		await process_frame
	return true


func run() -> void:
	await process_frame
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 10:
		await process_frame
	await shot("0_gate")
	main.age_ok = true
	main.show_menu()
	for i in 5:
		await process_frame
	await shot("1_menu")
	var C: GDScript = load("res://scripts/cast.gd")
	C.load_save()
	main._show_gallery()
	await process_frame
	await shot("8_gallery")
	main._show_outfit("xiaotao", main.show_menu)
	await process_frame
	await shot("9_profile")
	main._show_pick()
	await process_frame
	await shot("1b_pick")
	main.speed = 2
	main.start_game()
	var g: RefCounted = main.g
	# 玩家:用滑鼠出牌 3 次;遇到吃碰一律按第一個按鈕
	var discards := 0
	var claims := 0
	while discards < 14 and g.phase != 3:
		if not await until(func() -> bool: return main.waiting or g.phase == 3):
			break
		if g.phase == 3:
			break
		if main.table.interactive:
			var h: Array = main.table.display_hand()
			var i: int = h.size() - 1
			while not g.can_discard(h[i]):
				i -= 1
			var n: int = g.players[0].discarded.size()
			await click(main.table.tile_point(i))
			print("mouse discard ok=", g.players[0].discarded.size() == n + 1)
			discards += 1
		else:
			await process_frame
			if claims == 0:
				await shot("2_claim")
			claims += 1
			var b: Button = main.actions.get_child(0)
			print("claim click ", b.text)
			await click(b.get_global_rect().get_center())
		await process_frame
	await shot("3_table")
	var cut: Control = load("res://scripts/cutin.gd").new()
	cut.seat = 1
	cut.text = "自摸"
	main.add_child(cut)
	await create_timer(0.9).timeout
	await shot("7_cutin")
	cut.queue_free()
	# 全自動到結算,再續到終局
	main.auto_btn.button_pressed = true
	if main.waiting:
		main._submit({"a": "auto"})
	Engine.time_scale = 12.0
	var hands := 0
	var shown_win := false
	while not g.game_over:
		if not await until(func() -> bool: return main.overlay != null or g.game_over):
			break
		if g.game_over:
			break
		hands += 1
		main.auto_btn.button_pressed = false
		for i in 4:
			await process_frame
		if not shown_win and (hands == 1 or g.result.type == "win"):
			shown_win = g.result.type == "win"
			await shot("4_result")
			main.overlay.hide()
			await shot("5_reveal")
			main.overlay.show()
		main.auto_btn.button_pressed = true
		main._submit({"a": "next"})
		await process_frame
		await process_frame
	for i in 5:
		await process_frame
	await shot("6_final")
	print("finished hands=", hands, " over=", g.game_over)
	main.get_tree().reload_current_scene()
	for i in 5:
		await process_frame
	quit()
