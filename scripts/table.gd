extends Control
## 牌桌:高角度鏡頭看整張桌子(參考明星三缺一、神來也麻將的構圖)。
## 三位對手坐在桌子後方(左後、正後、右後),桌緣自然擋住下半身;你的手牌大而清楚排在最下方。
## 座標以「參考單位」計(1 單位約 10 公分,牌寬 0.34);÷ K 換成場景單位(牌寬 1)。

signal tile_clicked(kind: int)

const Art := preload("res://scripts/tile_art.gd")
const Tile := preload("res://scripts/tile3d.gd")
const Cast := preload("res://scripts/cast.gd")
const Rules := preload("res://scripts/rules.gd")
const AI := preload("res://scripts/ai.gd")
const Game := preload("res://scripts/game.gd")
const WINDS := "東南西北"
const BACKDROP := preload("res://art/tw/room.webp")
const TABLE_PLATE := "res://art/tw/table.webp"
## 圖層離鏡頭的距離(越大越後面):背景 250 > 對家 PEOPLE_DEPTH > 桌子 > 左右兩家的參考圖圖層
const PLATE_DEPTH := 180.0
const FRONT_DEPTH := 170.0
const K := 0.34
const FOV := 53.2
const EYE := Vector3(0.012, 2.727, 6.36)
const AIM := Vector3(0.137, 0.9, -0.306)
## 桌面半寬、牌架到桌心的距離(參考單位)
const HALF := 3.7
const RACK := [3.05, 3.1, 3.1, 3.1]
const RACK_SHIFT := [0.0, 1.1, 0.0, -1.1]
## 你的手牌:比例、間距、向後仰的角度
const HSCALE := 1.0
const HSTEP := 0.35 * 1.0
const HSTRETCH := 1.18   # 手牌拉高一點(參考圖的牌比較修長)
const HSHIFT := 0.22     # 手牌整排往右(對齊參考圖)
## 你的副露:跟手牌同一排、靠右,比例略小
const MSCALE := 0.9
const HTILT := -0.2
## 對手:前臂靠在桌緣的位置(參考單位)與畫面高度
## 立繪的位置:對家在遠端桌後;左右兩家坐在桌子左右兩側外面,側身朝向桌子中間。
const SEATS := [Vector3.ZERO, Vector3(HALF + 0.2, -0.5, 1.4), Vector3(0, -0.15, -4.0), Vector3(-HALF - 0.2, -0.5, 1.4)]
## 照定稿參考圖擺人(畫面 1280x720):左右兩家是手腕靠桌框的點 x,y;對家是臉中心;z 是臉高(像素)
const FACE_AT := [Vector3.ZERO, Vector3(985, 366, 105), Vector3(615, 125, 80), Vector3(295, 366, 105)]
const PEOPLE_DEPTH := 200.0
const PLATES := [Rect2(16, 672, 176, 34), Rect2(1096, 430, 174, 34), Rect2(330, 88, 174, 34), Rect2(10, 430, 174, 34)]
const BUBBLES := [Vector2(640, 470), Vector2(1010, 300), Vector2(640, 170), Vector2(270, 300)]
const LINES_AT := [Vector2(640, 600), Vector2(930, 215), Vector2(860, 70), Vector2(340, 215)]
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
var _marker: MeshInstance3D
var _tiles := {}      # key -> {node, blob, target, kind}
var _pool := []
var _people := []     # 每位對手:{quad, mat, lit, id, players, cur, blend, key}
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

func _mat(tex: Texture2D, tint: Color, rough: float, uv := Vector3.ONE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_scale = uv
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _box(size_: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size_ / K
	var n := MeshInstance3D.new()
	n.mesh = b
	n.material_override = mat
	n.position = pos / K
	world.add_child(n)
	return n


func _build_world() -> void:
	world = Node3D.new()
	add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0e1a14")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f7e4cb")
	env.ambient_light_energy = 0.36
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

	cam = Camera3D.new()
	cam.fov = FOV
	cam.far = 300
	world.add_child(cam)
	cam.look_at_from_position(EYE / K, AIM / K)
	cam.make_current()

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -28, 0)
	sun.light_color = Color("fff0d6")
	sun.light_energy = 0.68
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.shadow_opacity = 0.55
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-28, 134, 0)
	fill.light_color = Color("afdaf2")
	fill.light_energy = 0.22
	world.add_child(fill)

	# 背景:定稿參考圖的巷口熱炒店(同一個鏡頭角度,人和桌子拿掉)
	var bm := ShaderMaterial.new()
	bm.shader = Shader.new()
	bm.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled;
