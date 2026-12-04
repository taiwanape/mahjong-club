extends Control
## 3D 牌桌與對局 HUD。所有牌以 key 追蹤,位置改變時自動滑動。

signal tile_clicked(kind: int)

const Art := preload("res://scripts/tile_art.gd")
const Tile := preload("res://scripts/tile3d.gd")
const Cast := preload("res://scripts/cast.gd")
const Rules := preload("res://scripts/rules.gd")
const AI := preload("res://scripts/ai.gd")
const Game := preload("res://scripts/game.gd")
const NAMES := ["你", "曼麗", "若蘭", "薇安"]
const WINDS := "東南西北"
const PLATES := [Rect2(24, 556, 188, 54), Rect2(1080, 300, 188, 54), Rect2(752, 30, 188, 54), Rect2(12, 300, 188, 54)]
const BUBBLES := [Vector2(640, 520), Vector2(1010, 250), Vector2(640, 190), Vector2(270, 250)]
const LINES_AT := [Vector2(640, 570), Vector2(890, 215), Vector2(460, 100), Vector2(380, 215)]
const TexBox := preload("res://scripts/tex_box.gd")
const PLATE := preload("res://art/plate.webp")
const FOV := 38.0
const GOLD := Color("e8c078")

var g: Game
var interactive := false
var suggested := -1
var hover := -1
var two_tap := false
var selected := -1
var bubbles := {}
var lines := {}

var world: Node3D
var cam: Camera3D
var _console: Control
var _console_vp: SubViewport
var _marker: MeshInstance3D
var _tiles := {}      # key -> {node, target, kind}
var _pool := []
var _people := []
var _fly := {}
var _tenpai := []
var _time := 0.0
var _state := []         # 上次擺放時的狀態;沒變就不重算
var _moving := {}
var _hint_key := []
var _hint_waits := []
var _hint_left := []


var _plate_on := TexBox.make(PLATE, Vector2(96, 0), 0, 0, Color(1.5, 1.4, 1.3))
var _plate_off := TexBox.make(PLATE, Vector2(96, 0))


func _ready() -> void:
	_build_world()
	visibility_changed.connect(func() -> void: world.visible = visible)
	mouse_exited.connect(func() -> void: hover = -1)
	Tile.build_atlas(self)


# ------------------------------------------------------------ 場景

