extends Control
## 牌桌:頂樓泳池實景(含牌桌與椅子)+ 坐在桌邊的對手逐格動畫 + 3D 牌。
## 由遠到近:實景 → 對手影子 → 對手身體 → 牌 → 伸到桌面上的前臂 → HUD。
## 鏡頭、位置與遮罩沿用夜雀麻將(Codex)重製版;參考場景單位 ÷ K = 本場景單位(牌寬 1)。

signal tile_clicked(kind: int)

const Art := preload("res://scripts/tile_art.gd")
const Tile := preload("res://scripts/tile3d.gd")
const Cast := preload("res://scripts/cast.gd")
const Rules := preload("res://scripts/rules.gd")
const AI := preload("res://scripts/ai.gd")
const Game := preload("res://scripts/game.gd")
const NAMES := Cast.NAMES
const WINDS := "東南西北"
const TERRACE := preload("res://art/rooftop/terrace.webp")
const K := 0.34
const FOV := 32.004
const FPS := 24.0
const CELL := Vector2(480, 360)
const PAGE := 16
## 對手在畫面中的範圍(畫面比例)。1 右、2 對家、3 左
const BOXES := [Rect2(), Rect2(0.491, 0.051, 0.619, 0.825), Rect2(0.34, 0.037, 0.320, 0.427), Rect2(-0.110, 0.070, 0.613, 0.817)]
## 各家牌架到桌心的距離與橫移(參考單位)
const RACK := [2.56, 3.06, 2.50, 3.06]
const RACK_SHIFT := [0.0, 0.13, 0.0, -0.13]
const HSTEP := 0.36 / K
const PLATES := [Rect2(16, 672, 176, 34), Rect2(1090, 540, 174, 34), Rect2(553, 266, 174, 34), Rect2(16, 540, 174, 34)]
const BUBBLES := [Vector2(640, 500), Vector2(1010, 330), Vector2(640, 230), Vector2(270, 330)]
const LINES_AT := [Vector2(640, 600), Vector2(905, 112), Vector2(850, 196), Vector2(375, 112)]
const GOLD := Color("e8c078")
const MATTE := "shader_type spatial; render_mode unshaded, cull_disabled, depth_draw_never%s;
uniform sampler2D t : source_color, filter_linear;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
uniform int seat = 2;
uniform int mode = 0;
uniform float lit = 1.0;
void fragment() {
	vec2 p = SCREEN_UV;
	vec2 uv = region.xy + UV * region.zw;
	vec4 c = texture(t, uv);
	float matte = 1.0;
	if (mode == 1) {
		float left_edge = mix(0.225, 0.025, clamp((p.y - 0.424) / 0.531, 0.0, 1.0));
		float inside = smoothstep(0.423, 0.427, p.y) * smoothstep(left_edge - 0.003, left_edge + 0.003, p.x);
		inside *= 1.0 - smoothstep(1.0 - left_edge - 0.003, 1.0 - left_edge + 0.003, p.x);
		float elbow;
		if (seat == 2) {
			elbow = (1.0 - smoothstep(0.475, 0.495, p.y)) * smoothstep(0.342, 0.350, p.x) * (1.0 - smoothstep(0.651, 0.660, p.x));
		} else if (seat == 3) {
			elbow = smoothstep(0.191, 0.231, p.x) * (1.0 - smoothstep(0.725, 0.765, p.y));
		} else {
			elbow = (1.0 - smoothstep(0.756, 0.805, p.x)) * (1.0 - smoothstep(0.730, 0.770, p.y));
		}
		matte = elbow * inside;
	}
	float bottom = seat == 2 ? 0.516 : 0.870;
	float falloff = seat == 2 ? 0.020 : 0.052;
	matte *= 1.0 - smoothstep(bottom - falloff, bottom, p.y);
	if (mode == 2) {
		vec2 s = 3.0 / vec2(textureSize(t, 0));
		float a = (c.a + texture(t, uv + vec2(s.x, 0.0)).a + texture(t, uv - vec2(s.x, 0.0)).a
			+ texture(t, uv + vec2(0.0, s.y)).a + texture(t, uv - vec2(0.0, s.y)).a) / 5.0;
		ALBEDO = vec3(0.018, 0.026, 0.023);
		ALPHA = a * matte * 0.31;
	} else {
		ALBEDO = c.rgb * lit;
		ALPHA = c.a * matte;
	}
}"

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
var _marker: MeshInstance3D
var _tiles := {}      # key -> {node, shadow, target, kind}
var _pool := []
var _people := []     # [body, arm, shadow 材質, 亮度, 動作開始時間或 -1, 上次影格]
var _cues := {}
var _sheets := {}
var _fly := {}
var _tenpai := []
var _time := 0.0
var _state := []         # 上次擺放時的狀態;沒變就不重算
var _moving := {}
var _hint_key := []
var _hint_waits := []
var _hint_left := []
var _blob_mesh: PlaneMesh
var _blob_mat: StandardMaterial3D


