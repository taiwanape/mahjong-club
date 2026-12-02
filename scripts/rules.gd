extends RefCounted
## 牌的編碼與純規則運算。
## 0-8 萬、9-17 筒、18-26 條、27-30 東南西北、31-33 中發白、34-41 花牌。

const NUM := "一二三四五六七八九"
const HONORS := "東南西北中發白"
const FLOWERS := "春夏秋冬梅蘭竹菊"
const POW5: Array[int] = [1, 5, 25, 125, 625, 3125, 15625, 78125, 390625]

static var _memo := {}


static func tile_name(k: int) -> String:
	if k < 27:
		return NUM[k % 9] + "萬筒條"[k / 9]
	if k < 34:
		return HONORS[k - 27]
	return FLOWERS[k - 34]


static func to_counts(hand: Array) -> Array:
	var c := []
	c.resize(34)
	c.fill(0)
	for k: int in hand:
		c[k] += 1
	return c


## 五組面子加一對眼;need 為手牌中還需要的面子數。
static func is_win(counts: Array, need: int) -> bool:
	return is_ligu(counts, need) or has_standard(counts, need)


static func has_standard(counts: Array, need: int) -> bool:
	var c := counts.duplicate()
	for k in 34:
		if c[k] >= 2:
			c[k] -= 2
			var ok := _all_melds(c, 0, need)
			c[k] += 2
			if ok:
				return true
	return false


static func _all_melds(c: Array, i: int, need: int) -> bool:
	while i < 34 and c[i] == 0:
		i += 1
	if i == 34:
		return need == 0
	if need == 0:
		return false
	if c[i] >= 3:
		c[i] -= 3
		var ok := _all_melds(c, i, need - 1)
		c[i] += 3
		if ok:
			return true
	if can_start_run(i) and c[i + 1] > 0 and c[i + 2] > 0:
		for d in 3:
			c[i + d] -= 1
		var ok2 := _all_melds(c, i, need - 1)
		for d in 3:
			c[i + d] += 1
		if ok2:
			return true
	return false


## 嚦咕嚦咕:七對加一刻子,門前無任何面子。
static func is_ligu(counts: Array, need: int) -> bool:
	if need != 5:
		return false
	var triples := 0
	var total := 0
	for n: int in counts:
		total += n
		if n == 3:
			triples += 1
		elif n % 2 == 1:
			return false
	return triples == 1 and total == 17


static func can_start_run(k: int) -> bool:
	return k < 27 and k % 9 <= 6


## 所有拆法:[{pair, sets:[{type:"chow"/"pon", kind}]}]
static func decompose(counts: Array, need: int) -> Array:
	var out := []
	var c := counts.duplicate()
	for k in 34:
		if c[k] >= 2:
			c[k] -= 2
			_decomp(c, 0, need, k, [], out)
			c[k] += 2
	return out


static func _decomp(c: Array, i: int, need: int, pair: int, sets: Array, out: Array) -> void:
	while i < 34 and c[i] == 0:
		i += 1
	if i == 34:
		if need == 0:
			out.append({"pair": pair, "sets": sets.duplicate()})
		return
	if need == 0:
		return
	if c[i] >= 3:
		c[i] -= 3
		sets.append({"type": "pon", "kind": i})
		_decomp(c, i, need - 1, pair, sets, out)
		sets.pop_back()
		c[i] += 3
	if can_start_run(i) and c[i + 1] > 0 and c[i + 2] > 0:
		for d in 3:
			c[i + d] -= 1
		sets.append({"type": "chow", "kind": i})
		_decomp(c, i, need - 1, pair, sets, out)
		sets.pop_back()
		for d in 3:
			c[i + d] += 1


## 聽哪些牌(手上已握滿四張的不算)。
static func waits(counts: Array, need: int) -> Array:
	var out := []
	var c := counts.duplicate()
	for k in 34:
		if c[k] >= 4:
			continue
		c[k] += 1
		if is_win(c, need):
			out.append(k)
		c[k] -= 1
	return out


# ---------------------------------------------------------------- 向聽數

## 一般型向聽數;-1 表示胡牌、0 表示聽牌。
static func shanten(counts: Array, need: int) -> int:
	if _memo.size() > 200000:
		_memo.clear()
	var acc: Array = _suit_table(_key(counts, 0))
	for s in [9, 18]:
		acc = _merge(acc, _suit_table(_key(counts, s)))
	acc = _merge(acc, _honor_table(counts))
	var best := 99
	for m in mini(need, 5) + 1:
		for p in 2:
			var t: int = acc[m * 2 + p]
			if t >= 0:
				best = mini(best, 2 * (need - m) - mini(t, need - m) - p)
	return best


static func _key(c: Array, from: int) -> int:
	var key := 0
	for i in 9:
		key += c[from + i] * POW5[i]
	return key


static func _blank() -> Array:
	return [-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]


static func _merge(a: Array, b: Array) -> Array:
	var out := _blank()
	for i in 12:
		if a[i] < 0:
			continue
		for j in 12:
			if b[j] < 0 or (i & 1) + (j & 1) > 1:
				continue
			var idx := i + j
			if idx < 12 and a[i] + b[j] > out[idx]:
				out[idx] = a[i] + b[j]
	return out


## table[面子*2+眼] = 最多搭子數。
static func _suit_table(key: int) -> Array:
	if _memo.has(key):
		return _memo[key]
	var out := _blank()
	if key == 0:
		out[0] = 0
		_memo[key] = out
		return out
	var c := []
	var k := key
	for n in 9:
		c.append(k % 5)
		k /= 5
	var i := 0
	while c[i] == 0:
		i += 1
	var p: int = POW5[i]
	_absorb(out, _suit_table(key - p), 0, 0)
	if c[i] >= 2:
		_absorb(out, _suit_table(key - 2 * p), 1, 0)
		_absorb(out, _suit_table(key - 2 * p), 0, 1)
	if c[i] >= 3:
		_absorb(out, _suit_table(key - 3 * p), 2, 0)
	if i <= 7 and c[i + 1] > 0:
		_absorb(out, _suit_table(key - p - POW5[i + 1]), 0, 1)
	if i <= 6 and c[i + 2] > 0:
		_absorb(out, _suit_table(key - p - POW5[i + 2]), 0, 1)
		if c[i + 1] > 0:
			_absorb(out, _suit_table(key - p - POW5[i + 1] - POW5[i + 2]), 2, 0)
	_memo[key] = out
	return out


static func _absorb(out: Array, sub: Array, shift: int, taatsu: int) -> void:
	for j in 12 - shift:
		if sub[j] < 0 or (shift == 1 and (j & 1) == 1):
			continue
		if sub[j] + taatsu > out[j + shift]:
			out[j + shift] = sub[j] + taatsu


static func _honor_table(c: Array) -> Array:
	var out := _blank()
	out[0] = 0
	for k in range(27, 34):
		if c[k] < 2:
			continue
		var one := _blank()
		one[0] = 1
		one[1] = 0
		if c[k] >= 3:
			one[2] = 0
		out = _merge(out, one)
	return out