func _std(c: Color, rough := 0.5, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _box(size_: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size_
	var n := MeshInstance3D.new()
	n.mesh = b
	n.material_override = mat
	n.position = pos
	world.add_child(n)
	return n


func _build_world() -> void:
	world = Node3D.new()
	add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("08060c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b9b4d6")
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_white = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

	cam = Camera3D.new()
	cam.fov = FOV
	cam.far = 200
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0, 17.8, 28), Vector3(0, 0, -0.75))
	cam.make_current()

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-62, -28, 0)
	sun.light_color = Color("fff0d8")
	sun.light_energy = 0.62
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_blur = 1.6
	sun.shadow_opacity = 0.75
	world.add_child(sun)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 9, -3)
	lamp.omni_range = 24
	lamp.light_color = Color("ffc98a")
	lamp.light_energy = 0.7
	world.add_child(lamp)

	# 桌面
	var plane := PlaneMesh.new()
	plane.size = Vector2(28, 28)
	var felt := MeshInstance3D.new()
	felt.mesh = plane
	var fm := _std(Color(1.15, 1.15, 1.15), 0.85)
	fm.albedo_texture = load("res://art/felt.webp")
	fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	felt.material_override = fm
	world.add_child(felt)
	var lacquer := _std(Color("1c0d12"), 0.18, 0.1)
	var inlay := _std(Color(1.1, 1.1, 1.1), 0.22)
	inlay.albedo_texture = load("res://art/wood.webp")
	inlay.uv1_scale = Vector3(7, 1, 1)
	inlay.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var gold := _std(Color("d8a850"), 0.28, 0.75)
	gold.emission_enabled = true
	gold.emission = Color("5a3a10")
	for s in 4:
		var b := Basis(Vector3.UP, s * PI / 2)
		for e: Array in [[Vector3(30.4, 1.5, 1.2), Vector3(0, -0.25, 14.6), lacquer], [Vector3(28.2, 0.12, 0.14), Vector3(0, 0.5, 14.02), gold], [Vector3(30.5, 0.12, 0.14), Vector3(0, -0.6, 15.2), gold]]:
			_box(e[0], b * e[1], e[2]).basis = b
	for s in 4:
		var strip := PlaneMesh.new()
		strip.size = Vector2(30.4, 1.1)
		var n := MeshInstance3D.new()
		n.mesh = strip
		n.material_override = inlay
		n.basis = Basis(Vector3.UP, s * PI / 2)
		n.position = n.basis * Vector3(0, 0.51, 14.65)
		world.add_child(n)
	# 中央計分儀
	_box(Vector3(6.3, 0.3, 6.3), Vector3(0, 0.1, 0), gold)
	_box(Vector3(6.1, 0.36, 6.1), Vector3(0, 0.11, 0), lacquer)
	_console_vp = SubViewport.new()
	_console_vp.size = Vector2i(400, 400)
	_console_vp.size_2d_override = Vector2i(768, 768)
	_console_vp.size_2d_override_stretch = true
	_console_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_console = Control.new()
	_console.size = Vector2(768, 768)
	_console.draw.connect(_draw_console)
	_console_vp.add_child(_console)
	add_child(_console_vp)
	var top := PlaneMesh.new()
	top.size = Vector2(5.9, 5.9)
	var screen := MeshInstance3D.new()
	screen.mesh = top
	screen.position.y = 0.3
	var sm := _std(Color.WHITE)
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_texture = _console_vp.get_texture()
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	screen.material_override = sm
	world.add_child(screen)
	# 最後一張打出牌的標記
	var pm := PrismMesh.new()
	pm.size = Vector3(0.55, 0.5, 0.2)
	_marker = MeshInstance3D.new()
	_marker.mesh = pm
	_marker.rotation_degrees.z = 180
	var mm := _std(Color("ffd060"))
	mm.emission_enabled = true
	mm.emission = Color("ffae20")
	_marker.material_override = mm
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	world.add_child(_marker)
	_build_back()


## 鏡頭後方的會所背景與三位角色(螢幕座標擺放,被牌桌自然遮住)。
func _screen_quad(r: Rect2, depth: float, mat: Material) -> MeshInstance3D:
	var k := 2 * depth * tan(deg_to_rad(FOV / 2)) / 720.0
	var q := QuadMesh.new()
	q.size = r.size * k
	var n := MeshInstance3D.new()
	n.mesh = q
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := r.get_center() - Vector2(640, 360)
	n.position = Vector3(c.x * k, -c.y * k, -depth)
	cam.add_child(n)
	return n


func _build_back() -> void:
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded, cull_disabled;
uniform sampler2D t : source_color, filter_linear_mipmap;
void fragment() {
	vec3 c = textureLod(t, UV, 1.2).rgb;
	vec3 halo = textureLod(t, UV, 4.5).rgb;
	float tw = 0.92 + 0.08 * sin(TIME * 1.7 + UV.x * 9.0);
	ALBEDO = c * 0.62 + halo * halo * 0.5 * tw;
}"
	var bm := ShaderMaterial.new()
	bm.shader = sh
	bm.set_shader_parameter("t", load("res://art/lounge.webp"))
	_screen_quad(Rect2(-60, -40, 1400, 933), 110, bm)
	var ps := Shader.new()
	ps.code = "shader_type spatial; render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D t : source_color, filter_linear_mipmap;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float lit = 0.75;
void fragment() {
	vec4 c = texture(t, region.xy + UV * region.zw);
	ALBEDO = c.rgb * lit;
	ALPHA = c.a * smoothstep(1.0, 0.8, UV.y);
}"
	for r: Rect2 in [Rect2(974, 48, 290, 580), Rect2(520, -2, 244, 488), Rect2(16, 48, 290, 580)]:
		var m := ShaderMaterial.new()
		m.shader = ps
		_people.append([_screen_quad(r, 90, m), m, 0.75])


func _update_people() -> void:
	for s in range(1, 4):
		var o := Cast.cutout(s, Cast.level(s))
		var tex: Texture2D = o[0]
		var r: Rect2 = o[1]
		var sz := tex.get_size()
		_people[s - 1][1].set_shader_parameter("t", tex)
		_people[s - 1][1].set_shader_parameter("region", Vector4(r.position.x / sz.x, r.position.y / sz.y, r.size.x / sz.x, r.size.y / sz.y))