uniform sampler2D t : source_color, filter_linear_mipmap;
void fragment() { ALBEDO = textureLod(t, UV, 0.4).rgb; }"
	bm.set_shader_parameter("t", BACKDROP)
	_screen_quad(Rect2(0, 0, 1280, 720), 250, bm)

	# 牌桌:有定稿參考圖拆出來的桌子圖層就用它(在人物後面那層和前景人物之間);
	# 沒有的話用 3D 綠呢桌面、木框。牌一律是 3D,疊在最上面。
	if ResourceLoader.exists(TABLE_PLATE):
		_screen_quad(Rect2(0, 0, 1280, 720), PLATE_DEPTH, _layer_mat(load(TABLE_PLATE)))
	else:
		_build_table()

	# 每張牌底下的柔和影子
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var q := (Vector2(x, y) - Vector2(31.5, 31.5)) / 32.0
			img.set_pixel(x, y, Color(0.014, 0.032, 0.035, pow(maxf(0.0, 1.0 - q.length_squared()), 2.3) * 0.5))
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


## 對手:坐姿圖的平面,臉的位置與大小(Cast.face)對齊 FACE_AT,照定稿參考圖。
## 有 GrokBot 動作影片就播影片(洋紅背景在著色器裡去掉),兩個播放器交叉淡入切換動作;沒有就用靜態圖。
const VIDEO_ASPECT := 1152.0 / 1744.0
const PEOPLE_SHADER := "shader_type spatial; render_mode unshaded, cull_disabled, depth_prepass_alpha;
uniform sampler2D t0 : source_color, filter_linear;
uniform sampler2D t1 : source_color, filter_linear;
uniform float blend = 0.0;
uniform bool keyed = false;
uniform float lit = 0.84;
uniform bool flip = false;
// 只畫前臂那一條(圖上 u >= band.x、band.y <= v <= band.z);band.w = 0 表示整張都畫
uniform vec4 band = vec4(0.0);
// 左右兩家全畫面圖層/影片:桌面以下被桌子圖層擋住(tmask 是桌子圖層)
uniform sampler2D tmask : filter_linear;
uniform bool use_mask = false;
vec4 unkey(vec4 c) {
	if (!keyed) return c;
	float m = min(c.r, c.b) - c.g;
	float a = 1.0 - smoothstep(0.10, 0.32, m);
	float spill = max(m, 0.0);
	c.r -= spill; c.b -= spill;
	return vec4(c.rgb, a);
}
void fragment() {
	vec2 uv = vec2(flip ? 1.0 - UV.x : UV.x, UV.y);
	vec4 c = mix(unkey(texture(t0, uv)), unkey(texture(t1, uv)), blend);
	if (band.w > 0.0) {
		c.a *= smoothstep(band.x - 0.03, band.x, uv.x) * smoothstep(band.y - 0.012, band.y, uv.y) * (1.0 - smoothstep(band.z, band.z + 0.012, uv.y));
	}
	if (use_mask && UV.y >= 400.0 / 720.0) {
		c.a *= 1.0 - texture(tmask, UV).a;
	}
	ALBEDO = c.rgb * lit;
	ALPHA = c.a;
}"


func _build_people() -> void:
	var sh := Shader.new()
	sh.code = PEOPLE_SHADER
	# 第二遍:只有前臂,不做深度測試,蓋在桌框上(手肘靠桌);身體在第一遍被桌框擋住
	var top := Shader.new()
	top.code = PEOPLE_SHADER.replace("depth_prepass_alpha", "depth_test_disabled")
	for s in range(1, 4):
		var m := ShaderMaterial.new()
		m.shader = sh
		if s != 2:
			m.next_pass = ShaderMaterial.new()
			m.next_pass.shader = top
			m.next_pass.render_priority = 1   # 前臂在桌子圖層之後畫
		if s != 2 and ResourceLoader.exists(TABLE_PLATE):
			m.set_shader_parameter("tmask", load(TABLE_PLATE))
		var q := MeshInstance3D.new()
		q.mesh = QuadMesh.new()
		q.material_override = m
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cam.add_child(q)
		var players := []
		for i in 2:
			var v := VideoStreamPlayer.new()
			v.self_modulate = Color.TRANSPARENT
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.size = Vector2.ONE
			v.finished.connect(_clip_done.bind(s, i))
			add_child(v)
			players.append(v)
		_people.append({"quad": q, "mat": m, "lit": 1.0, "id": "", "players": players, "cur": 0, "blend": 0.0, "key": "", "video": false, "pending": false, "aspect": VIDEO_ASPECT, "full": false})