func _ready() -> void:
	_build_world()
	visibility_changed.connect(func() -> void: world.visible = visible)
	mouse_exited.connect(func() -> void: hover = -1)
	Tile.build_atlas(self)


# ------------------------------------------------------------ 場景

func _build_world() -> void:
	world = Node3D.new()
	add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0a181b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f7e4cb")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

	cam = Camera3D.new()
	cam.fov = FOV
	cam.far = 200
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0, 4.904, 9.562) / K, Vector3(0, 0, -1.957) / K)
	cam.make_current()

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-57, -24, 0)
	sun.light_color = Color("fff0d6")
	sun.light_energy = 0.8
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-28, 134, 0)
	fill.light_color = Color("afdaf2")
	fill.light_energy = 0.2
	world.add_child(fill)

	# 每張牌底下的柔和影子
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var q := (Vector2(x, y) - Vector2(31.5, 31.5)) / 32.0
			img.set_pixel(x, y, Color(0.014, 0.032, 0.035, pow(maxf(0.0, 1.0 - q.length_squared()), 2.3) * 0.59))
	_blob_mesh = PlaneMesh.new()
	_blob_mesh.size = Vector2(0.69, 0.53) / K
	_blob_mat = StandardMaterial3D.new()
	_blob_mat.albedo_texture = ImageTexture.create_from_image(img)
	_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blob_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	# 最後一張打出牌的標記
	var pm := PrismMesh.new()
	pm.size = Vector3(0.55, 0.5, 0.2)
	_marker = MeshInstance3D.new()
	_marker.mesh = pm
	_marker.rotation_degrees.z = 180
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color("ffd060")
	mm.emission_enabled = true
	mm.emission = Color("ffae20")
	_marker.material_override = mm
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	world.add_child(_marker)
	_build_people()


## 貼在鏡頭前、剛好蓋住畫面上 r(1280x720 像素)的平面。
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


func _seat_rect(s: int) -> Rect2:
	var b: Rect2 = BOXES[s]
	var box := Rect2(b.position * Vector2(1280, 720), b.size * Vector2(1280, 720))
	var sc := box.size / 0.75
	return Rect2(box.position - sc * Vector2(0.125, 0.083), sc)


func _build_people() -> void:
	var bm := ShaderMaterial.new()
	bm.shader = Shader.new()
	bm.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled;
