extends Control
## 選單、牌局流程與對話框。

const Game := preload("res://scripts/game.gd")
const AI := preload("res://scripts/ai.gd")
const Table := preload("res://scripts/table.gd")
const Art := preload("res://scripts/tile_art.gd")
const Rules := preload("res://scripts/rules.gd")
const CutIn := preload("res://scripts/cutin.gd")
const MENU_ART := preload("res://art/club.webp")
const Cast := preload("res://scripts/cast.gd")
const Stage := preload("res://scripts/stage.gd")
static var age_ok := false
const Scorer := preload("res://scripts/scorer.gd")
const SPEEDS := [1.0, 0.6, 0.22]

signal human_action(action: Dictionary)

var g := Game.new()
var ai := AI.new()
var table: Table
var actions: HBoxContainer
var top_bar: HBoxContainer
var overlay: Control
var auto_btn: Button
var speed := 1
var rounds := 1
var sound := true
var backdrop: Control
var assisted := false   # 本局用過自動代打則不計好感度
var waiting := false
var pass_action := false   # 空白鍵可「過」
var _click: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _chime: AudioStreamPlayer


func _ready() -> void:
	Cast.load_save()
	theme = _make_theme()
	_click = _make_sound(0.07, 900.0, 60.0, 0.75)
	_voice = AudioStreamPlayer.new()
	add_child(_voice)
	_chime = _make_sound(0.5, 660.0, 7.0, 0.05)
	table = Table.new()
	table.size = Vector2(1280, 720)
	add_child(table)
	table.two_tap = DisplayServer.is_touchscreen_available()
	table.tile_clicked.connect(func(k: int) -> void: _submit({"a": "discard", "kind": k}))

	actions = HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.position = Vector2(290, 558)
	actions.size = Vector2(800, 48)
	add_child(actions)

	top_bar = HBoxContainer.new()
	top_bar.position = Vector2(920, 20)
	top_bar.size = Vector2(246, 36)
	top_bar.alignment = BoxContainer.ALIGNMENT_END
	add_child(top_bar)
	var hint := _button("提示", func() -> void:
		if table.interactive:
			table.suggested = ai.choose_discard(g, 0)
			table.queue_redraw())
	auto_btn = _button("自動", func() -> void:
		if auto_btn.button_pressed and waiting:
			_submit({"a": "auto"}))
	auto_btn.toggle_mode = true
	var quit_btn := _button("選單", func() -> void: get_tree().reload_current_scene())
	for b: Button in [hint, auto_btn, quit_btn]:
		b.custom_minimum_size = Vector2(72, 34)
		b.add_theme_font_size_override("font_size", 16)
		top_bar.add_child(b)
	if age_ok:
		show_menu()
	else:
		_age_gate()


func _age_gate() -> void:
	top_bar.hide()
	table.hide()
	_make_backdrop()
	var v := _dialog(0.6)
	v.custom_minimum_size.x = 460
	v.add_child(_label("成年人限定", 40, Color("ffdf8f")))
	v.add_child(_label("本遊戲含成熟、曖昧的內容(無裸露)。\n角色均為虛構成年人。\n未滿 18 歲請離開。", 18))
	var enter := _button("我已滿 18 歲,進入", func() -> void:
		age_ok = true
		show_menu())
	_make_hot(enter)
	v.add_child(enter)
	v.add_child(_button("離開", func() -> void:
		if OS.has_feature("web"):
			JavaScriptBridge.eval("location.replace(\"about:blank\")")
		else:
			get_tree().quit()))


## 台詞泡泡加配音;key 對應 Cast.LINES。
func _speak(seat: int, key: String) -> void:
	table.speak(seat, Cast.line(seat, key))
	_play_voice(seat, key)


func _play_voice(seat: int, key: String) -> void:
	var s := Cast.voice(seat, key)
	if s and sound:
		_voice.stream = s
		_voice.play()


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and e.keycode == KEY_SPACE and pass_action:
		_submit({"a": "pass"})