func _update_people() -> void:
	var names := []
	for key: String in Cast.ACTIONS:
		for s in range(1, 4):
			names.append(Cast.clip_name(s, key))
	Cast.Clips.want(self, names)
	for s in range(1, 4):
		var p: Dictionary = _people[s - 1]
		var video := Cast.clip(s, "idle") != null
		if p.id == Cast.IDS[s] and p.video == video:
			continue
		p.id = Cast.IDS[s]
		p.video = video
		p.full = Cast.layer(s) != null
		p.key = ""
		for v: VideoStreamPlayer in p.players:
			v.stop()
		var m: ShaderMaterial = p.mat
		_param(m, "flip", s == 1 and not p.full)
		m.set_shader_parameter("use_mask", p.full and s != 2)
		if not video:
			var tex: Texture2D = Cast.seat_art(s)
			_param(m, "keyed", false)
			_param(m, "t0", tex)
			_param(m, "blend", 0.0)
			var sz := tex.get_size()
			p.aspect = sz.x / sz.y
		else:
			# 先繼續顯示靜態圖,影片解出第一格後才換過去(避免中間空白一下)
			p.pending = true
			perform(s, "idle")


## 對手做動作(播對應影片);同一個動作正在播就不重來。回傳是否有這支影片。
func perform(s: int, key: String) -> bool:
	if s <= 0 or s > 3:
		return false
	var p: Dictionary = _people[s - 1]
	var stream := Cast.clip(s, key)
	if stream == null and key != "idle":
		return false
	if key == "win" and p.key == "zimo":
		return true
	if stream == null or p.key == key and key != "discard":
		return stream != null
	var m: ShaderMaterial = p.mat
	var nxt: int = 1 - p.cur if p.key != "" else p.cur
	var v: VideoStreamPlayer = p.players[nxt]
	v.stream = stream
	v.loop = key == "idle"
	v.play()
	if not p.pending:
		_param(m, "t%d" % nxt, v.get_video_texture())
		if p.key == "":
			p.blend = float(nxt)
			_param(m, "blend", p.blend)
	p.cur = nxt
	p.key = key
	return true


func _clip_done(s: int, i: int) -> void:
	var p: Dictionary = _people[s - 1]
	if p.cur == i and p.key != "idle":
		perform(s, "idle")


## 每格:影片交叉淡入;平面朝向鏡頭。
func _animate_people(delta: float) -> void:
	for s in range(1, 4):
		var p: Dictionary = _people[s - 1]
		var q: MeshInstance3D = p.quad
		if p.pending:
			var first: VideoStreamPlayer = p.players[p.cur]
			if first.is_playing() and first.stream_position > 0.08:
				p.pending = false
				_param(p.mat, "keyed", true)
				_param(p.mat, "t%d" % p.cur, first.get_video_texture())
				p.blend = float(p.cur)
				_param(p.mat, "blend", p.blend)
				p.aspect = VIDEO_ASPECT
		var target := float(p.cur)
		if p.blend != target and not p.pending:
			p.blend = move_toward(p.blend, target, delta / 0.22)
			_param(p.mat, "blend", p.blend)
			if p.blend == target:
				var old: VideoStreamPlayer = p.players[1 - p.cur]
				old.stop()
		# 有參考圖圖層就整張疊回去;沒有的話用坐姿圖,照參考圖對齊 FACE_AT:
		# 人畫在桌子後面(桌框擋住下半身,手不會穿過牌),左右兩家的前臂另外蓋在桌框上(next_pass)。
		var r := Rect2(0, 0, 1280, 720)
		var depth := PEOPLE_DEPTH
		if p.full:
			# 參考圖拆出來的全畫面圖層:原封不動疊回去;左右兩家在桌子圖層前面
			if s != 2:
				depth = FRONT_DEPTH
				(p.mat.next_pass as ShaderMaterial).set_shader_parameter("band", Vector4(2, 0, 0, 1))
		else:
			var f := Cast.face(s)
			var want: Vector3 = FACE_AT[s]
			var h: float = want.z / f.z
			r = Rect2(want.x - f.x * h * p.aspect, want.y - f.y * h, h * p.aspect, h)
			if s != 2:
				var raw: Vector3 = Cast.FACE[Cast.IDS[s]][0]
				(p.mat.next_pass as ShaderMaterial).set_shader_parameter("band", Vector4(raw.x - 0.12, raw.y - 0.05, raw.y + 0.035, 1.0))
		var k := 2 * depth * tan(deg_to_rad(FOV / 2)) / 720.0
		var c := r.get_center() - Vector2(640, 360)
		q.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(r.size.x * k, r.size.y * k, 1)), Vector3(c.x * k, -c.y * k, -depth))