uniform sampler2D t : source_color, filter_linear_mipmap;
void fragment() { ALBEDO = texture(t, UV).rgb; }"
	bm.set_shader_parameter("t", TERRACE)
	_screen_quad(Rect2(0, 0, 1280, 720), 110, bm)
	var path := "res://art/rooftop/cues.json"
	_cues = JSON.parse_string(FileAccess.get_file_as_string(path))
	var flat := Shader.new()
	flat.code = MATTE % ""
	var ontop := Shader.new()
	ontop.code = MATTE % ", depth_test_disabled"
	for s in range(1, 4):
		var mats := []
		for mode in 3:
			var m := ShaderMaterial.new()
			m.shader = ontop if mode == 1 else flat
			m.render_priority = 10 if mode == 1 else 0
			m.set_shader_parameter("seat", s)
			m.set_shader_parameter("mode", mode)
			mats.append(m)
		var r := _seat_rect(s)
		_screen_quad(Rect2(r.position + Vector2(-12.8, 14.4), r.size), 106, mats[2])
		_screen_quad(r, 100, mats[0])
		_screen_quad(r, 30, mats[1])
		_people.append([mats[0], mats[1], mats[2], 1.0, -1.0, ""])


func _sheet(name: String) -> Texture2D:
	if not _sheets.has(name):
		_sheets[name] = load("res://art/rooftop/%s.webp" % name)
	return _sheets[name]


## 每格畫面挑出該播的影格:待機來回擺動後停一下;出牌時播一次。
func _animate_people() -> void:
	for s in range(1, 4):
		var p: Array = _people[s - 1]
		var id: String = Cast.IDS[s]
		var cue: Dictionary = _cues[id]
		var clip := "idle"
		var frame := 0
		if p[4] >= 0 and (_time - p[4]) * FPS < cue.discard:
			clip = "discard"
			frame = clampi(floori((_time - p[4]) * FPS), 0, int(cue.discard) - 1)
		else:
			p[4] = -1.0
			var n: int = cue.idle
			var cycle := maxi(2, n * 2 - 2)
			var step := floori(fposmod(_time + s * 1.36, 3.8 + s * 0.51) * FPS)
			if step < cycle:
				frame = step if step < n else cycle - step
		var stamp := "%s-%d" % [clip, frame]
		if stamp == p[5]:
			continue
		p[5] = stamp
		var tex := _sheet("%s-%s-%d" % [id, clip, frame / PAGE])
		var cell := frame % PAGE
		var sz := tex.get_size()
		var region := Vector4(cell % 4 * CELL.x / sz.x, cell / 4 * CELL.y / sz.y, CELL.x / sz.x, CELL.y / sz.y)
		for i in 3:
			p[i].set_shader_parameter("t", tex)
			p[i].set_shader_parameter("region", region)


## 出牌動作;回傳牌離手的秒數。
func act(s: int) -> float:
	if s <= 0 or s > 3:
		return 0.0
	_people[s - 1][4] = _time
	return (float(_cues[Cast.IDS[s]].release) + 0.2) / FPS


# ------------------------------------------------------------ 牌的擺放

func display_hand() -> Array:
	var h: Array = g.players[0].hand.duplicate()
	if g.phase == Game.TURN and g.current == 0 and g.drawn >= 0:
		h.erase(g.drawn)
		h.append(g.drawn)
	return h


## 以座位為準的區域座標(參考單位)轉成場景變換。
func _at(seat: int, pos: Vector3, local: Basis, scale_: float) -> Transform3D:
	var f := Basis(Vector3.UP, seat * PI / 2)
	return Transform3D(f * local.scaled(Vector3.ONE * scale_), f * (pos / K))


func _flat() -> Basis:
	return Basis(Vector3.RIGHT, -PI / 2)


## 平放牌中心的高度(參考單位)。
func _lay(sc: float) -> float:
	return Tile.D * sc * K / 2


