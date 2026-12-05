extends RefCounted
## 3D 圓角麻將牌:網格、牌面圖集與材質。本地座標 +Z 為牌面、+Y 為牌頂。

const Art := preload("res://scripts/tile_art.gd")
const W := 1.0
const H := 1.32
const D := 0.8
const R := 0.11
const CELL := Vector2(300, 380)

const SHADER := "
shader_type spatial;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D back : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 glow : source_color = vec3(0.0);
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	vec2 cell = floor(COLOR.rg * 255.0 + 0.5);
	vec2 uv = vec2(lp.x / 1.0 + 0.5, 0.5 - lp.y / 1.32);
	vec3 face = texture(atlas, (cell + clamp(uv, 0.02, 0.98)) / vec2(8.0, 6.0)).rgb;
	vec2 au = (cell + clamp(uv, 0.02, 0.98)) / vec2(8.0, 6.0);
	float l0 = dot(textureLod(atlas, au, 1.0).rgb, vec3(0.33));
	float l1 = dot(textureLod(atlas, au - vec2(0.0011, 0.0013), 1.0).rgb, vec3(0.33));
	face += (l0 - l1) * 0.35;
	// 概念圖是傳統綠紅配色:藍色的筒、條改成深綠
	float bl = smoothstep(0.04, 0.18, face.b - max(face.r, face.g));
	face = mix(face, vec3(face.r * 0.55, face.b * 0.62, face.g * 0.55), bl);
	float jade = smoothstep(-0.07, -0.09, lp.z);
	vec3 col = mix(vec3(0.50, 0.49, 0.46), vec3(0.20, 0.42, 0.14), jade);
	float on_face = smoothstep(0.6, 0.95, ln.z) * COLOR.b;
	col = mix(col, face * vec3(0.50, 0.51, 0.53), on_face);
	float on_back = smoothstep(0.8, 0.97, -ln.z);
	ALBEDO = col * tint;
	EMISSION = glow * (0.5 + 0.5 * on_face);
	ROUGHNESS = mix(0.5, 0.35, jade);
	SPECULAR = 0.3;
}
"

static var _meshes := {}
static var _mats := []


## 0 一般、1 高亮、2 變暗
static func material(mark: int) -> ShaderMaterial:
	if _mats.is_empty():
		var sh := Shader.new()
		sh.code = SHADER
		for e: Array in [[Color.WHITE, Color.BLACK], [Color("fff0c0"), Color("7a4e10")], [Color("5c5a66"), Color.BLACK]]:
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("back", load("res://art/back.webp"))
			m.set_shader_parameter("tint", e[0])
			m.set_shader_parameter("glow", e[1])
			_mats.append(m)
	return _mats[mark]


## 在 host 底下畫出圖集,完成後套進材質。
static func build_atlas(host: Node) -> void:
	material(0)
	if _mats[0].get_shader_parameter("atlas") != null:
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(CELL * Vector2(8, 6))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var p := AtlasPainter.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	vp.add_child(p)
	host.add_child(vp)
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("atlas", tex)
	vp.queue_free()


static func mesh(kind: int) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color8(kind % 8, kind / 8, 255) if kind >= 0 else Color8(0, 0, 0)
	var half := Vector3(W, H, D) / 2
	for axis in 3:
		for sgn: float in [-1.0, 1.0]:
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			var gu := _grid(half[u])
			var gv := _grid(half[v])
			for i in gu.size() - 1:
				for j in gv.size() - 1:
					var quad := []
					for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
						var pt := Vector3.ZERO
						pt[axis] = half[axis] * sgn
						pt[u] = gu[i + c.x]
						pt[v] = gv[j + c.y]
						quad.append(pt)
					# Godot 以順時針為正面
					var order := [0, 2, 1, 0, 3, 2] if sgn > 0 else [0, 1, 2, 0, 2, 3]
					for k: int in order:
						var pt: Vector3 = quad[k]
						var inner := pt.clamp(-half + Vector3.ONE * R, half - Vector3.ONE * R)
						var n := (pt - inner).normalized()
						st.set_color(col)
						st.set_normal(n)
						st.add_vertex(inner + n * R)
	_meshes[kind] = st.commit()
	return _meshes[kind]


static func _grid(h: float) -> Array:
	return [-h, -h + R * 0.35, -h + R, h - R, h - R * 0.35, h]


class AtlasPainter extends Control:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, CELL * Vector2(8, 6)), Color("f7f1e0"))
		for k in 42:
			var at := Vector2(k % 8, k / 8) * CELL
			# 牌面 60x76 置中放大
			Art.face_only(self, Transform2D(0, Vector2(4.7, 4.7), 0, at + (CELL - Vector2(60, 76) * 4.7) / 2), k)