# ------------------------------------------------------------ 牌的擺放

func display_hand() -> Array:
	var h: Array = g.players[0].hand.duplicate()
	if g.phase == Game.TURN and g.current == 0 and g.drawn >= 0:
		h.erase(g.drawn)
		h.append(g.drawn)
	return h


func _at(seat: int, pos: Vector3, local: Basis, scale_: float) -> Transform3D:
	var f := Basis(Vector3.UP, seat * PI / 2)
	return Transform3D(f * local.scaled(Vector3.ONE * scale_), f * pos)


func _flat() -> Basis:
	return Basis(Vector3.RIGHT, -PI / 2)


func _hand_basis() -> Basis:
	return Basis(Vector3.RIGHT, -0.72)


func _layout() -> Dictionary:
	var out := {}
	for s in 4:
		var p: Dictionary = g.players[s]
		for i in p.river.size():
			var row := mini(i / 6, 3)
			var col: int = i - row * 6
			out["r%d_%d" % [s, i]] = [p.river[i], _at(s, Vector3((col - 2.5) * 1.17, Tile.D * 0.56, 4.35 + row * 1.56), _flat(), 1.12), 0]
		for i in p.flowers.size():
			out["f%d_%d" % [s, i]] = [p.flowers[i], _at(s, Vector3((-9.2 if s == 0 else -11.5) + i * 0.82, Tile.D * 0.4, 9.4), _flat(), 0.78), 0]
		var x := 0.0
		var ms := 1.05
		var mz := 12.1
		if s == 0:
			var h := display_hand()
			var seen := {}
			x = -11.4
			for i in h.size():
				if i == h.size() - 1 and h.size() % 3 == 2:
					x += 0.35
				seen[h[i]] = seen.get(h[i], 0) + 1
				var up := 0.0
				if g.phase != Game.END and (i == hover or i == selected):
					up = 0.45
				var mark := 0
				if interactive and not g.can_discard(h[i]):
					mark = 2
				elif interactive and h[i] == suggested:
					mark = 1
				var b := _hand_basis()
				out["h0_%d_%d" % [h[i], seen[h[i]]]] = [h[i], _at(0, Vector3(x, 1.0, 12.6) + b.y * up, b, 1.22), mark]
				x += 1.26
			x += 0.1
		else:
			var reveal := g.phase == Game.END
			x = -9.2
			mz = 12.0
			ms = 0.92
			for i in p.hand.size():
				if not reveal and i == p.hand.size() - 1 and p.hand.size() % 3 == 2:
					x += 0.3
				var t := _at(s, Vector3(x, Tile.D * 0.46 if reveal else Tile.H * 0.46, mz), _flat() if reveal else Basis.IDENTITY, ms)
				out["h%d_%d" % [s, i]] = [p.hand[i] if reveal else -1, t, 0]
				x += 0.95
			x += 0.3
		for mi in p.melds.size():
			var m: Dictionary = p.melds[mi]
			var show_: bool = s == 0 or g.phase == Game.END
			for i in (3 if m.type in ["chow", "pon"] else 4):
				var k: int = m.kind + (i if m.type == "chow" else 0)
				var pos := Vector3(x + i * ms * 1.04, Tile.D * ms / 2, mz)
				if i == 3:
					pos = Vector3(x + ms * 1.04, Tile.D * ms * 1.5, mz)
				var basis := _flat()
				if m.type == "akong" and (i != 3 or not show_):
					basis = Basis(Vector3.RIGHT, PI / 2)
					k = -1
				out["m%d_%d_%d" % [s, mi, i]] = [k, _at(s, pos, basis, ms), 0]
			x += 3 * ms * 1.04 + 0.22
	return out