func _layout() -> Dictionary:
	var out := {}
	for s in 4:
		var p: Dictionary = g.players[s]
		var rs := 0.78
		for i in p.river.size():
			var row: int = i / 6
			var col: int = i - row * 6
			var z := 0.95 + mini(row, 3) * 0.36 + maxi(row - 3, 0) * 0.04
			out["r%d_%d" % [s, i]] = [p.river[i], _at(s, Vector3((col - 2.5) * 0.28 + maxi(row - 3, 0) * 0.06, _lay(rs), z), _flat(), rs), 0]
		var d: float = RACK[s]
		var shift: float = RACK_SHIFT[s]
		var fs := 0.62
		for i in p.flowers.size():
			out["f%d_%d" % [s, i]] = [p.flowers[i], _at(s, Vector3(-2.6 + i * 0.22, _lay(fs), d - 0.5), _flat(), fs), 0]
		var ms := 0.83 if s == 0 else 0.75
		var mw := ms * K * 1.02
		var n: int = p.hand.size()
		var melds_w: float = p.melds.size() * (3 * mw + 0.06)
		var x := 0.0
		if s == 0:
			var h := display_hand()
			var step := HSTEP * K
			x = -(n * step + melds_w + 0.14) / 2 + step / 2
			var seen := {}
			for i in h.size():
				if i == h.size() - 1 and h.size() % 3 == 2:
					x += 0.14
				seen[h[i]] = seen.get(h[i], 0) + 1
				var up := 0.0
				if g.phase != Game.END and (i == hover or i == selected):
					up = 0.1
				var mark := 0
				if interactive and not g.can_discard(h[i]):
					mark = 2
				elif interactive and h[i] == suggested:
					mark = 1
				out["h0_%d_%d" % [h[i], seen[h[i]]]] = [h[i], _at(0, Vector3(x, Tile.H * K / 2 + 0.005 + up, d), Basis.IDENTITY, 1.0), mark]
				x += step
			x += 0.1 - step / 2 + mw / 2
		else:
			var reveal := g.phase == Game.END
			var hs := 0.86
			var step := 0.299
			x = -(n * step + melds_w) / 2 + step / 2 + shift
			for i in n:
				if not reveal and i == n - 1 and n % 3 == 2:
					x += 0.1
				var t := _at(s, Vector3(x, _lay(hs) if reveal else Tile.H * hs * K / 2, d), _flat() if reveal else Basis.IDENTITY, hs)
				out["h%d_%d" % [s, i]] = [p.hand[i] if reveal else -1, t, 0]
				x += step
			x += 0.06 - step / 2 + mw / 2
		for mi in p.melds.size():
			var m: Dictionary = p.melds[mi]
			for i in (3 if m.type in ["chow", "pon"] else 4):
				var k: int = m.kind + (i if m.type == "chow" else 0)
				var pos := Vector3(x + mini(i, 2) * mw, _lay(ms), d + 0.05)
				if i == 3:
					pos = Vector3(x + mw, _lay(ms) * 3, d + 0.05)
				var basis := _flat()
				if m.type == "akong" and (i != 3 or (s != 0 and g.phase != Game.END)):
					basis = Basis(Vector3.RIGHT, PI / 2)
					k = -1
				out["m%d_%d_%d" % [s, mi, i]] = [k, _at(s, pos, basis, ms), 0]
			x += 3 * mw + 0.06
	return out


func _sync(snap := false) -> void:
	if g == null or g.players.is_empty():
		return
	var want := _layout()
	for key: String in _tiles.keys():
		if not want.has(key):
			var old: Dictionary = _tiles[key]
			old.node.visible = false
			old.blob.visible = false
			_pool.append([old.node, old.blob])
			_tiles.erase(key)
			_moving.erase(key)
	for key: String in want:
		var w: Array = want[key]
		if not _tiles.has(key):
			var n: MeshInstance3D
			var b: MeshInstance3D
			if _pool.is_empty():
				n = MeshInstance3D.new()
				world.add_child(n)
				b = MeshInstance3D.new()
				b.mesh = _blob_mesh
				b.material_override = _blob_mat
				b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				world.add_child(b)
			else:
				var e: Array = _pool.pop_back()
				n = e[0]
				b = e[1]
				n.visible = true
				b.visible = true
			var from: Transform3D = w[1]
			if not snap:
				if key[0] == "r" and not _fly.is_empty() and int(key[1]) == _fly.seat:
					from = _fly.from
					_fly = {}
				else:
					from.origin += Vector3(0, 0.5 / K, 0)
			n.transform = from
			_tiles[key] = {"node": n, "blob": b, "target": w[1], "kind": -99}
			_place_blob(_tiles[key])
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


