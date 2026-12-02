extends Control
## 牌桌繪製與手牌點擊。四家共用「自己面前」的區域座標(原點為桌心,+y 朝向該家),再旋轉。

signal tile_clicked(kind: int)

const Art := preload("res://scripts/tile_art.gd")
const Rules := preload("res://scripts/rules.gd")
const AI := preload("res://scripts/ai.gd")
const Game := preload("res://scripts/game.gd")
const FELT := preload("res://art/table.webp")
const CENTER := Vector2(640, 360)
const HAND_X := 172.0
const HAND_Y := 618.0
const HAND_W := 52.0
const NAMES := ["你", "曼麗", "若蘭", "薇安"]
const WINDS := "東南西北"
const PANELS := [Rect2(26, 616, 138, 74), Rect2(1090, 60, 166, 60), Rect2(230, 24, 168, 60), Rect2(26, 60, 166, 60)]
const BUBBLES := [Vector2(640, 520), Vector2(1030, 360), Vector2(640, 150), Vector2(250, 360)]

var g: Game
var interactive := false
var suggested := -1
var hover := -1
var two_tap := false
var selected := -1   # 點兩下模式中已選的手牌位置
var bubbles := {}   # seat -> [text, 剩餘秒數]
var lines := {}     # seat -> [台詞, 剩餘秒數]
var _tenpai := []   # 目前手牌(未摸牌時)的聽牌
var _pulse := 0.0
var _fly := {}      # 出牌飛行動畫 {seat, kind, from, t}



func _ready() -> void:
	mouse_exited.connect(func() -> void:
		hover = -1
		queue_redraw())


func _process(delta: float) -> void:
	if not _fly.is_empty():
		_fly.t += delta / 0.2
		if _fly.t >= 1.0:
			_fly = {}
		queue_redraw()
	for s: int in bubbles.keys():
		bubbles[s][1] -= delta
		if bubbles[s][1] <= 0:
			bubbles.erase(s)
		queue_redraw()
	for s: int in lines.keys():
		lines[s][1] -= delta
		if lines[s][1] <= 0:
			lines.erase(s)
		queue_redraw()
	if interactive:
		_pulse += delta
		queue_redraw()


func refresh() -> void:
	_tenpai = []
	if g and g.players[0].hand.size() % 3 == 1:
		_tenpai = Rules.waits(Rules.to_counts(g.players[0].hand), g.need(0))
	queue_redraw()


func say(seat: int, text: String, time := 1.1) -> void:
	bubbles[seat] = [text, time]
	queue_redraw()


func speak(seat: int, text: String) -> void:
	if text != "":
		lines[seat] = [text, 2.6]
		queue_redraw()


## 出牌前呼叫,記錄起點;牌會飛到牌河。
func fly(seat: int, kind: int) -> void:
	var from := _xf(seat, Vector2(0, 300.0 if seat == 2 else 560.0), 0.5)
	if seat == 0:
		var h := display_hand()
		from = Transform2D(0, Vector2(0.85, 0.85), 0, Vector2(_tile_x(h.rfind(kind), h), HAND_Y - 12))
	_fly = {"seat": seat, "kind": kind, "from": from, "t": 0.0}


# ------------------------------------------------------------ 輸入

func display_hand() -> Array:
	var h: Array = g.players[0].hand.duplicate()
	if g.phase == Game.TURN and g.current == 0 and g.drawn >= 0:
		h.erase(g.drawn)
		h.append(g.drawn)
	return h


func _tile_x(i: int, h: Array) -> float:
	var gap := 14.0 if i == h.size() - 1 and h.size() % 3 == 2 else 0.0
	return HAND_X + i * HAND_W + gap


func _hit(pos: Vector2) -> int:
	if g == null or g.phase == Game.END or pos.y < HAND_Y - 14 or pos.y > HAND_Y + 76:
		return -1
	var h := display_hand()
	for i in h.size():
		var x := _tile_x(i, h)
		if pos.x >= x and pos.x < x + HAND_W:
			return i
	return -1


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var n := _hit(e.position)
		if n != hover:
			hover = n
			queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		hover = _hit(e.position)
		if interactive and hover >= 0:
			var k: int = display_hand()[hover]
			if two_tap and selected != hover:
				selected = hover
				queue_redraw()
			elif g.can_discard(k):
				selected = -1
				tile_clicked.emit(k)


# ------------------------------------------------------------ 繪製

func _draw() -> void:
	draw_texture_rect(FELT, Rect2(0, 0, 1280, 720), false, Color(1.25, 1.25, 1.25))
	if g == null:
		return
	_draw_center()
	for s in [2, 1, 3, 0]:
		_draw_seat(s)
	for s in 4:
		_draw_panel(s)
	if g.phase != Game.END:
		_draw_hints()
	for s: int in lines:
		var t: String = lines[s][0]
		var a := minf(1.0, lines[s][1] * 3)
		var w := 28.0 + t.length() * 17
		var at: Vector2 = BUBBLES[s] + Vector2(0, 58)
		draw_style_box(Art.box(Color(0.08, 0.03, 0.1, 0.9 * a), 14, Color(0.85, 0.68, 0.35, a), 1), Rect2(at - Vector2(w / 2, 18), Vector2(w, 36)))
		draw_string(Art.ui_font(), at + Vector2(-w / 2, 6), t, HORIZONTAL_ALIGNMENT_CENTER, w, 16, Color(1, 0.94, 0.85, a))
	for s: int in bubbles:
		_draw_bubble(BUBBLES[s], bubbles[s][0], minf(1.0, bubbles[s][1] * 4))