func _sync(snap := false) -> void:
	if g == null or g.players.is_empty():
		return
	var want := _layout()
	for key: String in _tiles.keys():
		if not want.has(key):
			_tiles[key].node.visible = false
			_pool.append(_tiles[key].node)
			_tiles.erase(key)
			_moving.erase(key)
	for key: String in want:
		var w: Array = want[key]
		if not _tiles.has(key):
			var n: MeshInstance3D
			if _pool.is_empty():
				n = MeshInstance3D.new()
				world.add_child(n)
			else:
				n = _pool.pop_back()
				n.visible = true
			var from: Transform3D = w[1]
			if not snap:
				if key[0] == "r" and not _fly.is_empty() and int(key[1]) == _fly.seat:
					from = _fly.from
					_fly = {}
				else:
					from.origin += Vector3(0, 2.2, 0)
			n.transform = from
			_tiles[key] = {"node": n, "target": w[1], "kind": -99}
		var t: Dictionary = _tiles[key]
		if t.target != w[1] or n_new(t):
			t.target = w[1]
			_moving[key] = true
		if t.kind != w[0]:
			t.kind = w[0]
			t.node.mesh = Tile.mesh(w[0])
		t.node.material_override = Tile.material(w[2])
	_marker.visible = g.phase == Game.CLAIM and not g.rob and g.claim_from >= 0
	if _marker.visible:
		var key := "r%d_%d" % [g.claim_from, g.players[g.claim_from].river.size() - 1]
		if _tiles.has(key):
			_marker.set_meta("at", _tiles[key].target.origin)


func n_new(t: Dictionary) -> bool:
	return t.kind == -99


func fly(seat: int, kind: int) -> void:
	var from := _at(seat, Vector3(0, 1.6, 11.5), _flat(), 1.0)
	if seat == 0:
		var h := display_hand()
		var key := "h0_%d_%d" % [kind, h.count(kind)]
		if _tiles.has(key):
			from = _tiles[key].node.transform
	_fly = {"seat": seat, "from": from}


func refresh() -> void:
	_tenpai = []
	if g and g.players[0].hand.size() % 3 == 1:
		_tenpai = Rules.waits(Rules.to_counts(g.players[0].hand), g.need(0))
	_update_people()
	_hint_key = []
	_sync()
	_console.queue_redraw()
	_console_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()


## 新的一局:清掉舊牌。
func reset() -> void:
	for t: Dictionary in _tiles.values():
		t.node.visible = false
		_pool.append(t.node)
	_tiles = {}
	_moving = {}
	refresh()


func say(seat: int, text: String, time := 1.1) -> void:
	bubbles[seat] = [text, time, 0.0]


func speak(seat: int, text: String, mood := 0) -> void:
	if text != "":
		lines[seat] = [text, 2.8, 0.0, mood]


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if not bubbles.is_empty() or not lines.is_empty():
		queue_redraw()
	for d: Dictionary in [bubbles, lines]:
		for s: int in d.keys():
			d[s][1] -= delta
			if d[s].size() > 2:
				d[s][2] += delta
			if d[s][1] <= 0:
				d.erase(s)
	if g:
		var now := [hover, selected, interactive, suggested, g.phase, g.current, g.drawn]
		if now != _state:
			_state = now
			_sync()
			queue_redraw()
		var k := 1.0 - exp(-delta * 14.0)
		for key: String in _moving.keys():
			var t: Dictionary = _tiles[key]
			var n: MeshInstance3D = t.node
			if n.transform.origin.distance_squared_to(t.target.origin) < 0.00002 and n.transform.basis.is_equal_approx(t.target.basis):
				n.transform = t.target
				_moving.erase(key)
			else:
				n.transform = n.transform.interpolate_with(t.target, k)
		for s in range(1, 4):
			var active: bool = g.phase != Game.END and g.current == s and g.phase != Game.CLAIM
			var p: Array = _people[s - 1]
			p[2] = lerpf(p[2], 1.08 if active or lines.has(s) else 0.7, 1.0 - exp(-delta * 6))
			p[1].set_shader_parameter("lit", p[2])
			p[0].scale = Vector3.ONE * (1.0 + sin(_time * 1.3 + s * 2.1) * 0.006)
		if _marker.visible:
			_marker.position = _marker.get_meta("at", Vector3.ZERO) + Vector3(0, 1.25 + sin(_time * 5) * 0.14, 0)


# ------------------------------------------------------------ 輸入

func tile_point(i: int) -> Vector2:
	var h := display_hand()
	var x := -11.4 + i * 1.26 + (0.35 if i == h.size() - 1 and h.size() % 3 == 2 else 0.0)
	return cam.unproject_position(Vector3(x, 1.0, 12.6))


