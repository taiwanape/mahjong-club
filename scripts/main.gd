extends Control
## 選單、牌局流程與對話框。

const Game := preload("res://scripts/game.gd")
const AI := preload("res://scripts/ai.gd")
const Table := preload("res://scripts/table.gd")
const Art := preload("res://scripts/tile_art.gd")
const Rules := preload("res://scripts/rules.gd")
const CutIn := preload("res://scripts/cutin.gd")
const Cover := preload("res://scripts/cover.gd")
const ActionButton := preload("res://scripts/action_button.gd")
const Cast := preload("res://scripts/cast.gd")
const Stage := preload("res://scripts/stage.gd")
static var age_ok := true  # 動畫版角色皆為成年人、內容全年齡,不擋年齡(要恢復改回 false)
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
var _music: AudioStreamPlayer
var _sting: AudioStreamPlayer
var _music_name := ""


func _ready() -> void:
	Cast.load_save()
	theme = _make_theme()
	_click = _make_sound(0.07, 900.0, 60.0, 0.75)
	_voice = AudioStreamPlayer.new()
	add_child(_voice)
	_chime = _make_sound(0.5, 660.0, 7.0, 0.05)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -9.0
	add_child(_music)
	_sting = AudioStreamPlayer.new()
	_sting.volume_db = -4.0
	add_child(_sting)
	_music_play("title")
	table = Table.new()
	table.size = Vector2(1280, 720)
	add_child(table)
	table.two_tap = DisplayServer.is_touchscreen_available()
	table.tile_clicked.connect(func(k: int) -> void: _submit({"a": "discard", "kind": k}))

	actions = HBoxContainer.new()
	actions.add_theme_constant_override("separation", 2)
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.position = Vector2(440, 536)
	actions.size = Vector2(800, 48)
	add_child(actions)

	top_bar = HBoxContainer.new()
	top_bar.position = Vector2(1018, 14)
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
		b.custom_minimum_size = Vector2(66, 30)
		b.add_theme_font_size_override("font_size", 14)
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
	v.add_child(_label("成年人限定", 40, Art.UI_GOLD))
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
	if key in ["pon", "chow", "kong", "win", "lose"]:
		table.perform(seat, key)
	var l := Cast.line(seat, key)
	table.speak(seat, l[0], {"lose": 2, "hit": 1}.get(key, 0))
	_play_voice(seat, key, l[1])


func _play_voice(seat: int, key: String, i := 0) -> void:
	var s := Cast.voice(seat, key, i)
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
		var s: StyleBoxFlat = Art.card(c, b, 8).duplicate()
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 4
		s.content_margin_bottom = 4
		return s
	t.set_stylebox("normal", "Button", mk.call(Color("1b3a2b"), Color("c79a55")))
	t.set_stylebox("hover", "Button", mk.call(Color("275040"), Color("e2b660")))
	t.set_stylebox("pressed", "Button", mk.call(Art.UI_GOLD, Color("fbe4b8")))
	t.set_stylebox("hover_pressed", "Button", mk.call(Color("efc88e"), Color("fbe4b8")))
	t.set_color("font_pressed_color", "Button", Color("1d1a12"))
	t.set_color("font_hover_pressed_color", "Button", Color("1d1a12"))
	t.set_color("font_color", "Button", Art.UI_PAPER)
	t.set_color("font_hover_color", "Button", Color.WHITE)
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
	overlay.color = Color(0.0, 0.03, 0.04, dim)
	overlay.size = Vector2(1280, 720)
	add_child(overlay)
	var center := CenterContainer.new()
	center.size = Vector2(1280, 720)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	var sb: StyleBoxFlat = Art.card(Color("142a1ff2"), Color("8e7853"), 14).duplicate()
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 24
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
	_close_overlay()
	overlay = Control.new()
	overlay.size = Vector2(1280, 720)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	var v := VBoxContainer.new()
	v.position = Vector2(824, 330)
	v.custom_minimum_size = Vector2(336, 0)
	v.add_theme_constant_override("separation", 14)
	overlay.add_child(v)
	var start := _button("開始對局", _show_pick)
	_make_hot(start)
	start.custom_minimum_size.y = 66
	start.add_theme_font_override("font", Art.tile_font())
	start.add_theme_font_size_override("font_size", 30)
	v.add_child(start)
	for e: Array in [["圖鑑與好感度", _show_gallery], ["對局設定", _show_settings]]:
		var b := _button(e[0], e[1])
		b.custom_minimum_size.y = 52
		b.add_theme_font_size_override("font_size", 19)
		v.add_child(b)
	v.add_child(_label("十六張 · 底 %d / 台 %d · 手機請橫放" % [Game.BASE, Game.PER_TAI], 14, Color("8a5a3a")))


