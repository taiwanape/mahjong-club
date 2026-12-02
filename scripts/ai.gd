extends RefCounted
## 電腦玩家:以向聽數與進張數決策,並依局勢兼顧防守。只使用該玩家看得到的資訊。

const Rules := preload("res://scripts/rules.gd")

## 0 = 輕鬆、1 = 標準
var level := 1


## 各種牌尚未被 p 看見的張數。
static func unseen(g: RefCounted, p: int) -> Array:
	var left := []
	left.resize(34)
	left.fill(4)
	for k: int in g.players[p].hand:
		left[k] -= 1
	for q in 4:
		for k: int in g.players[q].river:
			left[k] -= 1
		for m: Dictionary in g.players[q].melds:
			if q != p and m.type == "akong":
				continue
			if m.type == "chow":
				for d in 3:
					left[m.kind + d] -= 1
			else:
				left[m.kind] -= 3 if m.type == "pon" else 4
	for k in 34:
		left[k] = maxi(0, left[k])
	return left


func choose_discard(g: RefCounted, p: int) -> int:
	var need: int = g.need(p)
	var c := Rules.to_counts(g.players[p].hand)
	var left := unseen(g, p)
	var cands := []
	var best_sh := 99
	for k in 34:
		if c[k] == 0 or not g.can_discard(k):
			continue
		c[k] -= 1
		var sh := Rules.shanten(c, need)
		c[k] += 1
		cands.append([k, sh])
		best_sh = mini(best_sh, sh)
	var defend := _threat(g, p)
	var best_k := -1
	var best_v := -INF
	for e: Array in cands:
		var k: int = e[0]
		var v: float = -120.0 * (e[1] - best_sh)
		if e[1] == best_sh:
			c[k] -= 1
			for d in 34:
				if left[d] == 0:
					continue
				c[d] += 1
				if Rules.shanten(c, need) < e[1]:
					v += left[d] * 2.0
				c[d] -= 1
			c[k] += 1
		v -= _keep_value(g, p, k, c, left)
		if level > 0 and best_sh > 0:
			v -= _danger(g, p, k, left) * defend * (1.0 + best_sh * 0.6)
		if level == 0:
			v += g.rng.randf_range(0, 14)
		if v > best_v:
			best_v = v
			best_k = k
	return best_k


func _keep_value(g: RefCounted, p: int, k: int, c: Array, left: Array) -> float:
	if k >= 27:
		if c[k] == 1:
			return 0.4 * left[k] if _valued(g, p, k) else 0.0
		return 6.0 if _valued(g, p, k) else 2.0
	var r := k % 9
	return mini(r, 8 - r) * 0.5 + 0.6


func _valued(g: RefCounted, p: int, k: int) -> bool:
	return k >= 31 or k == 27 + g.round_wind % 4 or k == 27 + g.seat_of(p)


## 對手威脅程度 0~1。
func _threat(g: RefCounted, p: int) -> float:
	var t := 0.0
	for q in 4:
		if q != p:
			t = maxf(t, g.players[q].melds.size() * 0.22)
	if g.tiles_left() < 24:
		t += 0.35
	return minf(t, 1.0)


func _danger(g: RefCounted, p: int, k: int, left: Array) -> float:
	var d := 0.0
	for q in 4:
		if q == p or g.players[q].discarded.has(k):
			continue
		if k >= 27:
			d += left[k] * 2.5
		else:
			var r := k % 9
			d += 5.0 + mini(mini(r, 8 - r), 3) * 1.5
	return d


func choose_turn(g: RefCounted, p: int) -> Dictionary:
	if g.can_self_win():
		return {"a": "win"}
	var need: int = g.need(p)
	var c := Rules.to_counts(g.players[p].hand)
	var opts: Array = g.kong_options()
	if not opts.is_empty():
		# 以「打掉一張後的最佳向聽」為基準,槓了不變差才槓。
		var base := _after(c, need)
		for o: Dictionary in opts:
			var c2 := c.duplicate()
			c2[o.kind] -= 4 if o.type == "akong" else 1
			if Rules.shanten(c2, need - 1 if o.type == "akong" else need) <= base:
				return {"a": "kong", "opt": o}
	return {"a": "discard", "kind": choose_discard(g, p)}


func choose_claim(g: RefCounted, p: int, o: Dictionary) -> Dictionary:
	if o.win:
		return {"a": "win"}
	var need: int = g.need(p)
	var k: int = g.claim_tile
	var c := Rules.to_counts(g.players[p].hand)
	var base := Rules.shanten(c, need)
	if o.kong:
		var c1 := c.duplicate()
		c1[k] -= 3
		if Rules.shanten(c1, need - 1) <= base:
			return {"a": "kong"}
	var best := {"a": "pass"}
	var best_sh := base
	if o.pon:
		var c2 := c.duplicate()
		c2[k] -= 2
		var sh := _after(c2, need - 1)
		if sh < best_sh or (_valued(g, p, k) and sh <= best_sh):
			best_sh = sh
			best = {"a": "pon"}
	for low: int in o.chow:
		var c3 := c.duplicate()
		for d in 3:
			if low + d != k:
				c3[low + d] -= 1
		var sh3 := _after(c3, need - 1, k)
		if sh3 < best_sh:
			best_sh = sh3
			best = {"a": "chow", "low": low}
	return best


## 打掉最佳一張後的向聽數。
func _after(c: Array, need: int, banned := -1) -> int:
	var best := 99
	for k in 34:
		if c[k] > 0 and k != banned:
			c[k] -= 1
			best = mini(best, Rules.shanten(c, need))
			c[k] += 1
	return best
