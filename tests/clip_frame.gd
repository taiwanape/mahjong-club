extends SceneTree
## 讓對家播一支動作影片,依時間截幾張。godot --path . -s res://tests/clip_frame.gd -- <輸出資料夾> <角色> <動作>

const Cast := preload("res://scripts/cast.gd")

func _init() -> void:
	run()

func run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5:
		await process_frame
	main.age_ok = true
	main.speed = 0.2
	var who: String = args[1]
	var others := Cast.ROSTER.filter(func(x: String) -> bool: return x != who)
	Cast.choose([others[0], who, others[1]])
	main.start_game()
	await create_timer(1.0).timeout
	main.table.perform(2, args[2])
	for i in 6:
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].path_join("c%d.png" % i))
	quit()