# ------------------------------------------------------------ 介面元件

func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = Art.ui_font()
	t.default_font_size = 18
	var mk := func(c: Color, b: Color) -> StyleBoxFlat:
		var s: StyleBoxFlat = Art.box(c, 10, b, 2).duplicate()
		s.content_margin_left = 14
		s.content_margin_right = 14
		s.content_margin_top = 4
		s.content_margin_bottom = 4
		s.border_width_bottom = 5
		s.shadow_color = Color(0, 0, 0, 0.45)
		s.shadow_size = 4
		s.shadow_offset = Vector2(0, 2)
		return s
	t.set_stylebox("normal", "Button", mk.call(Color("3a1f45"), Color("b08a45")))
	t.set_stylebox("hover", "Button", mk.call(Color("5a3168"), Color("ffd98a")))
	t.set_stylebox("pressed", "Button", mk.call(Color("8a5a16"), Color("ffd98a")))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	return t


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(84, 46)
	b.pressed.connect(cb)
	return b


func _label(text: String, size_: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## 建立置中的對話框並回傳內容容器。
func _dialog(dim := 0.55) -> VBoxContainer:
	_close_overlay()
	overlay = ColorRect.new()
	overlay.color = Color(0, 0.04, 0.03, dim)
	overlay.size = Vector2(1280, 720)
	add_child(overlay)
	var center := CenterContainer.new()
	center.size = Vector2(1280, 720)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	var sb: StyleBoxFlat = Art.box(Color(0.11, 0.05, 0.14, 0.95), 18, Color("d9ae58"), 3).duplicate()
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 18
	sb.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	return v


func _close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null


func _make_sound(length: float, freq: float, decay: float, noise: float) -> AudioStreamPlayer:
	var rate := 22050
	var data := PackedByteArray()
	var n := int(length * rate)
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var v := (sin(TAU * freq * t) + 0.5 * sin(TAU * freq * 1.5 * t)) / 1.5 * (1 - noise) + randf_range(-1, 1) * noise
		data.encode_s16(i * 2, int(v * exp(-t * decay) * 13000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	var p := AudioStreamPlayer.new()
	p.stream = w
	add_child(p)
	return p


func _play(p: AudioStreamPlayer) -> void:
	if sound:
		p.play()


# ------------------------------------------------------------ 選單

func show_menu() -> void:
	top_bar.hide()
	table.hide()
	if backdrop:
		backdrop.queue_free()
	_make_backdrop()
	var v := _dialog(0.0)
	v.custom_minimum_size = Vector2(440, 0)
	overlay.get_child(0).position.x = 330
	var strip := TileStrip.new()
	strip.kinds = [27, 28, 29, 30, 31, 32, 33]
	strip.scale_ = 0.8
	var cc := CenterContainer.new()
	cc.add_child(strip)
	v.add_child(cc)
	var title := _label("夜上海麻將會所", 50, Color("ffdf8f"))
	title.add_theme_font_override("font", Art.tile_font())
	title.add_theme_color_override("font_outline_color", Color("6b1410"))
	title.add_theme_constant_override("outline_size", 14)
	v.add_child(title)
	v.add_child(_label("十六張 · 底 %d / 台 %d" % [Game.BASE, Game.PER_TAI], 18, Color("cdb6d8")))
	v.add_child(_choice("長度", ["一圈", "一將(四圈)"], 0 if rounds == 1 else 1, func(i: int) -> void: rounds = 1 if i == 0 else 4))
	v.add_child(_choice("電腦", ["輕鬆", "標準"], ai.level, func(i: int) -> void: ai.level = i))
	v.add_child(_choice("速度", ["慢", "普通", "快"], speed, func(i: int) -> void: speed = i))
	v.add_child(_choice("出牌", ["點一下", "點兩下"], 1 if table.two_tap else 0, func(i: int) -> void: table.two_tap = i == 1))
	v.add_child(_choice("音效", ["關", "開"], 1 if sound else 0, func(i: int) -> void: sound = i == 1))
	var start := _button("開始遊戲", start_game)
	_make_hot(start)
	start.custom_minimum_size.y = 56
	start.add_theme_font_size_override("font_size", 24)
	v.add_child(start)
	v.add_child(_button("圖鑑 · 好感度", _show_gallery))
	v.add_child(_label("點手牌出牌,空白鍵 = 過;手機請橫放", 15, Color("cdb6d8")))


## 主視覺、燈籠光暈與飄浮光點。
func _make_backdrop() -> void:
	backdrop = TextureRect.new()
	backdrop.texture = MENU_ART
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.size = Vector2(1280, 720)
	add_child(backdrop)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 0.6, 0.2, 0.5), Color(1, 0.4, 0.1, 0)])
	var glow := GradientTexture2D.new()
	glow.gradient = grad
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1, 0.5)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for l: Array in [[Vector2(405, 70), 4.0]]:
		var s := Sprite2D.new()
		s.texture = glow
		s.material = add
		s.position = l[0]
		s.scale = Vector2.ONE * l[1] * 1.3
		backdrop.add_child(s)
		var tw := s.create_tween().set_loops()
		tw.tween_property(s, "modulate:a", 0.45, randf_range(1.2, 2.0)).set_trans(Tween.TRANS_SINE)
		tw.tween_property(s, "modulate:a", 1.0, randf_range(1.2, 2.0)).set_trans(Tween.TRANS_SINE)
	var dot := CPUParticles2D.new()
	dot.texture = glow
	dot.material = add
	dot.amount = 36
	dot.lifetime = 9
	dot.preprocess = 9
	dot.position = Vector2(500, 560)
	dot.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dot.emission_rect_extents = Vector2(520, 180)
	dot.gravity = Vector2(0, -6)
	dot.initial_velocity_min = 6
	dot.initial_velocity_max = 22
	dot.spread = 180
	dot.scale_amount_min = 0.08
	dot.scale_amount_max = 0.2
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0, 0.3, 0.7, 1])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 0.8), Color(1, 1, 0.8), Color(1, 1, 1, 0)])
	dot.color_ramp = fade
	backdrop.add_child(dot)