func _hit(pos: Vector2) -> int:
	if g == null or g.phase == Game.END:
		return -1
	var n := display_hand().size()
	for i in n:
		var c := tile_point(i)
		var half := absf(tile_point(1).x - tile_point(0).x) / 2 if n > 1 else 29.0
		if absf(pos.x - c.x) <= half and absf(pos.y - c.y) < 52:
			return i
	return -1


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		hover = _hit(e.position)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		hover = _hit(e.position)
		if interactive and hover >= 0:
			var k: int = display_hand()[hover]
			if two_tap and selected != hover:
				selected = hover
			elif g.can_discard(k):
				selected = -1
				tile_clicked.emit(k)


# ------------------------------------------------------------ HUD

func _draw() -> void:
	if g == null:
		return
	for s in 4:
		_draw_plate(s)
	if g.phase != Game.END:
		_draw_hints()
	for s: int in lines:
		_draw_line(s)
	for s: int in bubbles:
		_draw_bubble(s)


func _draw_console() -> void:
	var c := _console
	c.draw_rect(Rect2(0, 0, 768, 768), Color("0b0a12"))
	c.draw_style_box(Art.box(Color("13111d"), 40, Color("3a3040"), 3), Rect2(150, 150, 468, 468))
	if g == null:
		return
	var f := Art.ui_font()
	c.draw_string(Art.tile_font(), Vector2(150, 320), "%s%s局" % [WINDS[g.round_wind % 4], "一二三四"[(g.dealer - g.first_dealer + 4) % 4]], HORIZONTAL_ALIGNMENT_CENTER, 468, 96, GOLD)
	c.draw_string(f, Vector2(150, 452), str(g.tiles_left()), HORIZONTAL_ALIGNMENT_CENTER, 468, 118, Color("f4f0ff"))
	c.draw_string(f, Vector2(150, 510), "剩餘", HORIZONTAL_ALIGNMENT_CENTER, 468, 38, Color("8f88a8"))
	if g.streak > 0:
		c.draw_string(f, Vector2(150, 572), "連莊 %d" % g.streak, HORIZONTAL_ALIGNMENT_CENTER, 468, 44, Color("ff8f6a"))
	for s in 4:
		var xf := Transform2D(-s * PI / 2, Vector2(384, 384))
		c.draw_set_transform_matrix(xf)
		var on: bool = g.phase != Game.END and g.current == s
		c.draw_style_box(Art.box(Color("ffc24a") if on else Color("2a2636"), 10), Rect2(-210, 352, 420, 16))
		if on:
			c.draw_style_box(Art.box(Color(1, 0.75, 0.25, 0.22), 30), Rect2(-230, 244, 460, 124))
		c.draw_style_box(Art.box(Color("b3262c") if s == g.dealer else Color("2b2738"), 18), Rect2(-196, 258, 84, 84))
		c.draw_string(Art.tile_font(), Vector2(-196, 322), WINDS[g.seat_of(s)], HORIZONTAL_ALIGNMENT_CENTER, 84, 64, Color.WHITE)
		c.draw_string(f, Vector2(-100, 324), str(g.players[s].score), HORIZONTAL_ALIGNMENT_CENTER, 290, 72, Color("ffe7b0") if on else Color("d8d2e6"))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_plate(s: int) -> void:
	var r: Rect2 = PLATES[s]
	var on: bool = g.phase != Game.END and g.current == s and g.phase != Game.CLAIM
	if on:
		draw_style_box(Art.glass(true), r)
	draw_style_box(_plate_on if on else _plate_off, r)
	var f := Art.ui_font()
	draw_string(Art.tile_font(), r.position + Vector2(34, 25), NAMES[s], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("fff4dc"))
	if s == g.dealer:
		draw_style_box(Art.box(Color("b3262c"), 5), Rect2(r.position + Vector2(80, 9), Vector2(24, 20)))
		draw_string(f, r.position + Vector2(80, 24), "莊", HORIZONTAL_ALIGNMENT_CENTER, 24, 14, Color.WHITE)
	draw_string(f, r.position + Vector2(0, 26), str(g.players[s].score), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14, 19, GOLD)
	if s > 0:
		var a: int = Cast.affection[Cast.IDS[s]]
		var lv := Cast.level(s)
		var ratio := 1.0
		if lv < 2:
			ratio = float(a - Cast.THRESHOLDS[lv]) / (Cast.THRESHOLDS[lv + 1] - Cast.THRESHOLDS[lv])
		var bar := Rect2(r.position + Vector2(34, 38), Vector2(r.size.x - 94, 5))
		draw_style_box(Art.box(Color(1, 1, 1, 0.12), 2), bar)
		if ratio > 0:
			draw_style_box(Art.box(Color("ff7fa8"), 2), Rect2(bar.position, Vector2(bar.size.x * ratio, 5)))
		draw_string(f, r.position + Vector2(0, 45), "好感 %d" % a, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 12, 11, Color("ffb3cb"))
	else:
		draw_string(f, r.position + Vector2(34, 45), WINDS[g.seat_of(0)] + "家", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("b8b0cc"))