## 影子貼在桌面,離桌越高越淡越大。
func _place_blob(t: Dictionary) -> void:
	var o: Vector3 = t.node.transform.origin
	var b: MeshInstance3D = t.blob
	var lift := maxf(0.0, o.y * K - 0.12)
	b.position = Vector3(o.x + 0.055 / K, 0.004 / K, o.z + 0.051 / K)
	b.basis = Basis(Vector3.UP, t.node.transform.basis.get_euler().y).scaled(Vector3.ONE * t.node.transform.basis.get_scale().x * (1.0 + lift * 0.5))
	b.transparency = clampf(lift * 1.5, 0.0, 0.8)


func n_new(t: Dictionary) -> bool:
	return t.kind == -99


## 出牌:對手先播伸手動作,回傳牌離手的秒數(呼叫端等這麼久再把牌放上桌)。
func fly(seat: int, kind: int) -> float:
	var from := _at(seat, Vector3(0, 0.3, 1.6), _flat(), 1.0)
	var wait := act(seat)
	if seat == 0:
		var h := display_hand()
		var key := "h0_%d_%d" % [kind, h.count(kind)]
		if _tiles.has(key):
			from = _tiles[key].node.transform
	else:
		var cue: Array = _cues[Cast.IDS[seat]].hand
		var r := _seat_rect(seat)
		var at := _desk_point(r.position + Vector2(cue[0], cue[1]) * r.size)
		from = Transform3D(Basis(Vector3.UP, seat * PI / 2) * _flat().scaled(Vector3.ONE * 0.86), at)
	_fly = {"seat": seat, "from": from}
	return wait


## 畫面上的一點投到桌面上(限制在桌內)。
func _desk_point(p: Vector2) -> Vector3:
	var o := cam.project_ray_origin(p)
	var dir := cam.project_ray_normal(p)
	var y := _lay(0.86) / K
	var hit := o + dir * ((y - o.y) / minf(dir.y, -0.001))
	hit.x = clampf(hit.x, -2.71 / K, 2.71 / K)
	hit.z = clampf(hit.z, -2.21 / K, 2.11 / K)
	return hit


func refresh() -> void:
	_tenpai = []
	if g and g.players[0].hand.size() % 3 == 1:
		_tenpai = Rules.waits(Rules.to_counts(g.players[0].hand), g.need(0))
	_hint_key = []
	_sync()
	queue_redraw()


## 新的一局:清掉舊牌。
func reset() -> void:
	for t: Dictionary in _tiles.values():
		t.node.visible = false
		t.blob.visible = false
		_pool.append([t.node, t.blob])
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
	_animate_people()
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
			_place_blob(t)
		for s in range(1, 4):
			var active: bool = g.phase != Game.END and g.current == s and g.phase != Game.CLAIM
			var p: Array = _people[s - 1]
			p[3] = lerpf(p[3], 1.04 if active or lines.has(s) else 0.94, 1.0 - exp(-delta * 6))
			p[0].set_shader_parameter("lit", p[3])
			p[1].set_shader_parameter("lit", p[3])
		if _marker.visible:
			_marker.position = _marker.get_meta("at", Vector3.ZERO) + Vector3(0, 0.42 / K + sin(_time * 5) * 0.14, 0)


# ------------------------------------------------------------ 輸入

func tile_point(i: int) -> Vector2:
	var key: String = _hand_key(i)
	if _tiles.has(key):
		return cam.unproject_position(_tiles[key].target.origin)
	return Vector2(-999, -999)


func _hand_key(i: int) -> String:
	var h := display_hand()
	var k: int = h[i]
	var c := 0
	for j in i + 1:
		if h[j] == k:
			c += 1
	return "h0_%d_%d" % [k, c]


