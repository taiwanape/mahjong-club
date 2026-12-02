extends SceneTree
## godot --headless --path . -s res://tests/run_tests.gd

const Rules := preload("res://scripts/rules.gd")
const Scorer := preload("res://scripts/scorer.gd")
const Game := preload("res://scripts/game.gd")
const AI := preload("res://scripts/ai.gd")
var fails := 0
var checks := 0


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL ", msg)


## "123m 456p 11z",z = 東南西北中發白
func parse(s: String) -> Array:
	var out := []
	for g in s.split(" ", false):
		var base: int = {"m": 0, "p": 9, "s": 18, "z": 27}[g[-1]]
		for i in g.length() - 1:
			out.append(base + int(g[i]) - 1)
	return out


func counts(s: String) -> Array:
	return Rules.to_counts(parse(s))


func tai(hand: String, win: String, o := {}) -> Dictionary:
	var ctx := {"counts": counts(hand), "melds": [], "win_kind": parse(win)[0],
		"self_draw": false, "flowers": [], "seat": 0, "round": 0, "rob": false,
		"kong_draw": false, "last": false, "heaven": false, "earth": false}
	ctx.merge(o, true)
	var d := {}
	for e: Array in Scorer.score(ctx):
		d[e[0]] = d.get(e[0], 0) + e[1]
	return d


func eq(a: Variant, b: Variant, msg: String) -> void:
	ok(a == b, "%s: got %s, want %s" % [msg, a, b])


func _init() -> void:
	rules()
	scoring()
	engine()
	simulate()
	print("checks=%d fails=%d" % [checks, fails])
	quit(1 if fails else 0)


func rules() -> void:
	ok(Rules.is_win(counts("123456789m 123p 111z 22z"), 5), "win")
	ok(not Rules.is_win(counts("123456789m 124p 111z 22z"), 5), "nowin")
	ok(Rules.is_win(counts("11335577m 2244p 66s 111z"), 5), "ligu")
	eq(Rules.shanten(counts("123456789m 123p 111z 2z"), 5), 0, "tenpai")
	eq(Rules.shanten(counts("123456789m 123p 111z 22z"), 5), -1, "shanten win")
	eq(Rules.shanten(counts("22z"), 0), -1, "shanten pair")
	eq(Rules.waits(counts("23456m 123p 456s 111z 22z"), 5), parse("147m"), "waits")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for n in 400:
		var pool := []
		for k in 12:
			for j in 4:
				pool.append(k if k < 9 else k + 18)
		var h := []
		for i in 16:
			h.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		var c := Rules.to_counts(h)
		var brute := false
		for k in 34:
			if c[k] < 4:
				c[k] += 1
				brute = brute or Rules.has_standard(c, 5)
				c[k] -= 1
		var sh := Rules.shanten(c, 5)
		if brute:
			eq(sh, 0, "brute %s" % [h])
		elif sh == 0:
			ok(c.has(4), "false tenpai %s" % [h])  # 只容許聽的牌已被自己握滿


func scoring() -> void:
	var ph := "123456m 234p 567s 345s 99p"
	eq(tai(ph, "1m"), {"門清": 1, "平胡": 2}, "pinghu")
	eq(tai(ph, "1m", {"self_draw": true}), {"門清": 1, "自摸": 1, "不求人": 1}, "bqr")
	eq(tai(ph, "9p"), {"門清": 1, "獨聽": 1}, "single")
	eq(tai(ph, "4s"), {"門清": 1, "獨聽": 1}, "kanchan")
	eq(tai("555666777z 123m 456m 99m", "1m"), {"門清": 1, "大三元": 8, "三暗刻": 2, "混一色": 4}, "dasanyuan")
	eq(tai("555666z 77z 123m 456m 789m", "1m").get("小三元"), 4, "xiaosanyuan")
	var ak := "111m 333m 555p 777s 999s 22p"
	eq(tai(ak, "1m"), {"門清": 1, "四暗刻": 5, "碰碰胡": 4}, "4 hidden")
	eq(tai(ak, "1m", {"self_draw": true}).get("五暗刻"), 8, "5 hidden")
	eq(tai("111222333444z 555z 66z", "6z").get("大四喜"), 16, "dasixi")
	eq(tai("111222333444z 555z 66z", "6z").get("字一色"), 16, "ziyise")
	eq(tai("111222333z 44z 123m 456p", "1m").get("小四喜"), 8, "xiaosixi")
	eq(tai("123456789m 123m 456m 99m", "1m").get("清一色"), 8, "qingyise")
	eq(tai("11335577m 2244p 66s 111z", "6s"), {"嚦咕嚦咕": 8}, "ligu")
	eq(tai(ph, "1m", {"flowers": [34, 38, 39]}), {"門清": 1, "正花 春": 1, "正花 梅": 1}, "flower")
	eq(tai(ph, "1m", {"flowers": [34, 35, 36, 37], "seat": 1}), {"門清": 1, "花槓": 2}, "flower kong")
	eq(tai("123m", "1m", {"flowers": range(34, 42)}), {"八仙過海": 8}, "8 flowers")
	var qq := []
	for k in [0, 3, 9, 12, 18]:
		qq.append({"type": "chow", "kind": k})
	eq(tai("55p", "5p", {"melds": qq}), {"全求人": 2}, "quanqiuren")
	eq(tai("111z 555z 123m 456p 789s 33m", "3m").get("圈風 東"), 1, "round wind")