func _show_settings() -> void:
	var v := _dialog(0.6)
	v.custom_minimum_size.x = 480
	v.add_child(_label("對局設定", 30, Color("f6d694")))
	v.add_child(_choice("長度", ["一圈", "一將(四圈)"], 0 if rounds == 1 else 1, func(i: int) -> void: rounds = 1 if i == 0 else 4))
	v.add_child(_choice("電腦", ["輕鬆", "標準"], ai.level, func(i: int) -> void: ai.level = i))
	v.add_child(_choice("速度", ["慢", "普通", "快"], speed, func(i: int) -> void: speed = i))
	v.add_child(_choice("出牌", ["點一下", "點兩下"], 1 if table.two_tap else 0, func(i: int) -> void: table.two_tap = i == 1))
	v.add_child(_choice("音效", ["關", "開"], 1 if sound else 0, func(i: int) -> void: sound = i == 1))
	v.add_child(_button("完成", show_menu))


func _make_backdrop() -> void:
	backdrop = Cover.new()
	add_child(backdrop)


func _show_gallery() -> void:
	var v := _dialog(0.6)
	v.add_child(_label("角色圖鑑", 30, Art.UI_GOLD))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	for id: String in Cast.ROSTER:
		var st := Stage.new(id, Vector2(196, 400))
		st.caption = "%s · 好感 %d" % [Cast.INFO[id].title, Cast.affection[id]]
		st.mouse_filter = Control.MOUSE_FILTER_STOP
		st.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		st.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed:
				_show_outfit(id, _show_gallery))
		row.add_child(st)
	v.add_child(row)
	v.add_child(_button("返回", show_menu))


func _show_outfit(id: String, back: Callable, title := "") -> void:
	var v := _dialog(0.75)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	row.add_child(Stage.new(id, Vector2(400, 600)))
	var info := VBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.custom_minimum_size.x = 380
	info.add_theme_constant_override("separation", 18)
	if title != "":
		info.add_child(_label(title, 30, Color("ff9ec0")))
	info.add_child(_label(Cast.INFO[id].name, 44, Art.UI_GOLD))
	info.add_child(_label(Cast.INFO[id].title, 22, Art.UI_DIM))
	info.add_child(_label(Cast.INFO[id].outfit, 20))
	var l := _label("「" + Cast.LINES[id].start[0] + "」", 20, Color("f3dcea"))
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	info.add_child(l)
	info.add_child(_button("繼續" if title != "" else "返回", back))
	row.add_child(info)
	v.add_child(row)


## 選角:點三位上桌,依點選順序坐左家、對家、右家。
func _show_pick() -> void:
	var v := _dialog(0.7)
	v.add_child(_label("選三位牌友上桌", 30, Art.UI_GOLD))
	var hint := _label("依點選順序坐:左家 → 對家 → 右家", 16, Art.UI_DIM)
	v.add_child(hint)
	# picks 存的是 [右, 對, 左];畫面上用點選順序 [左, 對, 右]
	var order: Array = [Cast.picks[2], Cast.picks[1], Cast.picks[0]]
	var seats := ["左家", "對家", "右家"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var cards := {}
	var go := _button("開打!", func() -> void: pass)
	var refresh := func() -> void:
		for id: String in cards:
			var st: Stage = cards[id]
			var i := order.find(id)
			st.picked = i >= 0
			st.dim = i < 0
			st.badge = seats[i] if i >= 0 else ""
			st.queue_redraw()
		go.disabled = order.size() < 3
	for id: String in Cast.ROSTER:
		var st := Stage.new(id, Vector2(196, 420))
		st.caption = Cast.INFO[id].title
		st.mouse_filter = Control.MOUSE_FILTER_STOP
		st.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		st.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				if order.has(id):
					order.erase(id)
				elif order.size() < 3:
					order.append(id)
				refresh.call())
		cards[id] = st
		row.add_child(st)
	v.add_child(row)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 16)
	bar.add_child(_button("返回", show_menu))
	go.pressed.connect(func() -> void:
		Cast.choose([order[2], order[1], order[0]])
		Cast.save()
		start_game())
	_make_hot(go)
	go.custom_minimum_size.x = 180
	bar.add_child(go)
	v.add_child(bar)
	refresh.call()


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
	_music_play(["table_loop_a", "table_loop_b"].pick_random())
	table.show()
	top_bar.show()
	run_game()


# ------------------------------------------------------------ 牌局流程

func _wait(t: float) -> void:
	await get_tree().create_timer(t * SPEEDS[speed]).timeout


func run_game() -> void:
	while not g.game_over:
		table.reset()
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
			_music_sting("win" if g.result.winner == 0 else "lose")
			var cut := CutIn.new()
			cut.seat = g.result.winner
			cut.text = "自摸" if g.result.loser < 0 else "胡"
			table.perform(g.result.winner, "zimo" if g.result.loser < 0 else "win")
			if g.result.loser > 0:
				table.perform(g.result.loser, "lose")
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
				_show_outfit(Cast.IDS[u[0]], _submit.bind({"a": "next"}), "解鎖新造型")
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
		await _wait(0.25)
		act = ai.choose_turn(g, p)
	match act.a:
		"win":
			g.self_win()
		"kong":
			table.say(p, "暗槓" if act.opt.type == "akong" else "加槓")
			_speak(p, "kong")
			g.self_kong(act.opt)
		_:
			var hold := table.fly(p, act.kind)
			if hold > 0:
				await _wait(hold)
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
	var from: int = g.claim_from
	var r := g.resolve_claims(choices)
	var words := {"pon": "碰", "chow": "吃", "kong": "槓"}
	if words.has(r.a):
		_play(_click)
		table.say(r.player, words[r.a])
		if r.player == 0 and r.a != "chow" and from > 0:
			_speak(from, "hit")
		else:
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


