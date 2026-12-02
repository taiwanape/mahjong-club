extends SceneTree
func _init() -> void:
	go()
func go() -> void:
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var m: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.age_ok = true
	m.show_menu()
	await create_timer(3).timeout
	print("menu fps ", Performance.get_monitor(Performance.TIME_FPS))
	m.auto_btn.button_pressed = true
	m.speed = 2
	m.start_game()
	await create_timer(8).timeout
	for k in 3:
		await create_timer(1).timeout
		print("game fps ", Performance.get_monitor(Performance.TIME_FPS), " process ms ", Performance.get_monitor(Performance.TIME_PROCESS) * 1000, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