func _show_gallery() -> void:
	var v := _dialog(0.6)
	for s in range(1, 4):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var info := VBoxContainer.new()
		info.custom_minimum_size.x = 200
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.add_child(_label(Cast.NAMES[s], 26, Color("ffdf8f")))
		info.add_child(_label(Cast.TITLES[s], 15, Color("cdb6d8")))
		var a: int = Cast.affection[Cast.IDS[s]]
		info.add_child(_label("好感度 %d" % a, 18))
		row.add_child(info)
		for lv in 3:
			var st := Stage.new(s, lv, Vector2(130, 180))
			st.locked = lv > Cast.level(s)
			st.caption = "好感 %d 解鎖" % Cast.THRESHOLDS[lv] if st.locked else Cast.OUTFITS[s][lv]
			if not st.locked:
				st.mouse_filter = Control.MOUSE_FILTER_STOP
				st.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				st.gui_input.connect(func(e: InputEvent) -> void:
					if e is InputEventMouseButton and e.pressed:
						_show_outfit(s, lv, _show_gallery))
			row.add_child(st)
		v.add_child(row)
	v.add_child(_button("返回", show_menu))


func _show_outfit(s: int, lv: int, back: Callable, title := "") -> void:
	var v := _dialog(0.75)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	row.add_child(Stage.new(s, lv, Vector2(400, 600)))
	var info := VBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.custom_minimum_size.x = 380
	info.add_theme_constant_override("separation", 18)
	if title != "":
		info.add_child(_label(title, 30, Color("ff9ec0")))
	info.add_child(_label(Cast.NAMES[s], 44, Color("ffdf8f")))
	info.add_child(_label(Cast.OUTFITS[s][lv], 24))
	var says: String = Cast.LINES[Cast.IDS[s]].unlock[lv]
	if says == "":
		says = Cast.LINES[Cast.IDS[s]].start[0]
	var l := _label("「" + says + "」", 20, Color("f3dcea"))
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	info.add_child(l)
	info.add_child(_button("繼續" if title != "" else "返回", back))
	row.add_child(info)
	v.add_child(row)
	_play_voice(s, "unlock%d" % lv)