## 出牌動作;回傳牌離手的秒數。
func act(s: int) -> float:
	if s <= 0 or s > 3:
		return 0.0
	perform(s, "discard")
	return 0.45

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
			var z := 1.05 + row * 0.36
			out["r%d_%d" % [s, i]] = [p.river[i], _at(s, Vector3((col - 2.5) * 0.28, _lay(rs), z), _flat(), rs), 0]
		var d: float = RACK[s]
		var shift: float = RACK_SHIFT[s]
		var fs := 0.62
		for i in p.flowers.size():
			var fpos := Vector3(1.15 + i * 0.2, _lay(fs), 1.9) if s == 0 else Vector3(0.95 + i * 0.225, _lay(fs), d - 0.42)
			out["f%d_%d" % [s, i]] = [p.flowers[i], _at(s, fpos, _flat(), fs), 0]
		var ms := 0.83 if s == 0 else 0.75
		var mw := ms * K * 1.02
		var n: int = p.hand.size()
		var melds_w: float = p.melds.size() * (3 * mw + 0.06)
		var x := 0.0
		if s == 0:
			# 你的手牌:大、微微後仰;副露接在同一排右邊(比例略小),整排置中
			var h := display_hand()
			var step: float = HSTEP
			var tilt := Basis(Vector3.RIGHT, HTILT)
			var mstep := MSCALE * K * 1.02
			var row_w := 0.0
			for m: Dictionary in p.melds:
				row_w += (3 if m.type in ["chow", "pon"] else 4) * mstep + 0.08
			var span: float = n * step + 0.18
			var total := span + (0.14 + row_w if row_w > 0 else 0.0)
			x = -total / 2 + step / 2
			var seen := {}
			for i in h.size():
				if i == h.size() - 1 and h.size() % 3 == 2:
					x += 0.18
				seen[h[i]] = seen.get(h[i], 0) + 1
				var up := 0.0
				if g.phase != Game.END and (i == hover or i == selected):
					up = 0.14
				var mark := 0
				if interactive and not g.can_discard(h[i]):
					mark = 2
				elif interactive and h[i] == suggested:
					mark = 1
				var pos := Vector3(x + HSHIFT, Tile.H * K * HSCALE * HSTRETCH / 2 * cos(HTILT) + 0.01, d) + tilt.y * up
				out["h0_%d_%d" % [h[i], seen[h[i]]]] = [h[i], _at(0, pos, tilt * Basis.from_scale(Vector3(1, HSTRETCH, 1)), HSCALE), mark]
				x += step
			x = -total / 2 + span + 0.14 + mstep / 2
			var back := tilt * Basis(Vector3.UP, PI)
			for mi in p.melds.size():
				var m: Dictionary = p.melds[mi]
				for i in (3 if m.type in ["chow", "pon"] else 4):
					var k: int = m.kind + (i if m.type == "chow" else 0)
					var basis := tilt
					if m.type == "akong" and (i == 0 or i == 3) and g.phase != Game.END:
						basis = back
					var pos := Vector3(x + HSHIFT, Tile.H * K * MSCALE / 2 * cos(HTILT) + 0.01, d + 0.04)
					out["m0_%d_%d" % [mi, i]] = [k, _at(0, pos, basis, MSCALE), 0]
					x += mstep
				x += 0.08
			continue
		else:
			var reveal := g.phase == Game.END
			var hs := 0.74 if s != 2 else 0.86
			var step := 0.257 if s != 2 else 0.299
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
		var at: Vector3 = SEATS[seat] + Vector3(0, 0.25, 0.35)
		from = Transform3D(Basis(Vector3.UP, seat * PI / 2) * _flat().scaled(Vector3.ONE * 0.86), at / K)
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
	_update_people()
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
	_animate_people(delta)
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
			var p: Dictionary = _people[s - 1]
			p.lit = lerpf(p.lit, 0.9 if active or lines.has(s) else 0.8, 1.0 - exp(-delta * 6))
			_param(p.mat, "lit", p.lit)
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
	draw_style_box(Art.card(Art.UI_GOLD if on else Color("142a1fd9"), Color("fbe4b8") if on else Color("8e7853b0"), 6), r)
	draw_string(f, r.position + Vector2(12, 23), WINDS[g.seat_of(s)], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink if on else Art.UI_GOLD)
	draw_string(f, r.position + Vector2(36, 23), Cast.NAMES[s], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
	var x := 36.0 + f.get_string_size(Cast.NAMES[s], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 6
	if s == g.dealer:
		draw_style_box(Art.box(Color("b3262c"), 4), Rect2(r.position + Vector2(x, 7), Vector2(20, 20)))
		draw_string(f, r.position + Vector2(x, 22), "莊", HORIZONTAL_ALIGNMENT_CENTER, 20, 12, Color.WHITE)
	draw_string(f, r.position + Vector2(0, 23), str(g.players[s].score), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 12, 16, ink)
	if s > 0:
		# 好感度:每 10 點一格
		var ratio: float = (int(Cast.affection.get(Cast.IDS[s], 0)) % 10) / 10.0
		var bar := Rect2(r.position + Vector2(12, r.size.y - 9), Vector2(r.size.x - 24, 3))
		draw_style_box(Art.box(Color(1, 1, 1, 0.15), 1), bar)
		if ratio > 0:
			draw_style_box(Art.box(Color("ff8fb0"), 1), Rect2(bar.position, Vector2(bar.size.x * ratio, 3)))


## 左上標誌與上方局況。
func _draw_header() -> void:
	var f := Art.ui_font()
	draw_style_box(Art.card(Color("0e1a14d9"), Color("8e7853"), 8), Rect2(16, 14, 40, 40))
	draw_string(Art.tile_font(), Vector2(16, 44), "雀", HORIZONTAL_ALIGNMENT_CENTER, 40, 24, Art.UI_GOLD)
	draw_string_outline(Art.tile_font(), Vector2(66, 36), "夜雀麻將", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.55))
	draw_string(Art.tile_font(), Vector2(66, 36), "夜雀麻將", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Art.UI_PAPER)
	draw_string_outline(f, Vector2(67, 54), "巷口熱炒店 · 台灣十六張", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.55))
	draw_string(f, Vector2(67, 54), "巷口熱炒店 · 台灣十六張", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Art.UI_DIM)
	var t := "%s%s局 · 餘 %d 張" % [WINDS[g.round_wind % 4], "一二三四"[(g.dealer - g.first_dealer + 4) % 4], g.tiles_left()]
	if g.streak > 0:
		t += " · 連莊 %d" % g.streak
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 32
	var r := Rect2(1048 - w, 16, w, 30)
	draw_style_box(Art.card(Color("142a1fd9"), Color("8e7853b0"), 6), r)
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
	var w := 36.0 + t.length() * 17
	var at: Vector2 = LINES_AT[s]
	var r := Rect2(at - Vector2(w / 2, 20), Vector2(w, 40))
	r.position.x = clampf(r.position.x, 48, 1268 - w)
	var sb: StyleBoxFlat = Art.box(Color("fffaf0"), 18).duplicate()
	sb.bg_color.a = 0.95 * a
	sb.shadow_color = Color(0, 0, 0, 0.35 * a)
	sb.shadow_size = 8
	draw_style_box(sb, r)
	var tx := r.position.x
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