func _add_action(text: String, act: Dictionary, _hot := false) -> void:
	var tone: Color = {"吃": Color("3fcf8e"), "碰": Color("4aa3ff"), "槓": Color("b878ff"), "過": Color("9a94aa")}.get(text[0], Color("ff5a4a"))
	var b := ActionButton.new(text, tone)
	b.pressed.connect(_submit.bind(act))
	actions.add_child(b)


func _make_hot(b: Button) -> void:
	for e: Array in [["normal", Art.UI_GOLD], ["hover", Color("efc88e")], ["pressed", Color("d8a860")]]:
		var s: StyleBoxFlat = theme.get_stylebox("normal", "Button").duplicate()
		s.bg_color = e[1]
		s.border_color = Color("fbe4b8")
		b.add_theme_stylebox_override(e[0], s)
	for n in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(n, Color("1d1a12"))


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
		v.add_child(_label("流局", 40, Art.UI_PAPER))
		v.add_child(_label("牌已摸完,莊家連莊", 18, Art.UI_DIM))
	else:
		var how := "自摸" if r.loser < 0 else "胡 %s 打出的 %s" % [Cast.NAMES[r.loser], Rules.tile_name(r.kind)]
		if r.winner > 0:
			var fig := Figure.new()
			fig.seat = r.winner
			overlay.add_child(fig)
			overlay.move_child(fig, 0)
			overlay.get_child(1).position.x = 150
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 20)
		if r.winner == 0:
			head.add_child(Face.new(0, 72))
		head.add_child(_label("%s %s" % [Cast.NAMES[r.winner], how], 32, Art.UI_PAPER))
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
		v.add_child(_label("共 %d 台" % r.total + ("　" + r.note if r.note != "" else ""), 24, Art.UI_GOLD))
	var scores := GridContainer.new()
	scores.columns = 4
	scores.add_theme_constant_override("h_separation", 40)
	for q in 4:
		var d: int = r.delta[q]
		var box := VBoxContainer.new()
		box.add_child(_centered(Face.new(q, 56)))
		box.add_child(_label(Cast.NAMES[q], 18, Art.UI_PAPER))
		box.add_child(_label("%+d" % d if d != 0 else "—", 22, Color("ff8a7a") if d < 0 else Color("8ff0a8")))
		box.add_child(_label(str(g.players[q].score), 18))
		scores.add_child(box)
	v.add_child(_centered(scores))
	var b := _button("繼續", _submit.bind({"a": "next"}))
	_make_hot(b)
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
	v.add_child(_label("終局", 42, Art.UI_PAPER))
	var order := [0, 1, 2, 3]
	order.sort_custom(func(a: int, b: int) -> bool: return g.players[a].score > g.players[b].score)
	for i in 4:
		var q: int = order[i]
		var s: int = g.players[q].score
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		row.add_child(Face.new(q, 64))
		v.add_child(_centered(row))
		row.add_child(_label("第 %d 名　%s　%d(%+d)" % [i + 1, Cast.NAMES[q], s, s - Game.START_SCORE], 24, Art.UI_GOLD if q == 0 else Color.WHITE))
	if order[0] == 0:
		var best := 1
		for s in range(2, 4):
			if Cast.affection[Cast.IDS[s]] > Cast.affection[Cast.IDS[best]]:
				best = s
		v.add_child(_label("%s:%s" % [Cast.NAMES[best], Cast.LINES[Cast.IDS[best]].ending], 18, Color("ff9ec0")))
	v.add_child(_button("回主選單", func() -> void: get_tree().reload_current_scene()))


class Figure extends Control:
	var seat := 1

	func _draw() -> void:
		Cast.draw_cutout(self, seat, 0, Rect2(-90, 220, 560, 0))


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


# ------------------------------------------------------------ 配樂(Suno)

static func _track(name: String) -> AudioStream:
	var p := "res://music/%s.mp3" % name
	return load(p) if ResourceLoader.exists(p) else null


## 換背景音樂(循環播);同一首正在播就不重來。
func _music_play(name: String, force := false) -> void:
	if name == _music_name and _music.playing and not force:
		return
	_music_name = name
	var s := _track(name)
	if s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	_music.stream = s
	if s and sound:
		_music.play()
	else:
		_music.stop()


## 胡牌/輸牌的短音樂,播放時背景音樂先壓低。
func _music_sting(name: String) -> void:
	var s := _track(name)
	if s == null or not sound:
		return
	_sting.stream = s
	_sting.play()
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", -24.0, 0.3)
	tw.tween_interval(maxf(s.get_length() - 0.6, 0.5))
	tw.tween_property(_music, "volume_db", -9.0, 0.8)