func _choice(title: String, opts: Array, selected: int, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := _label(title, 18)
	l.custom_minimum_size.x = 60
	h.add_child(l)
	var group := ButtonGroup.new()
	for i in opts.size():
		var b := _button(opts[i], cb.bind(i))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == selected
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 40
		h.add_child(b)
	return h


func start_game() -> void:
	if backdrop:
		backdrop.queue_free()
		backdrop = null
	_close_overlay()
	g.new_game(rounds)
	table.g = g
	table.show()
	top_bar.show()
	run_game()


# ------------------------------------------------------------ 牌局流程

func _wait(t: float) -> void:
	await get_tree().create_timer(t * SPEEDS[speed]).timeout


func run_game() -> void:
	while not g.game_over:
		table.refresh()
		_play(_chime)
		table.say(g.dealer, "起莊" if g.streak == 0 else "連莊")
		_speak(randi_range(1, 3), "start")
		await _wait(1.6)
		while g.phase != Game.END:
			match g.phase:
				Game.DRAW:
					await _wait(0.35)
					await _do_draw()
				Game.TURN:
					await _do_turn()
				Game.CLAIM:
					await _do_claims()
			table.refresh()
		if g.result.type == "win":
			_play(_chime)
			var cut := CutIn.new()
			cut.seat = g.result.winner
			cut.text = "自摸" if g.result.loser < 0 else "胡"
			if g.result.winner > 0:
				_play_voice(g.result.winner, "zimo" if g.result.loser < 0 else "hu")
			add_child(cut)
			await cut.tree_exited
			await _wait(0.2)
			if g.result.winner > 0:
				_speak(g.result.winner, "win")
			else:
				_speak(g.result.loser if g.result.loser > 0 else randi_range(1, 3), "lose")
			await _wait(1.6)
		else:
			await _wait(0.8)
		await _show_result()
		if g.result.type == "win" and g.result.winner == 0 and not assisted:
			for u: Array in Cast.player_won(g.result.loser):
				waiting = true
				_play(_chime)
				_show_outfit(u[0], u[1], _submit.bind({"a": "next"}), "解鎖新造型")
				await human_action
				_close_overlay()
		assisted = false
		g.next_hand()
	_show_final()


func _do_draw() -> void:
	var p := g.current
	var before: int = g.players[p].flowers.size()
	g.draw_tile()
	table.refresh()
	if g.players[p].flowers.size() > before:
		table.say(p, "補花", 0.7)
		await _wait(0.5)


func _do_turn() -> void:
	var p := g.current
	var act := {}
	if p == 0 and auto_btn.button_pressed:
		assisted = true
	if p == 0 and not auto_btn.button_pressed:
		act = await _human_turn()
	else:
		await _wait(0.6)
		act = ai.choose_turn(g, p)
	match act.a:
		"win":
			g.self_win()
		"kong":
			table.say(p, "暗槓" if act.opt.type == "akong" else "加槓")
			_speak(p, "kong")
			g.self_kong(act.opt)
		_:
			table.fly(p, act.kind)
			g.discard(act.kind)
			_play(_click)
	table.refresh()


func _human_turn() -> Dictionary:
	table.selected = -1
	table.interactive = true
	if g.can_self_win():
		_add_action("自摸", {"a": "win"}, true)
	for o: Dictionary in g.kong_options():
		_add_action("槓 " + Rules.tile_name(o.kind), {"a": "kong", "opt": o})
	var act := await _await_human()
	table.interactive = false
	table.selected = -1
	if DisplayServer.is_touchscreen_available():
		table.hover = -1
	table.suggested = -1
	if act.a == "auto":
		assisted = true
		return ai.choose_turn(g, 0)
	return act


func _do_claims() -> void:
	var choices := {}
	var human := g.claim_options(0)
	for p in range(1, 4):
		var o := g.claim_options(p)
		if not o.is_empty():
			choices[p] = ai.choose_claim(g, p, o)
	if not human.is_empty():
		if auto_btn.button_pressed:
			assisted = true
			choices[0] = ai.choose_claim(g, 0, human)
		else:
			choices[0] = await _human_claim(human)
	else:
		await _wait(0.3)
	var r := g.resolve_claims(choices)
	var words := {"pon": "碰", "chow": "吃", "kong": "槓"}
	if words.has(r.a):
		_play(_click)
		table.say(r.player, words[r.a])
		_speak(r.player, r.a)
		table.refresh()
		await _wait(0.8)


func _human_claim(o: Dictionary) -> Dictionary:
	if o.win:
		_add_action("搶槓胡" if g.rob else "胡", {"a": "win"}, true)
	if o.kong:
		_add_action("槓", {"a": "kong"})
	if o.pon:
		_add_action("碰", {"a": "pon"})
	for low: int in o.chow:
		var text := "吃"
		if o.chow.size() > 1:
			text = "吃 %s%s%s" % [Rules.NUM[low % 9], Rules.NUM[low % 9 + 1], Rules.NUM[low % 9 + 2]]
		_add_action(text, {"a": "chow", "low": low})
	_add_action("過", {"a": "pass"})
	pass_action = true
	var act := await _await_human()
	pass_action = false
	if act.a == "auto":
		assisted = true
		return ai.choose_claim(g, 0, o)
	return act


func _add_action(text: String, act: Dictionary, hot := false) -> void:
	var b := _button(text, _submit.bind(act))
	b.add_theme_font_size_override("font_size", 22)
	if hot:
		_make_hot(b)
	actions.add_child(b)


func _make_hot(b: Button) -> void:
	for e: Array in [["normal", Color("b8231f")], ["hover", Color("d8382c")]]:
		var s: StyleBoxFlat = theme.get_stylebox(e[0], "Button").duplicate()
		s.bg_color = e[1]
		s.border_color = Color("f0c060")
		b.add_theme_stylebox_override(e[0], s)


func _await_human() -> Dictionary:
	waiting = true
	var act: Dictionary = await human_action
	for c in actions.get_children():
		c.queue_free()
	return act


func _submit(act: Dictionary) -> void:
	if waiting:
		waiting = false
		human_action.emit(act)


# ------------------------------------------------------------ 結算

func _show_result() -> void:
	var r := g.result
	var v := _dialog()
	v.custom_minimum_size.x = 620
	if r.type == "draw":
		v.add_child(_label("流局", 40, Color("f1dca6")))
		v.add_child(_label("牌已摸完,莊家連莊", 18, Color("cdb6d8")))
	else:
		var how := "自摸" if r.loser < 0 else "胡 %s 打出的 %s" % [Table.NAMES[r.loser], Rules.tile_name(r.kind)]
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 20)
		head.add_child(Face.new(r.winner, 92))
		head.add_child(_label("%s %s" % [Table.NAMES[r.winner], how], 32, Color("f1dca6")))
		v.add_child(_centered(head))
		var p: Dictionary = g.players[r.winner]
		var strip := TileStrip.new()
		for m: Dictionary in p.melds:
			for i in (3 if m.type in ["chow", "pon"] else 4):
				strip.kinds.append(m.kind + (i if m.type == "chow" else 0))
			strip.kinds.append(-9)
		var h: Array = p.hand.duplicate()
		if h.has(r.kind):
			h.erase(r.kind)
			strip.kinds.append_array(h)
			strip.kinds.append_array([-9, r.kind])
		else:
			strip.kinds.append_array(h)
		strip.scale_ = 0.6
		v.add_child(_centered(strip))
		if not p.flowers.is_empty():
			var fs := TileStrip.new()
			fs.kinds = p.flowers.duplicate()
			fs.scale_ = 0.42
			v.add_child(_centered(fs))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 36)
		grid.add_theme_constant_override("v_separation", 4)
		for e: Array in r.tai:
			grid.add_child(_label("%s  %d 台" % e, 20))
		v.add_child(_centered(grid))
		v.add_child(_label("共 %d 台" % r.total + ("　" + r.note if r.note != "" else ""), 24, Color("ffc84a")))
	var scores := GridContainer.new()
	scores.columns = 4
	scores.add_theme_constant_override("h_separation", 40)
	for q in 4:
		var d: int = r.delta[q]
		var box := VBoxContainer.new()
		box.add_child(_centered(Face.new(q, 56)))
		box.add_child(_label(Table.NAMES[q], 18, Color("f1dca6")))
		box.add_child(_label("%+d" % d if d != 0 else "—", 22, Color("ff8a7a") if d < 0 else Color("8ff0a8")))
		box.add_child(_label(str(g.players[q].score), 18))
		scores.add_child(box)
	v.add_child(_centered(scores))
	var b := _button("繼續", _submit.bind({"a": "next"}))
	v.add_child(b)
	waiting = true
	if auto_btn.button_pressed:
		# tween 綁在按鈕上,對話框關閉時自動取消
		var tw := b.create_tween()
		tw.tween_interval(2.5)
		tw.tween_callback(func() -> void:
			if auto_btn.button_pressed:
				_submit({"a": "next"}))
	await human_action
	_close_overlay()


