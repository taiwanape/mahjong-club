extends RefCounted
## 牌局引擎(無介面、完全同步),由 main.gd 或測試推動。

const Rules := preload("res://scripts/rules.gd")
const Scorer := preload("res://scripts/scorer.gd")

enum { DRAW, TURN, CLAIM, END }

const DEAD_WALL := 16
const BASE := 100
const PER_TAI := 20
const START_SCORE := 2000

var rng := RandomNumberGenerator.new()
var players := []
var wall := []
var phase := END
var current := 0
var dealer := 0
var first_dealer := 0
var streak := 0
var round_wind := 0
var max_rounds := 1
var game_over := false

var drawn := -1          # 目前玩家剛摸的牌
var kong_draw := false   # 這張是槓後補牌
var claim_tile := -1
var claim_from := -1
var rob := false         # CLAIM 階段是否為搶槓
var forbidden := -1      # 吃牌後不可打出的同張牌
var calls := 0           # 本局吃碰槓次數(判斷天地胡)
var result := {}


func new_game(rounds: int, rng_seed := -1) -> void:
	if rng_seed >= 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	max_rounds = rounds
	round_wind = 0
	streak = 0
	game_over = false
	first_dealer = rng.randi_range(0, 3)
	dealer = first_dealer
	players = []
	for i in 4:
		players.append({"score": START_SCORE})
	start_hand()


