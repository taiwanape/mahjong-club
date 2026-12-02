extends SceneTree
## 把 TrueType(含可變)字型裁到只剩遊戲用字。新增介面文字後請重跑。
## godot --headless --path . -s res://tools/subset_font.gd -- 來源.ttf 輸出.ttf

var src: PackedByteArray
var tables := {}


func u16(o: int) -> int:
	return src[o] << 8 | src[o + 1]


func u32(o: int) -> int:
	return u16(o) << 16 | u16(o + 2)


func put(b: PackedByteArray, v: int, n: int) -> void:
	for i in range(n - 1, -1, -1):
		b.append(v >> (8 * i) & 255)


func pad(b: PackedByteArray) -> void:
	while b.size() % 4:
		b.append(0)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	src = FileAccess.get_file_as_bytes(args[0])
	for i in u16(4):
		var o := 12 + i * 16
		tables[src.slice(o, o + 4).get_string_from_ascii()] = [u32(o + 8), u32(o + 12)]
	var font := FontFile.new()
	font.data = src
	var rid: RID = font.get_rids()[0] if not font.get_rids().is_empty() else font.get_rid()
	var chars := {}
	for c in range(32, 127):
		chars[c] = true
	for f in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"):
			for ch in FileAccess.get_file_as_string("res://scripts/" + f):
				if ch.unicode_at(0) > 127:
					chars[ch.unicode_at(0)] = true
	var keep := {0: true}
	var ts := TextServerManager.get_primary_interface()
	for c: int in chars:
		var gid := ts.font_get_glyph_index(rid, 16, c, 0)
		if gid == 0:
			print("missing ", char(c))
		keep[gid] = true
	var count := u16(tables["maxp"][0] + 4)
	var long := u16(tables["head"][0] + 50) == 1
	var gl: int = tables["glyf"][0]
	var lo: int = tables["loca"][0]
	var loc := func(g: int) -> int: return u32(lo + g * 4) if long else u16(lo + g * 2) * 2
	var todo := keep.keys()
	while not todo.is_empty():  # 複合字形的組件
		var g: int = todo.pop_back()
		var a: int = gl + loc.call(g)
		if loc.call(g + 1) == loc.call(g) or u16(a) < 0x8000:
			continue
		var p := a + 10
		while true:
			var fl := u16(p)
			var sub := u16(p + 2)
			if not keep.has(sub):
				keep[sub] = true
				todo.append(sub)
			p += 4 + (4 if fl & 1 else 2) + (2 if fl & 8 else (4 if fl & 0x40 else (8 if fl & 0x80 else 0)))
			if not fl & 0x20:
				break
	var out := {}
	var glyf := PackedByteArray()
	var loca := PackedByteArray()
	for g in count:
		put(loca, glyf.size(), 4)
		if keep.has(g):
			glyf.append_array(src.slice(gl + loc.call(g), gl + loc.call(g + 1)))
			pad(glyf)
	put(loca, glyf.size(), 4)
	out["glyf"] = glyf
	out["loca"] = loca
	if tables.has("gvar"):
		var gv: int = tables["gvar"][0]
		var shared := src.slice(gv + u32(gv + 8), gv + u32(gv + 8) + u16(gv + 4) * u16(gv + 6) * 2)
		var lng := u16(gv + 14) & 1
		var base := gv + u32(gv + 16)
		var off := func(g: int) -> int: return u32(gv + 20 + g * 4) if lng else u16(gv + 20 + g * 2) * 2
		var data := PackedByteArray()
		var offs := PackedByteArray()
		for g in count:
			put(offs, data.size(), 4)
			if keep.has(g):
				data.append_array(src.slice(base + off.call(g), base + off.call(g + 1)))
				pad(data)
		put(offs, data.size(), 4)
		var b := src.slice(gv, gv + 8)
		put(b, 20 + offs.size(), 4)
		put(b, count, 2)
		put(b, 1, 2)
		put(b, 20 + offs.size() + shared.size(), 4)
		b.append_array(offs)
		b.append_array(shared)
		b.append_array(data)
		out["gvar"] = b
	for t: String in ["head", "hhea", "maxp", "hmtx", "OS/2", "cmap", "name", "post", "fvar", "avar", "STAT"]:
		if tables.has(t):
			out[t] = src.slice(tables[t][0], tables[t][0] + tables[t][1])
	var head: PackedByteArray = out["head"]
	head[50] = 0
	head[51] = 1
	out["head"] = head
	var names := out.keys()
	names.sort()
	var file := PackedByteArray()
	put(file, 0x00010000, 4)
	put(file, names.size(), 2)
	for i in 6:
		file.append(0)
	var body := PackedByteArray()
	var start := 12 + names.size() * 16
	for t: String in names:
		file.append_array(t.to_ascii_buffer())
		put(file, 0, 4)
		put(file, start + body.size(), 4)
		put(file, out[t].size(), 4)
		body.append_array(out[t])
		pad(body)
	file.append_array(body)
	FileAccess.open(args[1], FileAccess.WRITE).store_buffer(file)
	print("glyphs=%d bytes=%d" % [keep.size(), file.size()])
	quit()