func _centered(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.add_child(c)
	return cc


func _show_final() -> void:
	var v := _dialog()
	v.custom_minimum_size.x = 420
	v.add_child(_label("終局", 42, Color("f1dca6")))
	var order := [0, 1, 2, 3]
	order.sort_custom(func(a: int, b: int) -> bool: return g.players[a].score > g.players[b].score)
	for i in 4:
		var q: int = order[i]
		var s: int = g.players[q].score
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		row.add_child(Face.new(q, 64))
		v.add_child(_centered(row))
		row.add_child(_label("第 %d 名　%s　%d(%+d)" % [i + 1, Table.NAMES[q], s, s - Game.START_SCORE], 24, Color("ffc84a") if q == 0 else Color.WHITE))
	if order[0] == 0:
		var best := 1
		for s in range(2, 4):
			if Cast.affection[Cast.IDS[s]] > Cast.affection[Cast.IDS[best]]:
				best = s
		v.add_child(_label("%s:%s" % [Cast.NAMES[best], Cast.LINES[Cast.IDS[best]].ending], 18, Color("ff9ec0")))
	v.add_child(_button("回主選單", func() -> void: get_tree().reload_current_scene()))


class Face extends Control:
	var seat := 0

	func _init(s: int, px: float) -> void:
		seat = s
		custom_minimum_size = Vector2(px, px)

	func _draw() -> void:
		Art.portrait(self, seat, Rect2(Vector2.ZERO, custom_minimum_size))
		draw_rect(Rect2(Vector2.ZERO, custom_minimum_size), Color("d9ae58"), false, 2.5)


## 一列牌;-9 代表間隔。
class TileStrip extends Control:
	var kinds := []
	var scale_ := 0.6

	func _get_minimum_size() -> Vector2:
		var w := 0.0
		for k: int in kinds:
			w += 10.0 if k == -9 else 61.0 * scale_
		return Vector2(w, 88 * scale_)

	func _draw() -> void:
		var x := 0.0
		for k: int in kinds:
			if k == -9:
				x += 10
				continue
			Art.draw(self, Transform2D(0, Vector2(scale_, scale_), 0, Vector2(x, 0)), k)
			x += 61.0 * scale_
