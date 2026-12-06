extends SceneTree
## 反推鏡頭:讓牌桌在 1280x720 畫面上的位置對上定稿參考圖的桌面(綠呢四邊)。
## godot --headless --path . -s res://tests/fit_cam.gd

const HALF := 3.7

func proj(v: Array, p: Vector3) -> Vector2:
	var eye := Vector3(v[5], v[0], v[1])
	var aim := Vector3(v[6], v[2], v[3])
	var t := Transform3D.IDENTITY.looking_at(aim - eye, Vector3.UP)
	t.origin = eye
	var c := t.affine_inverse() * p
	var f := 360.0 / tan(deg_to_rad(v[4] / 2))
	return Vector2(640 + f * c.x / -c.z, 360 - f * c.y / -c.z)

func line_dist(a: Vector2, b: Vector2, p: Vector2) -> float:
	return abs((p - a).cross((b - a).normalized()))

func err(v: Array) -> float:
	var fl := proj(v, Vector3(-HALF, 0, -HALF))
	var fr := proj(v, Vector3(HALF, 0, -HALF))
	var nl := proj(v, Vector3(-HALF, 0, HALF))
	var nr := proj(v, Vector3(HALF, 0, HALF))
	var e := (fl - Vector2(369, 358)).length_squared() + (fr - Vector2(880, 358)).length_squared()
	for p in [Vector2(337, 383), Vector2(262, 442)]:
		e += pow(line_dist(fl, nl, p), 2)
	for p in [Vector2(908, 379), Vector2(1025, 467)]:
		e += pow(line_dist(fr, nr, p), 2)
	# 手牌那排(z=3.05、牌中心高約 0.22)在畫面 y≈648
	e += pow(proj(v, Vector3(0, 0.22, 3.05)).y - 648, 2)
	return e

func _init() -> void:
	var best := [2.59, 6.38, 0.9, -0.61, 57.4, 0.0, 0.0]
	var be := err(best)
	var steps := [0.5, 0.5, 0.5, 0.5, 4.0, 0.3, 0.3]
	for it in 20000:
		var i := it % 7
		for sgn in [-1.0, 1.0]:
			var v := best.duplicate()
			v[i] += sgn * steps[i]
			if v[4] < 15 or v[4] > 90 or v[0] < 0.5:
				continue
			var e := err(v)
			if e < be:
				be = e
				best = v
		if i == 6:
			for j in 7:
				steps[j] *= 0.995
	print("best ", best, " err ", be)
	for p in [Vector3(-HALF, 0, -HALF), Vector3(HALF, 0, -HALF), Vector3(-HALF, 0, HALF), Vector3(HALF, 0, HALF)]:
		print(p, " -> ", proj(best, p))
	quit()