func _draw_hints() -> void:
	var key := [hover if interactive else -1, g.players[0].hand.hash(), g.wall.size(), g.claim_tile, g.current]
	if key != _hint_key:
		_hint_key = key
		_hint_waits = _tenpai
		if interactive and hover >= 0 and hover < display_hand().size():
			var c := Rules.to_counts(g.players[0].hand)
			c[display_hand()[hover]] -= 1
			_hint_waits = Rules.waits(c, g.need(0))
		_hint_left = AI.unseen(g, 0)
	var waits := _hint_waits
	if waits.is_empty():
		return
	var shown := mini(waits.size(), 9)
	var r := Rect2(224, 548, 52 + shown * 46, 62)
	draw_style_box(Art.glass(true), r)
	draw_string(Art.tile_font(), r.position + Vector2(12, 40), "聽", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, GOLD)
	var left := _hint_left
	for i in shown:
		var x := r.position.x + 48 + i * 46
		Art.draw(self, Transform2D(0, Vector2(0.46, 0.46), 0, Vector2(x, r.position.y + 5)), waits[i])
		draw_string(Art.ui_font(), Vector2(x - 4, r.position.y + 58), "%d張" % left[waits[i]], HORIZONTAL_ALIGNMENT_CENTER, 36, 12, Color.WHITE)


func _draw_line(s: int) -> void:
	var t: String = lines[s][0]
	var a := minf(1.0, lines[s][1] * 3)
	var w := (94.0 if s > 0 else 36.0) + t.length() * 17
	var at: Vector2 = LINES_AT[s]
	var r := Rect2(at - Vector2(w / 2, 20), Vector2(w, 40))
	r.position.x = clampf(r.position.x, 48, 1268 - w)
	var sb: StyleBoxFlat = Art.box(Color("fffaf0"), 18).duplicate()
	sb.bg_color.a = 0.95 * a
	sb.shadow_color = Color(0, 0, 0, 0.35 * a)
	sb.shadow_size = 8
	draw_style_box(sb, r)
	var tx := r.position.x
	if s > 0:
		var fr := Rect2(r.position + Vector2(-34, -30), Vector2(92, 92))
		draw_style_box(Art.box(Color("e2b660", a), 10), fr.grow(3))
		Cast.draw_mood(self, s, lines[s][3], fr, Color(1, 1, 1, a))
		tx += 58
	draw_string(Art.ui_font(), Vector2(tx, at.y + 6), t, HORIZONTAL_ALIGNMENT_CENTER, r.end.x - tx, 16, Color(0.22, 0.12, 0.2, a))


func _draw_bubble(s: int) -> void:
	var b: Array = bubbles[s]
	var a := minf(1.0, b[1] * 4)
	var pop := 1.0 + 0.9 * pow(1.0 - clampf(b[2] / 0.16, 0, 1), 2)
	var fs := int(76 * pop)
	var f := Art.tile_font()
	var text: String = b[0]
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos: Vector2 = BUBBLES[s] + Vector2(-w / 2, fs * 0.35)
	var c: Color = {"碰": Color("5ab4ff"), "吃": Color("58e0a0"), "槓": Color("c88bff"), "暗槓": Color("c88bff"), "加槓": Color("c88bff")}.get(text, Color("ffd070"))
	for e: Array in [[34, 0.12], [22, 0.22]]:
		draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, e[0], Color(c, e[1] * a))
	draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, Color(c.darkened(0.72), a))
	draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(c.lightened(0.55), a))