func setup(hands: Array) -> Game:
	var g := Game.new()
	g.new_game(1, 1)
	g.dealer = 0
	g.first_dealer = 0
	g.current = 0
	for i in 4:
		g.players[i].flowers = []
		g.players[i].hand = parse(hands[i])
	return g


func engine() -> void:
	# 搶槓胡,放槍者是莊家
	var g := setup(["5m 12389p 123789s 1z", "46m 123p 456p 123s 789s 99s", "", ""])
	g.players[0].melds = [{"type": "pon", "kind": 4, "from": 1}]
	g.phase = Game.TURN
	g.drawn = 31
	g.self_kong({"type": "addkong", "kind": 4})
	ok(g.claim_options(1).win, "rob option")
	g.resolve_claims({1: {"a": "win"}})
	ok(g.phase == Game.END and g.result.winner == 1 and g.result.loser == 0, "rob win")
	ok(g.result.tai.any(func(e: Array) -> bool: return e[0] == "搶槓"), "rob tai")
	eq(g.result.delta[0], -(100 + 20 * (g.result.total + 1)), "dealer pays")
	# 碰優先於吃
	g = setup(["5m", "46m 5m 1z", "55m 1z 2z", ""])
	g.phase = Game.TURN
	g.drawn = 4
	g.discard(4)
	ok(g.claim_options(1).chow == [3] and g.claim_options(2).chow == [], "chow only next")
	var r := g.resolve_claims({1: {"a": "chow", "low": 3}, 2: {"a": "pon"}})
	ok(r.player == 2 and g.current == 2, "pon first")
	# 吃後不可打同張
	g = setup(["5m", "46m 5m 1z", "", ""])
	g.phase = Game.TURN
	g.drawn = 4
	g.discard(4)
	g.resolve_claims({1: {"a": "chow", "low": 3}})
	ok(not g.can_discard(4) and g.can_discard(27), "forbidden")
	# 過水不胡,自己摸牌後解除
	g = setup(["9s", "123456m 123p 456p 123s 9s", "", ""])
	g.phase = Game.TURN
	g.drawn = 26
	g.discard(26)
	ok(g.can_ron(1), "can ron")
	g.resolve_claims({})
	ok(not g.can_ron(1), "passed")
	# 截胡:下家優先
	var t := "123456m 123p 456p 123s 9s"
	g = setup(["9s", t, t, ""])
	g.phase = Game.TURN
	g.drawn = 26
	g.discard(26)
	g.resolve_claims({1: {"a": "win"}, 2: {"a": "win"}})
	eq(g.result.winner, 1, "head bump")
	# 莊家自摸連莊
	g = setup(["123456789m 123p 111z 22z", "", "", ""])
	g.phase = Game.TURN
	g.drawn = 0
	g.streak = 1
	g.players[0].discarded = [33]
	g.self_win()
	eq(g.result.delta[0], 3 * (100 + 20 * (g.result.total + 3)), "streak pay")
	g.next_hand()
	ok(g.streak == 2 and g.dealer == 0, "dealer stays")


func simulate() -> void:
	var t0 := Time.get_ticks_msec()
	var st := {"hands": 0, "draws": 0, "self": 0}
	var slow := 0
	for s in 20:
		var g := Game.new()
		g.new_game(1, s)
		var ai := AI.new()
		ai.level = s % 2
		var dice := RandomNumberGenerator.new()
		dice.seed = s
		while not g.game_over:
			var steps := 0
			while g.phase != Game.END and steps < 2000:
				steps += 1
				var total: int = g.wall.size()
				for pl: Dictionary in g.players:
					total += pl.hand.size() + pl.flowers.size() + pl.river.size()
					for m: Dictionary in pl.melds:
						total += 4 if m.type in ["kong", "akong", "addkong"] else 3
				if g.phase == Game.CLAIM and g.rob:
					total += 1
				ok(total == 144, "tiles %d" % total)
				var us := Time.get_ticks_usec()
				match g.phase:
					Game.DRAW:
						g.draw_tile()
					Game.TURN:
						ok(g.players[g.current].hand.size() == g.need(g.current) * 3 + 2, "hand size")
						var a := ai.choose_turn(g, g.current)
						var ks := g.kong_options()
						if dice.randf() < 0.3 and not ks.is_empty():
							a = {"a": "kong", "opt": ks[0]}
						match a.a:
							"win": g.self_win()
							"kong": g.self_kong(a.opt)
							_: g.discard(a.kind)
						st[a.a] = st.get(a.a, 0) + 1
					Game.CLAIM:
						var ch := {}
						for p in 4:
							var o := g.claim_options(p)
							if not o.is_empty():
								ch[p] = ai.choose_claim(g, p, o)
						var r := g.resolve_claims(ch)
						st["c_" + r.a] = st.get("c_" + r.a, 0) + 1
				slow = maxi(slow, Time.get_ticks_usec() - us)
			ok(g.phase == Game.END, "stuck")
			st.hands += 1
			var sum := 0
			for q in 4:
				sum += g.players[q].score
			ok(sum == 8000, "score sum")
			if g.result.type == "win":
				var w: Dictionary = g.players[g.result.winner]
				ok(w.flowers.size() == 8 or Rules.is_win(Rules.to_counts(w.hand), g.need(g.result.winner)), "valid win")
				if g.result.loser < 0:
					st.self += 1
			else:
				st.draws += 1
			g.next_hand()
	print("%s slowest=%dms total=%dms" % [st, slow / 1000, Time.get_ticks_msec() - t0])
