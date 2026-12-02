extends RefCounted
## 台數計算。莊家/連莊台依付款對象另計,見 game.gd。

const Rules := preload("res://scripts/rules.gd")


## ctx: counts(含胡的牌), melds, win_kind, self_draw, flowers, seat, round,
##      rob, kong_draw, last, heaven, earth
## 回傳 [[名稱, 台數], ...]
static func score(ctx: Dictionary) -> Array:
	var need: int = 5 - ctx.melds.size()
	var best := []
	var best_total := -1
	for d: Dictionary in Rules.decompose(ctx.counts, need):
		# 胡的那張牌可能屬於不同的組合,取台數最高者。
		var places := []
		if d.pair == ctx.win_kind:
			places.append(-1)
		for i in d.sets.size():
			var s: Dictionary = d.sets[i]
			if s.type == "pon":
				if s.kind == ctx.win_kind:
					places.append(i)
			elif ctx.win_kind >= s.kind and ctx.win_kind <= s.kind + 2:
				places.append(i)
		for place: int in places:
			var t := _score_one(ctx, d, place)
			if total(t) > best_total:
				best_total = total(t)
				best = t
	if Rules.is_ligu(ctx.counts, need):
		var t := _common(ctx, true)
		t.append(["嚦咕嚦咕", 8])
		_suits(ctx, t)
		if total(t) > best_total:
			best_total = total(t)
			best = t
	if best_total < 0 and ctx.flowers.size() == 8:
		return [["八仙過海", 8]]
	return best


static func total(list: Array) -> int:
	var n := 0
	for e: Array in list:
		n += e[1]
	return n


static func _common(ctx: Dictionary, special := false) -> Array:
	var t := []
	var concealed := true
	for m: Dictionary in ctx.melds:
		if m.type != "akong":
			concealed = false
	if ctx.heaven:
		t.append(["天胡", 24])
	elif ctx.earth:
		t.append(["地胡", 16])
	else:
		if concealed and not special:
			t.append(["門清", 1])
		if ctx.self_draw:
			t.append(["自摸", 1])
			if concealed:
				t.append(["不求人", 1])
	if ctx.rob:
		t.append(["搶槓", 1])
	if ctx.kong_draw:
		t.append(["槓上開花", 1])
	if ctx.last:
		t.append(["海底撈月" if ctx.self_draw else "河底撈魚", 1])
	_flowers(ctx, t)
	return t


static func _flowers(ctx: Dictionary, t: Array) -> void:
	if ctx.flowers.size() == 8:
		t.append(["八仙過海", 8])
		return
	for base: int in [34, 38]:
		var full := true
		for i in 4:
			if not ctx.flowers.has(base + i):
				full = false
		if full:
			t.append(["花槓", 2])
		elif ctx.flowers.has(base + ctx.seat):
			t.append(["正花 " + Rules.tile_name(base + ctx.seat), 1])


static func _suits(ctx: Dictionary, t: Array) -> void:
	var suits := {}
	var honor := false
	var kinds := []
	for k in 34:
		if ctx.counts[k] > 0:
			kinds.append(k)
	for m: Dictionary in ctx.melds:
		kinds.append(m.kind)
	for k: int in kinds:
		if k >= 27:
			honor = true
		else:
			suits[k / 9] = true
	if suits.is_empty():
		t.append(["字一色", 16])
	elif suits.size() == 1:
		t.append(["混一色", 4] if honor else ["清一色", 8])


static func _score_one(ctx: Dictionary, d: Dictionary, place: int) -> Array:
	var t := _common(ctx)
	var trip := []  # 所有刻子(含槓)
	var runs := 0
	var hidden := 0
	var open := 0
	for m: Dictionary in ctx.melds:
		if m.type == "chow":
			runs += 1
		else:
			trip.append(m.kind)
		if m.type == "akong":
			hidden += 1
		else:
			open += 1
	for i in d.sets.size():
		var s: Dictionary = d.sets[i]
		if s.type == "chow":
			runs += 1
		else:
			trip.append(s.kind)
			if ctx.self_draw or i != place:
				hidden += 1

	# 聽牌型
	var before: Array = ctx.counts.duplicate()
	before[ctx.win_kind] -= 1
	var wait_count: int = Rules.waits(before, 5 - ctx.melds.size()).size()
	if open == 5 and not ctx.self_draw:
		t.append(["全求人", 2])
	elif wait_count == 1 and not ctx.heaven:
		t.append(["獨聽", 1])
	if runs == 5 and d.pair < 27 and not ctx.self_draw and ctx.flowers.is_empty() \
			and place >= 0 and wait_count > 1:
		var low: int = d.sets[place].kind
		var two_sided: bool = (ctx.win_kind == low and low % 9 != 6) \
				or (ctx.win_kind == low + 2 and low % 9 != 0)
		if two_sided:
			t.append(["平胡", 2])

	# 三元 / 四喜 / 風牌
	var dragons := 0
	var winds := 0
	for k: int in trip:
		if k >= 31:
			dragons += 1
		elif k >= 27:
			winds += 1
	if dragons == 3:
		t.append(["大三元", 8])
	elif dragons == 2 and d.pair >= 31:
		t.append(["小三元", 4])
	else:
		for k: int in trip:
			if k >= 31:
				t.append(["三元牌 " + Rules.tile_name(k), 1])
	if winds == 4:
		t.append(["大四喜", 16])
	elif winds == 3 and d.pair >= 27 and d.pair <= 30:
		t.append(["小四喜", 8])
	else:
		if trip.has(27 + ctx.round):
			t.append(["圈風 " + Rules.tile_name(27 + ctx.round), 1])
		if trip.has(27 + ctx.seat):
			t.append(["門風 " + Rules.tile_name(27 + ctx.seat), 1])

	if hidden == 5:
		t.append(["五暗刻", 8])
	elif hidden == 4:
		t.append(["四暗刻", 5])
	elif hidden == 3:
		t.append(["三暗刻", 2])
	var n := t.size()
	_suits(ctx, t)
	var all_honor: bool = t.size() > n and t[-1][0] == "字一色"
	if runs == 0 and not all_honor:
		t.append(["碰碰胡", 4])
	return t