func _hit(pos: Vector2) -> int:
	if g == null or g.phase == Game.END:
		return -1
	var n := display_hand().size()
	for i in n:
		var c := tile_point(i)
		var half := absf(tile_point(1).x - tile_point(0).x) / 2 if n > 1 else 29.0
		if absf(pos.x - c.x) <= half and absf(pos.y - c.y) < 48:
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
	_draw_header()
	for s in 4:
		_draw_plate(s)
	if g.phase != Game.END:
		_draw_hints()
	for s: int in lines:
		_draw_line(s)
	for s: int in bubbles:
		_draw_bubble(s)



func _draw_plate(s: int) -> void:
	var r: Rect2 = PLATES[s]
	var on: bool = g.phase != Game.END and g.current == s and g.phase != Game.CLAIM
	var f := Art.ui_font()
	var ink := Color("1d1a12") if on else Art.UI_PAPER
	draw_style_box(Art.card(Art.UI_GOLD if on else Color("0e2326d9"), Color("fbe4b8") if on else Color("8e7853b0"), 6), r)
	draw_string(f, r.position + Vector2(12, 23), WINDS[g.seat_of(s)], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink if on else Art.UI_GOLD)
	draw_string(f, r.position + Vector2(36, 23), NAMES[s], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
	var x := 36.0 + f.get_string_size(NAMES[s], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 6
	if s == g.dealer:
		draw_style_box(Art.box(Color("b3262c"), 4), Rect2(r.position + Vector2(x, 7), Vector2(20, 20)))
		draw_string(f, r.position + Vector2(x, 22), "莊", HORIZONTAL_ALIGNMENT_CENTER, 20, 12, Color.WHITE)
	draw_string(f, r.position + Vector2(0, 23), str(g.players[s].score), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 12, 16, ink)
	if s > 0:
		var a: int = Cast.affection[Cast.IDS[s]]
		var lv := Cast.level(s)
		var ratio := 1.0
		if lv < Cast.THRESHOLDS.size() - 1:
			ratio = float(a - Cast.THRESHOLDS[lv]) / (Cast.THRESHOLDS[lv + 1] - Cast.THRESHOLDS[lv])
		var bar := Rect2(r.position + Vector2(12, r.size.y - 9), Vector2(r.size.x - 24, 3))
		draw_style_box(Art.box(Color(1, 1, 1, 0.15), 1), bar)
		if ratio > 0:
			draw_style_box(Art.box(Color("ff8fb0"), 1), Rect2(bar.position, Vector2(bar.size.x * ratio, 3)))


## 左上標誌與上方局況。
func _draw_header() -> void:
	var f := Art.ui_font()
	draw_style_box(Art.card(Color("0a181bd9"), Color("8e7853"), 8), Rect2(16, 14, 40, 40))
	draw_string(Art.tile_font(), Vector2(16, 44), "雀", HORIZONTAL_ALIGNMENT_CENTER, 40, 24, Art.UI_GOLD)
	draw_string_outline(Art.tile_font(), Vector2(66, 36), "夜雀麻將", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.55))
	draw_string(Art.tile_font(), Vector2(66, 36), "夜雀麻將", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Art.UI_PAPER)
	draw_string_outline(f, Vector2(67, 54), "頂樓泳池 · 台灣十六張", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.55))
	draw_string(f, Vector2(67, 54), "頂樓泳池 · 台灣十六張", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Art.UI_DIM)
	var t := "%s%s局 · 餘 %d 張" % [WINDS[g.round_wind % 4], "一二三四"[(g.dealer - g.first_dealer + 4) % 4], g.tiles_left()]
	if g.streak > 0:
		t += " · 連莊 %d" % g.streak
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 32
	var r := Rect2(640 - w / 2, 14, w, 30)
	draw_style_box(Art.card(Color("0e2326d9"), Color("8e7853b0"), 6), r)
	draw_string(f, r.position + Vector2(0, 21), t, HORIZONTAL_ALIGNMENT_CENTER, w, 15, Art.UI_PAPER)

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
	var r := Rect2(16, 70, 52 + shown * 46, 62)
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