func _xf(seat: int, pos: Vector2, scale_: float) -> Transform2D:
	var a := -seat * PI / 2
	return Transform2D(a, Vector2(scale_, scale_), 0, CENTER + pos.rotated(a))


func _center_text(s: String, pos: Vector2, size_: int, c: Color) -> void:
	draw_string(Art.ui_font(), pos - Vector2(200, 0), s, HORIZONTAL_ALIGNMENT_CENTER, 400, size_, c)


func _draw_center() -> void:
	var r := Rect2(CENTER - Vector2(108, 70), Vector2(216, 140))
	draw_style_box(Art.box(Color(0, 0, 0, 0.35), 18), r.grow(5))
	draw_style_box(Art.box(Color("4a1a12"), 16, Color("d9ae58"), 3), r)
	draw_style_box(Art.box(Color("0a2e22"), 10, Color("8a6a30"), 1), r.grow(-10))
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var o := CENTER + Vector2(sx * 92, sy * 54)
			draw_polyline(PackedVector2Array([o, o - Vector2(sx * 22, 0), o - Vector2(sx * 22, sy * 8), o - Vector2(sx * 8, sy * 8), o - Vector2(sx * 8, sy * 22), o - Vector2(0, sy * 22), o]), Color("b98f45"), 1.5, true)
	var title := "%s風圈 %s風局" % [WINDS[g.round_wind % 4], WINDS[(g.dealer - g.first_dealer + 4) % 4]]
	_center_text(title, CENTER + Vector2(0, -22), 22, Color("f1dca6"))
	_center_text("剩餘 %d 張" % g.tiles_left(), CENTER + Vector2(0, 10), 18, Color.WHITE)
	if g.streak > 0:
		_center_text("連莊 %d" % g.streak, CENTER + Vector2(0, 36), 16, Color("ff9d6b"))
	if g.phase != Game.END:
		var dir := Vector2(0, 1).rotated(-g.current * PI / 2)
		var tip := CENTER + dir * (62 if g.current % 2 == 0 else 100)
		var n := dir.orthogonal() * 9
		draw_colored_polygon(PackedVector2Array([tip, tip - dir * 11 + n, tip - dir * 11 - n]), Color("ffc84a"))


func _draw_seat(s: int) -> void:
	var p: Dictionary = g.players[s]
	# 牌河:每排 8 張
	var river_y := 84.0 if s % 2 == 0 else 134.0
	for i in p.river.size():
		var row := mini(i / 8, 2)
		var col: int = i - row * 8
		if _fly.get("seat", -1) == s and i == p.river.size() - 1:
			var to := _xf(s, Vector2(-124 + (i - mini(i / 8, 2) * 8) * 31, river_y + mini(i / 8, 2) * 41), 0.5)
			Art.draw(self, _fly.from.interpolate_with(to, 1.0 - pow(1.0 - _fly.t, 3)), _fly.kind)
			continue
		var is_last: bool = g.phase == Game.CLAIM and not g.rob and g.claim_from == s and i == p.river.size() - 1
		Art.draw(self, _xf(s, Vector2(-124 + col * 31, river_y + row * 41), 0.5), p.river[i], 1 if is_last else 0)
	if s == 0:
		_draw_human(p)
		return
	var edge := 340.0 if s == 2 else 618.0
	var sc := 0.44
	var w := 26.0 if s == 2 else 24.0
	var x := -236.0
	var reveal := g.phase == Game.END
	var hand: Array = p.hand
	for i in hand.size():
		if not reveal and i == hand.size() - 1 and hand.size() % 3 == 2:
			x += 7
		Art.draw(self, _xf(s, Vector2(x, edge - 37), 0.4 if s != 2 else sc), hand[i] if reveal else -1)
		x += w
	x += 8
	for m: Dictionary in p.melds:
		x = _draw_meld(s, m, Vector2(x, edge - 37), 0.4 if s != 2 else sc, w, reveal) + 6
	for i in p.flowers.size():
		Art.draw(self, _xf(s, Vector2(-236 + i * 25, edge - 78), 0.38), p.flowers[i])


func _draw_human(p: Dictionary) -> void:
	var h := display_hand()
	for i in h.size():
		var y := HAND_Y
		var mark := 0
		if interactive and not g.can_discard(h[i]):
			mark = 2
		if (i == hover or i == selected) and g.phase != Game.END:
			y -= 12
		if interactive and h[i] == suggested:
			mark = 1
		Art.draw(self, Transform2D(0, Vector2(0.85, 0.85), 0, Vector2(_tile_x(i, h), y)), h[i], mark)
	var x := _tile_x(h.size() - 1, h) + HAND_W + 14
	for m: Dictionary in p.melds:
		x = _draw_meld(0, m, Vector2(x, HAND_Y + 20) - CENTER, 0.62, 37.5, true) + CENTER.x + 8
	for i in p.flowers.size():
		Art.draw(self, Transform2D(0, Vector2(0.42, 0.42), 0, Vector2(28 + i * 27, 576)), p.flowers[i])


