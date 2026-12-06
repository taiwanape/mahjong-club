extends SceneTree
## 開一局,三家同時做某個動作,影片播到 t 秒時截圖。
## godot --path . -s res://tests/act_frame.gd -- <輸出png> <動作> <秒> [右家 對家 左家]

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
	if args.size() >= 6:
		load("res://scripts/cast.gd").choose([args[3], args[4], args[5]])
	main.speed = 2
	main.start_game()
	await create_timer(1.5).timeout
	for s in range(1, 4):
		main.table.perform(s, args[1])
	await create_timer(float(args[2])).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	quit()
