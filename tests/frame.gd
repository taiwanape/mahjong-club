extends SceneTree
## 開一局、等幾秒截一張牌桌。godot --path . -s res://tests/frame.gd -- <輸出png> [右家 對家 左家]

func _init() -> void:
	run()

func run() -> void:
	await process_frame
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5:
		await process_frame
	main.age_ok = true
	var args := OS.get_cmdline_user_args()
	if args.size() >= 4:
		load("res://scripts/cast.gd").choose([args[1], args[2], args[3]])
	main.speed = 2
	main.start_game()
	await create_timer(6.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