## 人物材質的參數(有前臂那一遍的話一起設)。
func _param(m: ShaderMaterial, name: String, value: Variant) -> void:
	m.set_shader_parameter(name, value)
	if m.next_pass:
		(m.next_pass as ShaderMaterial).set_shader_parameter(name, value)


## 3D 牌桌(沒有參考圖桌子圖層時用):綠呢桌面、木框。
func _build_table() -> void:
	var felt := _mat(load("res://art/tw/felt.webp"), Color("e0adf5"), 0.95, Vector3(4, 4, 4))
	var wood := _mat(load("res://art/tw/wood.webp"), Color("8a5440"), 0.4, Vector3(2.2, 0.6, 1))
	var dark := _mat(load("res://art/tw/wood.webp"), Color("6e3f24"), 0.5, Vector3(2.2, 0.6, 1))
	_box(Vector3(HALF * 2, 0.06, HALF * 2), Vector3(0, -0.03, 0), felt)
	for s in 4:
		var b := Basis(Vector3.UP, s * PI / 2)
		var rail := _box(Vector3(HALF * 2 + 0.56, 0.26, 0.28), b * Vector3(0, 0.07, HALF + 0.14), wood)
		rail.basis = b
		var apron := _box(Vector3(HALF * 2 + 0.6, 0.7, 0.3), b * Vector3(0, -0.4, HALF + 0.15), dark)
		apron.basis = b
	_box(Vector3(HALF * 2 + 0.2, 0.6, HALF * 2 + 0.2), Vector3(0, -0.36, 0), dark)


## 已去背的全畫面圖層(參考圖拆出來的桌子)。
func _layer_mat(tex: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled;
uniform sampler2D t : source_color, filter_linear_mipmap;
void fragment() { vec4 c = texture(t, UV); ALBEDO = c.rgb; ALPHA = c.a; }"
	m.set_shader_parameter("t", tex)
	return m