func start_hand() -> void:
	wall = []
	for k in 34:
		for n in 4:
			wall.append(k)
	for k in range(34, 42):
		wall.append(k)
	for i in range(wall.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: int = wall[i]
		wall[i] = wall[j]
		wall[j] = tmp
	for p: Dictionary in players:
		p.hand = []
		p.melds = []
		p.flowers = []
		p.river = []
		p.discarded = []
		p.passed_win = false
	for r in 4:
		for s in 4:
			for n in 4:
				players[(dealer + s) % 4].hand.append(wall.pop_back())
	for s in 4:
		var p: Dictionary = players[(dealer + s) % 4]
		for i in 16:
			while p.hand[i] >= 34:
				p.flowers.append(p.hand[i])
				p.hand[i] = wall.pop_front()
		p.hand.sort()
		p.flowers.sort()
	current = dealer
	drawn = -1
	kong_draw = false
	claim_tile = -1
	claim_from = -1
	rob = false
	forbidden = -1
	calls = 0
	result = {}
	phase = DRAW


func seat_of(p: int) -> int:
	return (p - dealer + 4) % 4


func tiles_left() -> int:
	return maxi(0, wall.size() - DEAD_WALL)


func need(p: int) -> int:
	return 5 - players[p].melds.size()


func draw_tile() -> void:
	assert(phase == DRAW)
	var p: Dictionary = players[current]
	p.passed_win = false
	forbidden = -1
	claim_tile = -1
	rob = false
	var from_tail := kong_draw
	while true:
		if tiles_left() == 0:
			drawn = -1
			result = {"type": "draw", "delta": [0, 0, 0, 0], "tai": [], "total": 0}
			phase = END
			return
		var k: int = wall.pop_front() if from_tail else wall.pop_back()
		if k < 34:
			drawn = k
			p.hand.append(k)
			p.hand.sort()
			phase = TURN
			return
		p.flowers.append(k)
		p.flowers.sort()
		from_tail = true


# ------------------------------------------------------------ 自己的回合

func can_self_win() -> bool:
	if phase != TURN or drawn < 0:
		return false
	var p: Dictionary = players[current]
	return p.flowers.size() == 8 or Rules.is_win(Rules.to_counts(p.hand), need(current))


## [{type:"akong"/"addkong", kind}]
func kong_options() -> Array:
	var out := []
	if phase != TURN or drawn < 0 or tiles_left() == 0:
		return out
	var p: Dictionary = players[current]
	var c := Rules.to_counts(p.hand)
	for k in 34:
		if c[k] == 4:
			out.append({"type": "akong", "kind": k})
	for m: Dictionary in p.melds:
		if m.type == "pon" and c[m.kind] > 0:
			out.append({"type": "addkong", "kind": m.kind})
	return out


func can_discard(kind: int) -> bool:
	var hand: Array = players[current].hand
	if phase != TURN or not hand.has(kind):
		return false
	return kind != forbidden or hand.count(forbidden) == hand.size()


func discard(kind: int) -> void:
	assert(can_discard(kind))
	var p: Dictionary = players[current]
	p.hand.erase(kind)
	p.river.append(kind)
	p.discarded.append(kind)
	drawn = -1
	kong_draw = false
	forbidden = -1
	claim_tile = kind
	claim_from = current
	rob = false
	phase = CLAIM


func self_win() -> void:
	assert(can_self_win())
	_finish(current, -1, drawn)


func self_kong(opt: Dictionary) -> void:
	var p: Dictionary = players[current]
	var k: int = opt.kind
	if opt.type == "akong":
		for i in 4:
			p.hand.erase(k)
		p.melds.append({"type": "akong", "kind": k, "from": current})
		calls += 1
		_after_kong()
	else:
		p.hand.erase(k)
		drawn = -1
		claim_tile = k
		claim_from = current
		rob = true
		phase = CLAIM


func _after_kong() -> void:
	drawn = -1
	kong_draw = true
	phase = DRAW


# ------------------------------------------------------------ 別人的牌

func can_ron(p: int) -> bool:
	if players[p].passed_win:
		return false
	var c := Rules.to_counts(players[p].hand)
	c[claim_tile] += 1
	return Rules.is_win(c, need(p))


## {win, pon, kong, chow:[最小牌...]};沒有可做的事時回傳空字典。
func claim_options(p: int) -> Dictionary:
	if phase != CLAIM or p == claim_from:
		return {}
	var o := {"win": can_ron(p), "pon": false, "kong": false, "chow": []}
	if not rob and tiles_left() > 0:
		var c := Rules.to_counts(players[p].hand)
		var k := claim_tile
		o.pon = c[k] >= 2
		o.kong = c[k] >= 3
		if p == (claim_from + 1) % 4 and k < 27:
			for low in range(k - 2, k + 1):
				if low < 0 or low / 9 != k / 9 or not Rules.can_start_run(low):
					continue
				var ok := true
				for d in 3:
					if low + d != k and c[low + d] == 0:
						ok = false
				if ok:
					o.chow.append(low)
	if not (o.win or o.pon or o.kong or o.chow.size() > 0):
		return {}
	return o


## choices: {玩家: {a:"win"/"pon"/"kong"/"chow"/"pass", low}}。
## 優先序:胡(截胡,下家優先)> 碰槓 > 吃。回傳 {player, a}。
func resolve_claims(choices: Dictionary) -> Dictionary:
	assert(phase == CLAIM)
	for p in 4:
		var o := claim_options(p)
		if not o.is_empty() and o.win and _choice(choices, p) != "win":
			players[p].passed_win = true
	for group: Array in [["win"], ["pon", "kong"], ["chow"]]:
		for i in range(1, 4):
			var p := (claim_from + i) % 4
			var a := _choice(choices, p)
			if a in group:
				_apply_claim(p, choices[p])
				return {"player": p, "a": a}
	if rob:
		_complete_added_kong()
		return {"player": claim_from, "a": "addkong"}
	current = (claim_from + 1) % 4
	kong_draw = false
	phase = DRAW
	return {"player": -1, "a": "pass"}


func _choice(choices: Dictionary, p: int) -> String:
	return choices[p].a if choices.has(p) else "pass"


func _complete_added_kong() -> void:
	for m: Dictionary in players[claim_from].melds:
		if m.type == "pon" and m.kind == claim_tile:
			m.type = "addkong"
	calls += 1
	rob = false
	_after_kong()


func _apply_claim(p: int, c: Dictionary) -> void:
	var k := claim_tile
	if c.a == "win":
		_finish(p, claim_from, k)
		return
	var pl: Dictionary = players[p]
	players[claim_from].river.pop_back()
	calls += 1
	current = p
	drawn = -1
	match c.a:
		"pon":
			for i in 2:
				pl.hand.erase(k)
			pl.melds.append({"type": "pon", "kind": k, "from": claim_from})
			phase = TURN
		"kong":
			for i in 3:
				pl.hand.erase(k)
			pl.melds.append({"type": "kong", "kind": k, "from": claim_from})
			_after_kong()
		"chow":
			for d in 3:
				if c.low + d != k:
					pl.hand.erase(c.low + d)
			pl.melds.append({"type": "chow", "kind": c.low, "from": claim_from, "tile": k})
			forbidden = k
			phase = TURN
	claim_tile = -1


# ------------------------------------------------------------ 結算

func _finish(winner: int, loser: int, kind: int) -> void:
	var p: Dictionary = players[winner]
	var is_self := loser < 0
	var counts := Rules.to_counts(p.hand)
	if not is_self:
		counts[kind] += 1
	var first: bool = is_self and calls == 0 and p.discarded.is_empty()
	var tai := Scorer.score({
		"counts": counts, "melds": p.melds, "win_kind": kind, "self_draw": is_self,
		"flowers": p.flowers, "seat": seat_of(winner), "round": round_wind % 4,
		"rob": rob and not is_self, "kong_draw": is_self and kong_draw,
		"last": tiles_left() == 0,
		"heaven": first and winner == dealer, "earth": first and winner != dealer,
	})
	var total := Scorer.total(tai)
	var delta := [0, 0, 0, 0]
	var extra := 1 + streak * 2
	for q in 4:
		if q == winner or (not is_self and q != loser):
			continue
		var n := total
		if q == dealer or winner == dealer:
			n += extra
		var pay := BASE + PER_TAI * n
		delta[q] -= pay
		delta[winner] += pay
	for q in 4:
		players[q].score += delta[q]
	if not is_self:
		if not rob:
			players[loser].river.pop_back()
		p.hand.append(kind)
		p.hand.sort()
	var note := ""
	if winner == dealer or is_self or loser == dealer:
		note = "莊家" if streak == 0 else "莊家連%d拉%d" % [streak, streak]
		note += " +%d 台" % extra
		if winner != dealer and is_self:
			note += "(僅莊家付)"
	result = {"type": "win", "winner": winner, "loser": loser, "kind": kind, "tai": tai,
		"total": total, "delta": delta, "note": note}
	phase = END


func next_hand() -> void:
	if result.type == "draw" or result.winner == dealer:
		streak += 1
	else:
		streak = 0
		dealer = (dealer + 1) % 4
		if dealer == first_dealer:
			round_wind += 1
			if round_wind >= max_rounds:
				game_over = true
				return
	start_hand()