## 回傳畫完後的 x(區域座標)。
func _draw_meld(s: int, m: Dictionary, pos: Vector2, sc: float, w: float, reveal: bool) -> float:
	var kinds := []
	if m.type == "chow":
		for d in 3:
			kinds.append(m.kind + d)
	else:
		for i in 3:
			kinds.append(m.kind)
	for i in 3:
		var k: int = kinds[i]
		if m.type == "akong" and (i != 1 or not reveal):
			k = -1
		Art.draw(self, _xf(s, pos + Vector2(i * w, 0), sc), k)
	if m.type in ["kong", "addkong", "akong"]:
		Art.draw(self, _xf(s, pos + Vector2(w, -12 * sc), sc), m.kind if m.type != "akong" or reveal else -1)
	return pos.x + 3 * w


func _draw_panel(s: int) -> void:
	var r: Rect2 = PANELS[s]
	var active: bool = g.phase != Game.END and g.current == s and g.phase != Game.CLAIM
	if active:
		draw_style_box(Art.box(Color(1, 0.75, 0.25, 0.28), 16), r.grow(5))
	draw_style_box(Art.box(Color(0, 0, 0, 0.4), 12), Rect2(r.position + Vector2(2, 4), r.size))
	draw_style_box(Art.box(Color("2a1410"), 12, Color("ffcf63") if active else Color("9c7536"), 2), r)
	var f := Art.ui_font()
	var ps := r.size.y - 8
	var pr := Rect2(r.position + Vector2(4, 4), Vector2(ps, ps))
	Art.portrait(self, s, pr)
	draw_rect(pr, Color("d9ae58"), false, 2)
	var badge := pr.end - Vector2(6, 8)
	draw_circle(badge, 14, Color("d9ae58"), true, -1, true)
	draw_circle(badge, 12, Color("b8231f") if s == g.dealer else Color("1d4536"), true, -1, true)
	draw_string(f, badge + Vector2(-16, 6), WINDS[g.seat_of(s)], HORIZONTAL_ALIGNMENT_CENTER, 32, 16, Color.WHITE)
	var mid := r.position.y + r.size.y / 2
	var tx := pr.end.x + 12
	draw_string(f, Vector2(tx, mid - 5), NAMES[s] + (" 莊" if s == g.dealer else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("f1dca6"))
	draw_string(f, Vector2(tx, mid + 19), "%d" % g.players[s].score, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)


func _draw_hints() -> void:
	var waits := _tenpai
	if interactive and hover >= 0 and hover < display_hand().size():
		var c := Rules.to_counts(g.players[0].hand)
		c[display_hand()[hover]] -= 1
		waits = Rules.waits(c, g.need(0))
	if waits.is_empty():
		return
	var shown := mini(waits.size(), 9)
	var r := Rect2(26, 506, 52 + shown * 46, 62)
	draw_style_box(Art.box(Color(0.02, 0.08, 0.06, 0.9), 10, Color("caa45a"), 1), r)
	draw_string(Art.ui_font(), r.position + Vector2(12, 39), "聽", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("ffc84a"))
	var left := AI.unseen(g, 0)
	for i in shown:
		var x := r.position.x + 46 + i * 46
		Art.draw(self, Transform2D(0, Vector2(0.46, 0.46), 0, Vector2(x, r.position.y + 5)), waits[i])
		draw_string(Art.ui_font(), Vector2(x - 4, r.position.y + 58), "%d張" % left[waits[i]], HORIZONTAL_ALIGNMENT_CENTER, 36, 12, Color.WHITE)


func _draw_bubble(pos: Vector2, text: String, alpha: float) -> void:
	var w := 60.0 + text.length() * 42
	var r := Rect2(pos - Vector2(w / 2, 34), Vector2(w, 68))
	draw_style_box(_bubble_box(alpha), r)
	var f := Art.tile_font()
	draw_string_outline(f, pos + Vector2(-w / 2, 16), text, HORIZONTAL_ALIGNMENT_CENTER, w, 44, 10, Color(0.3, 0.02, 0.02, alpha))
	draw_string(f, pos + Vector2(-w / 2, 16), text, HORIZONTAL_ALIGNMENT_CENTER, w, 44, Color(1, 0.92, 0.7, alpha))


func _bubble_box(alpha: float) -> StyleBoxFlat:
	var b: StyleBoxFlat = Art.box(Color("a81d18"), 30, Color("f0c060"), 3).duplicate()
	b.bg_color.a = alpha
	b.border_color.a = alpha
	b.shadow_color = Color(0, 0, 0, 0.5 * alpha)
	b.shadow_size = 10
	return b
