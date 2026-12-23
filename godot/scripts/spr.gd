class_name Spr
extends RefCounted
## Karakter gaya ilustrasi cozy (±4 kepala, tampak samping / 3/4) digambar dari SVG lalu di-cache.
## Semua pose menghadap KANAN; Npc membalik sprite untuk menghadap kiri.
## Pose: stand, walk (2 frame), sit (pinggul = titik 0,0), work (tangan ke depan), lie (kasur = 0,0).

static var _cache := {}
const LN := "#4e3627"
static var RES := 1.6   # resolusi render; sprite di-skala 1/RES (alat sheet menaikkannya)

## ukuran viewBox per pose: [kiri, atas, lebar, tinggi]
const BOX := {
	"stand": [-50, -236, 110, 242], "walk": [-50, -236, 110, 242], "work": [-50, -236, 116, 242],
	"sit": [-44, -160, 116, 206], "lie": [-136, -66, 240, 76],
}


static func random_look(role := "", kacau := "") -> Dictionary:
	var fem := randf() < 0.5
	var age := "adult"
	var r := randf()
	if role == "" and kacau == "":
		if r < 0.12: age = "kid"
		elif r < 0.26: age = "old"
	if role != "" and D.CREW.has(role):
		var cd: Dictionary = D.CREW[role]
		if cd.get("fem", false): fem = true
		elif role == "pramugara": fem = false
	if role == "pemain": fem = true
	var styles := ["bob", "long", "bun", "pony"] if fem else ["short", "side", "curly", "short"]
	if age == "old" and not fem and randf() < 0.4: styles = ["bald"]
	var art := ""
	if role == "" and kacau == "":
		# penumpang memakai sprite ilustrasi (4 karakter); anak-anak belum punya gambar → dewasa
		if age == "old": art = "penumpang_nenek" if fem else "penumpang_kakek"
		else: art = "penumpang_wanita" if fem else "penumpang_pria"
	return {
		"art": art,
		"cloth": (-1 if randf() < 0.18 else randi() % D.CLOTH.size()),
		"skin": D.SKINS.pick_random(), "hair": ("c9c4bc" if age == "old" else D.HAIRS.pick_random()),
		"style": styles.pick_random(), "shirt": D.SHIRTS.pick_random(), "pants": D.PANTS.pick_random(),
		"fem": fem, "age": age, "glasses": (age == "old" and randf() < 0.6) or randf() < 0.12,
		"role": role, "kacau": kacau, "bag": randf() < 0.3, "bagc": D.BAGS.pick_random(),
		"jacket": randf() < 0.35, "jc": D.SHIRTS.pick_random(), "skirt": fem and randf() < 0.45,
	}


static func key(L: Dictionary) -> String:
	return "%s%s%s%s%s%s%s%s%s%s%s%s%s%s" % [L.skin, L.hair, L.style, L.shirt, L.pants, L.fem, L.age, L.glasses, L.role, L.kacau, L.bag, L.get("jacket", false), L.get("jc", ""), L.get("skirt", false)]


static func tex(L: Dictionary, pose: String, frame := 0, face := "happy") -> Texture2D:
	var k := "%s|%s|%d|%s|%.1f" % [key(L), pose, frame, face, RES]
	if _cache.has(k):
		return _cache[k]
	var b: Array = BOX[pose]
	var body := ""
	match pose:
		"lie": body = _lie(L, face)
		"sit": body = _sit(L, face)
		_: body = _stand(L, pose, frame, face)
	if L.age == "kid" and pose != "lie":
		body = '<g transform="scale(0.78)">%s</g>' % body
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%d %d %d %d">%s</svg>' % [roundi(b[2] * RES), roundi(b[3] * RES), b[0], b[1], b[2], b[3], body]
	var img := Image.new()
	if img.load_svg_from_string(svg, 1.0) != OK:
		img = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var t := ImageTexture.create_from_image(img)
	if _cache.size() > 700:
		_cache.clear()
	_cache[k] = t
	return t


# ---------------------------------------------------------------- warna & peran
static func _role(L: Dictionary) -> Dictionary:
	if L.role == "pemain":
		return {"uni": "f6f1e6", "vest": "c8553d", "hat": "peak", "hatc": "2f3f66", "pants": "2f3f66", "scarf": "e7b24a", "skirt": true}
	if L.role != "" and D.CREW.has(L.role):
		var c: Dictionary = D.CREW[L.role].duplicate()
		match L.role:
			"pramugari": c.merge({"uni": "f6f1e6", "vest": "8e2e2e", "scarf": "c0533f", "skirt": true, "hat": "peak", "hatc": "2f3f66", "pants": "2f3f66"}, true)
			"pramugara": c.merge({"uni": "f6f1e6", "vest": "8e2e2e", "tie": "c0533f", "hat": "peak", "hatc": "2f3f66", "pants": "2f3f66"}, true)
			"kondektur": c.merge({"uni": "f6f1e6", "vest": "2f3f66", "tie": "c0533f", "pants": "2f3f66"}, true)
			"tiket": c.merge({"uni": "f6f1e6", "vest": "3f6f9a", "pants": "2f3f66"}, true)
			"restorasi": c.merge({"uni": "f6f1e6", "vest": "6a8f4e"}, true)
		return c
	return {}


static func _colors(L: Dictionary) -> Dictionary:
	var rd := _role(L)
	var sh: String = rd.get("uni", L.shirt)
	var pn: String = rd.get("pants", "2f3442" if not rd.is_empty() else L.pants)
	var jk := ""
	if rd.is_empty() and L.get("jacket", false):
		jk = L.get("jc", "")
	match L.kacau:
		"pencopet":
			sh = "e8e8e0"
			jk = ""
		"gelap":
			sh = "8a8f98"
			jk = "6e737c"
		"pengemis":
			sh = "a08a6a"
			jk = ""
		"perusuh":
			sh = "3a3a44"
			jk = ""
		"maling_koper", "sabotase":
			sh = "2a2a30"
			pn = "1d1d22"
			jk = ""
		"selundup":
			sh = "8a6a44"
			jk = "7a5a34"
		"petugas_palsu":
			sh = "6a4a8a"
			jk = ""
		"terlarang":
			sh = "4a5a4a"
			jk = ""
	return {"sk": L.skin, "hr": L.hair, "sh": sh, "pn": pn, "jk": jk, "vest": rd.get("vest", ""), "shoe": "3e2c22",
		"skirt": rd.get("skirt", L.get("skirt", false) and L.fem and L.kacau == "")}


static func _limb(x0: float, y0: float, x1: float, y1: float, w: float, c: String) -> String:
	return ('<path d="M%s %s L%s %s" stroke="%s" stroke-width="%s" stroke-linecap="round"/>' % [x0, y0, x1, y1, LN, w + 4]
		+ '<path d="M%s %s L%s %s" stroke="#%s" stroke-width="%s" stroke-linecap="round"/>' % [x0, y0, x1, y1, c, w])


static func _bend(pts: Array, w: float, c: String) -> String:
	var d := "M%s %s" % [pts[0].x, pts[0].y]
	for i in range(1, pts.size()):
		d += " L%s %s" % [pts[i].x, pts[i].y]
	return ('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/>' % [d, LN, w + 4]
		+ '<path d="%s" fill="none" stroke="#%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/>' % [d, c, w])


static func _shoe(x: float, y: float, c: String) -> String:
	return '<path d="M%s %s q0 -9 9 -9 h8 q9 0 9 9 Z" fill="#%s" stroke="%s" stroke-width="2.2" stroke-linejoin="round"/>' % [x - 6, y, c, LN]


static func _hand(x: float, y: float, sk: String) -> String:
	return '<circle cx="%s" cy="%s" r="5.5" fill="#%s" stroke="%s" stroke-width="2"/>' % [x, y, sk, LN]


static func _dark(c: String, f := 0.82) -> String:
	return Color(c).darkened(1.0 - f).to_html(false)


## Badan atas (torso + kepala) dengan pinggul di (0, hy).
static func _upper(L: Dictionary, C: Dictionary, hy: float, face: String, lean := 0.0) -> String:
	var s := ""
	var t := hy - 58.0
	if L.bag and L.role == "" and L.kacau == "":
		s += '<rect x="-25" y="%s" width="15" height="34" rx="6" fill="#%s" stroke="%s" stroke-width="2.2"/>' % [t + 6, L.bagc, LN]
	s += '<path d="M-16 %s Q-18 %s -9 %s L11 %s Q19 %s 18 %s L18 %s Q1 %s -16 %s Z" fill="#%s" stroke="%s" stroke-width="2.4" stroke-linejoin="round"/>' % [hy, t + 6, t, t, t + 6, t + 22, hy, hy + 4, hy, C.sh, LN]
	if C.jk != "":
		s += '<path d="M-13 %s Q-14 %s -8 %s L2 %s L2 %s L-13 %s Z" fill="#%s" stroke="%s" stroke-width="2.2"/>' % [hy, t + 6, t, t, hy, hy, C.jk, LN]
		s += '<path d="M9 %s L15 %s L15 %s L10 %s Z" fill="#%s" stroke="%s" stroke-width="2"/>' % [t + 2, t + 18, hy, hy, C.jk, LN]
	if C.vest != "":
		s += '<path d="M-12 %s L-8 %s L4 %s L8 %s L14 %s L14 %s L-12 %s Z" fill="#%s" stroke="%s" stroke-width="2.2" stroke-linejoin="round"/>' % [hy - 4, t + 4, t + 6, t + 22, t + 24, hy - 4, hy - 4, C.vest, LN]
		s += '<circle cx="11" cy="%s" r="1.6" fill="#e7c25a"/><circle cx="11" cy="%s" r="1.6" fill="#e7c25a"/>' % [t + 32, t + 44]
		s += '<rect x="-4" y="%s" width="9" height="5" rx="1.5" fill="#e7c25a" stroke="%s" stroke-width="1.2"/>' % [t + 14, LN]
	var rd := _role(L)
	if rd.has("tie"):
		s += '<path d="M9 %s L12 %s L10 %s L7 %s Z" fill="#%s" stroke="%s" stroke-width="1.4"/>' % [t + 2, t + 4, t + 22, t + 4, rd.tie, LN]
	if rd.has("scarf"):
		s += '<path d="M-2 %s Q6 %s 14 %s L18 %s L12 %s Z" fill="#%s" stroke="%s" stroke-width="1.8"/>' % [t + 1, t + 8, t + 1, t + 12, t + 6, rd.scarf, LN]
	if rd.has("apron"):
		s += '<path d="M2 %s L15 %s L16 %s L4 %s Z" fill="#%s" stroke="%s" stroke-width="2"/>' % [t + 18, t + 18, hy + 18, hy + 18, rd.apron, LN]
	if rd.get("cross", false):
		s += '<path d="M0 %s h4 v4 h4 v4 h-4 v4 h-4 v-4 h-4 v-4 h4 Z" fill="#e0614a"/>' % (t + 14)
	if L.role in ["kebersihan", "teknisi"]:
		s += '<path d="M-13 %s L15 %s" stroke="#f6e27a" stroke-width="4"/>' % [t + 30, t + 30]
	match L.kacau:
		"pencopet":
			for i in 3: s += '<path d="M-12 %s L14 %s" stroke="#3a3a44" stroke-width="4"/>' % [t + 12 + i * 14, t + 12 + i * 14]
		"vandalis":
			s += '<circle cx="-4" cy="%s" r="3" fill="#e0614a"/><circle cx="6" cy="%s" r="4" fill="#6ab0e0"/>' % [t + 18, t + 34]
		"pengemis":
			s += '<rect x="-6" y="%s" width="10" height="9" fill="#c9b48a" stroke="%s" stroke-width="1.5"/>' % [t + 30, LN]
	s += '<rect x="-2" y="%s" width="9" height="9" fill="#%s"/>' % [t - 7, L.skin]
	s += _head(L, C, Vector2(3 + lean, t - 24), face)
	return s


static func _stand(L: Dictionary, pose: String, f: int, face: String) -> String:
	var C := _colors(L)
	var s := ""
	var a := 0.0
	if pose == "walk":
		a = 20.0 if f == 1 else -20.0
	var hy := -80.0
	var pn: String = C.pn
	var arm_c: String = C.sh if C.jk == "" else C.jk
	s += '<g transform="rotate(%s 0 %s)">%s%s</g>' % [-a, hy, _limb(-3, hy, -3, -8, 12, _dark(pn)), _shoe(-1, -1, C.shoe)]
	if pose == "work" and not (L.role == "" and L.kacau == ""):
		s += _limb(4, hy - 50, 26, hy - 34, 10, _dark(arm_c))
	else:
		s += '<g transform="rotate(%s 4 %s)">%s</g>' % [a * 0.5, hy - 50, _limb(4, hy - 50, 2, hy - 12, 10, _dark(arm_c))]
	s += '<g transform="rotate(%s 0 %s)">%s%s</g>' % [a, hy, _limb(4, hy, 4, -8, 12, pn), _shoe(2, -1, C.shoe)]
	if C.skirt:
		s += '<path d="M-14 %s L16 %s L20 %s L-16 %s Z" fill="#%s" stroke="%s" stroke-width="2.2" stroke-linejoin="round"/>' % [hy - 4, hy - 4, hy + 26, hy + 26, pn, LN]
	s += _upper(L, C, hy, face)
	var tool := _tool(L, pose)
	if pose == "work" and L.role == "" and L.kacau == "":
		# penumpang: angkat tangan memanggil pramugari (memesan)
		s += _bend([Vector2(6, hy - 50), Vector2(30, hy - 42), Vector2(40, hy - 82)], 10, arm_c) + _hand(41, hy - 87, C.sk)
	elif pose == "work":
		s += _limb(6, hy - 50, 30, hy - 40, 10, arm_c) + _hand(32, hy - 40, C.sk)
		s += tool.replace("@X", "34").replace("@Y", str(hy - 44))
	else:
		s += '<g transform="rotate(%s 4 %s)">%s%s</g>' % [-a * 0.6, hy - 50, _limb(6, hy - 50, 8, hy - 12, 10, arm_c), _hand(8, hy - 9, C.sk)]
		if tool != "":
			s += tool.replace("@X", "8").replace("@Y", str(hy - 6))
	return s


static func _sit(L: Dictionary, face: String) -> String:
	var C := _colors(L)
	var s := ""
	var pn: String = C.pn
	var arm_c: String = C.sh if C.jk == "" else C.jk
	s += _bend([Vector2(-4, -6), Vector2(28, -8), Vector2(30, 32)], 13, _dark(pn)) + _shoe(33, 40, C.shoe)
	s += _limb(2, -50, 26, -26, 10, _dark(arm_c))
	s += _upper(L, C, 0.0, face, 1.0)
	if C.skirt:
		s += '<path d="M-12 -8 L30 -12 L32 4 L-12 4 Z" fill="#%s" stroke="%s" stroke-width="2.2" stroke-linejoin="round"/>' % [pn, LN]
	s += _bend([Vector2(2, -2), Vector2(32, -4), Vector2(34, 34)], 13, pn) + _shoe(37, 42, C.shoe)
	s += _limb(6, -50, 30, -30, 10, arm_c) + _hand(33, -30, C.sk)
	return s


static func _lie(L: Dictionary, face: String) -> String:
	var C := _colors(L)
	var s := '<rect x="-96" y="-20" width="40" height="16" rx="7" fill="#f3e6f0" stroke="%s" stroke-width="2.2"/>' % LN
	s += '<g transform="rotate(-80 -70 -26)">' + _head(L, C, Vector2(-70, -26), face) + '</g>'
	s += '<path d="M-56 -30 Q10 -46 98 -30 L100 0 L-58 0 Z" fill="#9cc8ea" stroke="%s" stroke-width="2.6" stroke-linejoin="round"/>' % LN
	s += '<path d="M-40 -22 Q20 -32 90 -22" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="3"/>'
	return s


static func _head(L: Dictionary, C: Dictionary, c: Vector2, face: String) -> String:
	var sk: String = C.sk
	var hr: String = C.hr
	var kc: String = L.kacau
	var rd := _role(L)
	var st: String = L.style
	if kc == "gelap": st = "hood"
	var s := '<g transform="translate(%s %s) scale(1.14)">' % [c.x, c.y - 3]
	match st:
		"long": s += '<path d="M-20 -6 Q-26 26 -14 30 L2 24 L2 0 Z" fill="#%s" stroke="%s" stroke-width="2.2"/>' % [hr, LN]
		"pony": s += '<path d="M-18 -10 Q-34 -6 -32 14 Q-26 6 -18 4 Z" fill="#%s" stroke="%s" stroke-width="2.2"/>' % [hr, LN]
		"bun": s += '<circle cx="-14" cy="-18" r="9" fill="#%s" stroke="%s" stroke-width="2.2"/>' % [hr, LN]
		"bob": s += '<path d="M-21 -4 Q-24 16 -12 18 L4 16 L4 0 Z" fill="#%s" stroke="%s" stroke-width="2.2"/>' % [hr, LN]
		"hood": s += '<circle cx="-2" cy="0" r="25" fill="#7a808a" stroke="%s" stroke-width="2.4"/>' % LN
	s += '<path d="M-19 -4 Q-20 -22 0 -22 Q19 -22 21 -6 Q22 2 24 6 Q22 9 20 9 Q19 18 6 20 Q-14 22 -19 8 Z" fill="#%s" stroke="%s" stroke-width="2.4" stroke-linejoin="round"/>' % [sk, LN]
	s += '<ellipse cx="-4" cy="2" rx="4.5" ry="6" fill="#%s" stroke="%s" stroke-width="2"/>' % [sk, LN]
	match st:
		"short": s += '<path d="M-21 2 Q-24 -26 2 -25 Q22 -24 21 -9 Q12 -16 2 -14 Q-4 -8 -10 -2 Z" fill="#%s" stroke="%s" stroke-width="2.2" stroke-linejoin="round"/>' % [hr, LN]
		"side": s += '<path d="M-21 2 Q-24 -28 4 -26 Q24 -22 22 -4 Q14 -14 6 -15 Q0 -10 -9 -3 Z" fill="#%s" stroke="%s" stroke-width="2.2" stroke-linejoin="round"/>' % [hr, LN]
		"curly":
			s += '<path d="M-21 2 Q-24 -26 2 -25 Q22 -24 21 -9 Q12 -16 2 -14 Q-4 -8 -10 -2 Z" fill="#%s" stroke="%s" stroke-width="2.2"/>' % [hr, LN]
			for i in 5: s += '<circle cx="%s" cy="%s" r="5" fill="#%s" stroke="%s" stroke-width="1.6"/>' % [-16 + i * 8, -23 + absi(i - 2) * 2, hr, LN]
		"bob", "long", "pony", "bun": s += '<path d="M-22 6 Q-26 -26 2 -26 Q24 -24 22 -6 Q16 -16 8 -14 Q2 -12 -8 -8 Q-12 0 -14 8 Z" fill="#%s" stroke="%s" stroke-width="2.2" stroke-linejoin="round"/>' % [hr, LN]
		"bald": s += '<path d="M-20 -2 Q-20 -10 -14 -12" fill="none" stroke="#%s" stroke-width="5" stroke-linecap="round"/>' % hr
		"hood": s += '<path d="M-25 8 Q-28 -30 2 -28 Q26 -26 24 -6 Q14 -18 0 -16 Q-12 -14 -18 10 Z" fill="#7a808a" stroke="%s" stroke-width="2.2"/>' % LN
	if face == "sleepy":
		s += '<path d="M8 -3 q4 3 8 0" fill="none" stroke="%s" stroke-width="2.2" stroke-linecap="round"/>' % LN
	else:
		s += '<ellipse cx="12" cy="-3" rx="2.4" ry="3.4" fill="#2e211a"/><circle cx="12.8" cy="-4.4" r="0.9" fill="#fff"/>'
	if face == "angry" or kc in ["perusuh", "sabotase", "pencopet", "maling_koper"]:
		s += '<path d="M7 -12 L17 -9" stroke="%s" stroke-width="2.6" stroke-linecap="round"/>' % LN
	else:
		s += '<path d="M8 -11 Q12 -13 16 -11" fill="none" stroke="%s" stroke-width="1.8" stroke-linecap="round"/>' % LN
	var bl := "e0614a" if kc == "pemabuk" else "f39a8a"
	s += '<ellipse cx="11" cy="6" rx="4.5" ry="2.6" fill="#%s" opacity="%s"/>' % [bl, ".8" if kc == "pemabuk" else ".5"]
	match face:
		"angry": s += '<path d="M12 13 Q16 10 19 13" fill="none" stroke="%s" stroke-width="2" stroke-linecap="round"/>' % LN
		"neutral": s += '<path d="M13 12 H19" stroke="%s" stroke-width="2" stroke-linecap="round"/>' % LN
		_:
			if kc == "ribut": s += '<ellipse cx="17" cy="12" rx="3.5" ry="3" fill="#7a3a2a" stroke="%s" stroke-width="1.5"/>' % LN
			else: s += '<path d="M12 11 Q16 15 20 11" fill="none" stroke="%s" stroke-width="2" stroke-linecap="round"/>' % LN
	if L.glasses:
		s += '<circle cx="13" cy="-3" r="6" fill="none" stroke="%s" stroke-width="1.8"/><path d="M7 -4 L-2 -6" stroke="%s" stroke-width="1.6"/>' % [LN, LN]
	match kc:
		"pencopet": s += '<rect x="2" y="-8" width="22" height="9" rx="4" fill="#2a2a30"/><circle cx="13" cy="-4" r="2" fill="#fff"/>'
		"tiket_palsu", "terlarang": s += '<rect x="6" y="-8" width="16" height="9" rx="3" fill="#1d1d22"/><path d="M6 -5 L-4 -7" stroke="#1d1d22" stroke-width="2"/>'
		"sabotase": s += '<path d="M-22 8 Q-26 -28 2 -27 Q24 -26 23 -6 L24 16 Q6 24 -20 14 Z" fill="#2a2a30" stroke="%s" stroke-width="2.2"/><rect x="5" y="-9" width="18" height="11" rx="5" fill="#%s"/><circle cx="13" cy="-3" r="2.5" fill="#2e211a"/>' % [LN, sk]
		"perusuh": s += '<path d="M-22 -10 Q0 -22 22 -12 L22 -6 Q0 -16 -22 -4 Z" fill="#e0614a" stroke="%s" stroke-width="2"/>' % LN
		"petugas_palsu": s += '<path d="M12 8 Q17 5 22 8" fill="none" stroke="#3a2a20" stroke-width="3" stroke-linecap="round"/>'
		"ribut": s += '<rect x="-8" y="-8" width="7" height="16" rx="2" fill="#3a3a44" stroke="%s" stroke-width="1.5"/>' % LN
	var hat: String = rd.get("hat", "none")
	var hc: String = rd.get("hatc", "2f4a7a")
	match kc:
		"pencopet", "maling_koper":
			hat = "beanie"
			hc = "2a2a30"
		"pengamen", "vandalis":
			hat = "cap"
			hc = "e07a5f" if kc == "pengamen" else "4a7fa8"
		"petugas_palsu":
			hat = "peak"
			hc = "6a4a8a"
		"selundup":
			hat = "fedora"
			hc = "6b4a35"
	match hat:
		"cap": s += '<path d="M-21 -10 Q-22 -30 0 -30 Q20 -30 20 -12 Z" fill="#%s" stroke="%s" stroke-width="2.2"/><path d="M14 -13 Q26 -14 32 -10 Q24 -8 14 -9 Z" fill="#%s" stroke="%s" stroke-width="2"/>' % [hc, LN, _dark(hc), LN]
		"peak": s += '<path d="M-20 -14 L-22 -30 Q0 -38 22 -28 L20 -14 Z" fill="#%s" stroke="%s" stroke-width="2.2" stroke-linejoin="round"/><path d="M-20 -17 L20 -17" stroke="#e7c25a" stroke-width="3"/><path d="M12 -15 Q24 -15 30 -11 L14 -11 Z" fill="#2a2a30" stroke="%s" stroke-width="1.8"/>' % [hc, LN, LN]
		"pill": s += '<path d="M-20 -14 L-22 -30 Q0 -38 22 -28 L20 -14 Z" fill="#%s" stroke="%s" stroke-width="2.2" stroke-linejoin="round"/><path d="M-20 -17 L20 -17" stroke="#e7c25a" stroke-width="3"/>' % [hc, LN]
		"chef": s += '<path d="M-16 -18 Q-28 -36 -12 -42 Q-6 -56 6 -46 Q22 -52 22 -36 Q32 -30 18 -18 Z" fill="#fff" stroke="%s" stroke-width="2.2" stroke-linejoin="round"/><rect x="-17" y="-22" width="36" height="8" rx="3" fill="#fff" stroke="%s" stroke-width="2"/>' % [LN, LN]
		"beanie": s += '<path d="M-21 -8 Q-22 -32 0 -32 Q21 -32 20 -10 Z" fill="#%s" stroke="%s" stroke-width="2.2"/><rect x="-22" y="-13" width="43" height="7" rx="3" fill="#%s" stroke="%s" stroke-width="1.8"/>' % [hc, LN, hc, LN]
		"beret": s += '<ellipse cx="0" cy="-22" rx="24" ry="9" fill="#%s" stroke="%s" stroke-width="2.2" transform="rotate(-8 0 -22)"/>' % [hc, LN]
		"helmet": s += '<path d="M-22 -10 Q-22 -34 0 -34 Q22 -34 22 -10 Z" fill="#%s" stroke="%s" stroke-width="2.2"/><path d="M-24 -11 L30 -11" stroke="%s" stroke-width="5" stroke-linecap="round"/><path d="M-24 -11 L30 -11" stroke="#%s" stroke-width="2.5" stroke-linecap="round"/>' % [hc, LN, LN, hc]
		"nurse": s += '<path d="M-12 -18 L-10 -32 L14 -32 L16 -18 Z" fill="#fff" stroke="%s" stroke-width="2"/><path d="M1 -30 h3 v3 h3 v3 h-3 v3 h-3 v-3 h-3 v-3 h3 Z" fill="#e0614a"/>' % LN
		"fedora": s += '<path d="M-30 -14 Q0 -8 32 -14 Q26 -18 16 -18 L14 -32 Q0 -38 -14 -32 L-16 -18 Q-26 -18 -30 -14 Z" fill="#%s" stroke="%s" stroke-width="2.2" stroke-linejoin="round"/>' % [hc, LN]
	s += '</g>'
	return s


static func _tool(L: Dictionary, pose: String) -> String:
	var kc: String = L.kacau
	match kc:
		"pengamen": return '<g transform="translate(@X @Y) rotate(-60)"><ellipse cx="0" cy="8" rx="10" ry="13" fill="#d9a05a" stroke="%s" stroke-width="2"/><circle cx="0" cy="8" r="3" fill="#5a3e2b"/><rect x="-2.5" y="-26" width="5" height="24" fill="#8a5a34" stroke="%s" stroke-width="1.6"/></g>' % [LN, LN]
		"asongan": return '<g transform="translate(@X @Y)"><rect x="-4" y="-10" width="36" height="12" rx="2" fill="#d9a46a" stroke="%s" stroke-width="2"/><rect x="0" y="-17" width="8" height="8" fill="#e0614a"/><rect x="12" y="-18" width="8" height="9" fill="#6ab0e0"/><rect x="22" y="-16" width="8" height="7" fill="#f6d36b"/></g>' % LN
		"pengemis": return '<g transform="translate(@X @Y)"><path d="M-6 0 L8 0 L6 10 L-4 10 Z" fill="#c9c9c0" stroke="%s" stroke-width="1.8"/></g>' % LN
		"pemabuk": return '<g transform="translate(@X @Y) rotate(25)"><rect x="-4" y="-18" width="8" height="22" rx="3" fill="#6a9a5a" stroke="%s" stroke-width="1.8"/><rect x="-2" y="-25" width="4" height="8" fill="#6a9a5a" stroke="%s" stroke-width="1.4"/></g>' % [LN, LN]
		"vandalis": return '<g transform="translate(@X @Y)"><rect x="-4" y="-16" width="9" height="18" rx="2" fill="#e0614a" stroke="%s" stroke-width="1.8"/><rect x="-2" y="-21" width="5" height="5" fill="#ddd"/></g>' % LN
		"maling_koper": return '<g transform="translate(@X @Y)"><path d="M-10 -2 Q0 -12 10 -2 L12 20 L-12 20 Z" fill="#b59a6a" stroke="%s" stroke-width="2"/></g>' % LN
		"selundup": return '<g transform="translate(@X @Y)"><rect x="-8" y="-4" width="26" height="20" rx="2" fill="#c9965a" stroke="%s" stroke-width="2"/><path d="M-8 4 H18" stroke="#8a5a34" stroke-width="2"/></g>' % LN
		"tiket_palsu": return '<g transform="translate(@X @Y)"><rect x="-2" y="-12" width="16" height="9" fill="#f6d36b" stroke="%s" stroke-width="1.4" transform="rotate(-20)"/><rect x="0" y="-10" width="16" height="9" fill="#f3a9a0" stroke="%s" stroke-width="1.4" transform="rotate(5)"/></g>' % [LN, LN]
		"terlarang": return '<g transform="translate(@X @Y)"><rect x="-8" y="-4" width="22" height="18" rx="3" fill="#3a3a3a" stroke="%s" stroke-width="2"/><text x="3" y="11" font-size="13" font-weight="bold" text-anchor="middle" fill="#f6d36b">!</text></g>' % LN
		"sabotase": return '<g transform="translate(@X @Y) rotate(-35)"><rect x="-2.5" y="-24" width="5" height="26" fill="#9aa4ad" stroke="%s" stroke-width="1.8"/><circle cx="0" cy="-26" r="6" fill="none" stroke="#9aa4ad" stroke-width="4"/></g>' % LN
	if kc == "gelap" and pose == "work":
		# mengendap sambil menyembunyikan tiket kosong
		return '<g transform="translate(@X @Y)"><rect x="-4" y="-10" width="18" height="11" fill="#e8e8e0" stroke="%s" stroke-width="1.6" transform="rotate(-12)"/><path d="M0 -6 L10 -8" stroke="#c9c4bc" stroke-width="1.5"/></g>' % LN
	if kc != "":
		return ""
	if pose != "work":
		if L.bag and L.role == "" and kc == "":
			return '<g transform="translate(@X @Y)"><rect x="-6" y="0" width="26" height="20" rx="4" fill="#%s" stroke="%s" stroke-width="2"/><path d="M2 0 v-6 h10 v6" fill="none" stroke="%s" stroke-width="2"/></g>' % [L.bagc, LN, LN]
		return ""
	match L.role:
		"kebersihan": return '<g transform="translate(@X @Y) rotate(30)"><rect x="-2.5" y="-8" width="5" height="70" fill="#c08a4a" stroke="%s" stroke-width="1.8"/><path d="M-11 60 L11 60 L14 78 L-14 78 Z" fill="#f6d36b" stroke="%s" stroke-width="2"/></g>' % [LN, LN]
		"teknisi": return '<g transform="translate(@X @Y) rotate(-30)"><rect x="-2.5" y="-26" width="5" height="28" fill="#9aa4ad" stroke="%s" stroke-width="1.8"/><circle cx="0" cy="-28" r="6" fill="none" stroke="#9aa4ad" stroke-width="4"/></g>' % LN
		"kondektur", "tiket": return '<g transform="translate(@X @Y)"><rect x="-6" y="-14" width="18" height="24" rx="3" fill="#fff4dc" stroke="%s" stroke-width="2"/><path d="M-2 -7 H8 M-2 -2 H8 M-2 3 H6" stroke="#9a8a7a" stroke-width="1.8"/></g>' % LN
		"keamanan": return '<g transform="translate(@X @Y)"><path d="M-6 -6 L12 -6 L10 8 L-4 8 Z" fill="#f6d36b" stroke="%s" stroke-width="1.8"/></g>' % LN
		"medis": return '<g transform="translate(@X @Y)"><rect x="-6" y="-8" width="24" height="17" rx="4" fill="#fff" stroke="%s" stroke-width="2"/><path d="M4 -5 h3 v4 h4 v3 h-4 v4 h-3 v-4 h-4 v-3 h4 Z" fill="#e0614a"/></g>' % LN
		"bagasi": return '<g transform="translate(@X @Y)"><rect x="-6" y="-10" width="26" height="20" rx="4" fill="#c0533f" stroke="%s" stroke-width="2"/><path d="M2 -10 v-5 h10 v5" fill="none" stroke="%s" stroke-width="2"/></g>' % [LN, LN]
	return '<g transform="translate(@X @Y)"><ellipse cx="6" cy="0" rx="18" ry="4" fill="#d9d2c4" stroke="%s" stroke-width="2"/><path d="M-2 -12 L10 -12 L9 -2 L-1 -2 Z" fill="#fff" stroke="%s" stroke-width="1.8"/><path d="M14 -10 L22 -10 L21 -2 L15 -2 Z" fill="#fff" stroke="%s" stroke-width="1.8"/><path d="M3 -18 q3 -4 0 -7" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round"/></g>' % [LN, LN, LN]


# ---------------------------------------------------------------- ikon kecil (gelembung pesanan, tombol)
static func icon(id: String, size := 44) -> Texture2D:
	var k := "icon|%s|%d" % [id, size]
	if _cache.has(k):
		return _cache[k]
	# menu makanan & minuman pakai gambar ilustrasi (assets/items)
	var ip := "res://assets/items/%s.png" % id
	if ResourceLoader.exists(ip):
		var src: Image = (load(ip) as Texture2D).get_image()
		if src.is_compressed(): src.decompress()
		var sc := float(size) / maxf(src.get_width(), src.get_height())
		src.resize(maxi(1, int(src.get_width() * sc)), maxi(1, int(src.get_height() * sc)), Image.INTERPOLATE_LANCZOS)
		var canvas := Image.create(size, size, false, Image.FORMAT_RGBA8)
		canvas.blit_rect(src, Rect2i(0, 0, src.get_width(), src.get_height()), Vector2i((size - src.get_width()) / 2, (size - src.get_height()) / 2))
		var it := ImageTexture.create_from_image(canvas)
		_cache[k] = it
		return it
	var b := ""
	var col := "e07a5f"
	if id.begins_with("wagon:"):
		col = id.substr(6)
		id = "wagon"
	match id:
		"kopi", "teh":
			var cc := "8a5a34" if id == "kopi" else "e3b04a"
			b = '<path d="M14 22 L46 22 L42 50 L18 50 Z" fill="#fff" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><path d="M17 26 L43 26 L42 32 L18 32 Z" fill="#%s"/><path d="M46 28 q10 2 6 12 q-3 4 -8 4" fill="none" stroke="%s" stroke-width="3.5"/><path d="M24 16 q4 -5 0 -10 M34 16 q4 -5 0 -10" fill="none" stroke="#b9a99a" stroke-width="3" stroke-linecap="round"/>' % [LN, cc, LN]
		"air": b = '<path d="M24 8 h12 v8 l6 6 v32 a4 4 0 0 1 -4 4 h-16 a4 4 0 0 1 -4 -4 v-32 l6 -6 Z" fill="#cfe8f6" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><rect x="20" y="30" width="20" height="10" fill="#6ab0e0"/>' % LN
		"roti": b = '<path d="M10 34 Q10 14 30 14 Q50 14 50 34 L50 48 L10 48 Z" fill="#e9b26a" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><path d="M20 26 l6 6 M30 24 l6 6" stroke="#b07a45" stroke-width="3" stroke-linecap="round"/>' % LN
		"nasi", "sup":
			var fc := "f2c14e" if id == "nasi" else "e9895a"
			b = '<path d="M8 30 H52 Q50 50 30 50 Q10 50 8 30 Z" fill="#fff" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><path d="M12 30 Q14 18 30 18 Q46 18 48 30 Z" fill="#%s" stroke="%s" stroke-width="3"/><circle cx="24" cy="24" r="3" fill="#e0614a"/><circle cx="36" cy="23" r="3" fill="#8cc084"/>' % [LN, fc, LN]
		"selimut": b = '<rect x="10" y="14" width="40" height="34" rx="6" fill="#9cc8ea" stroke="%s" stroke-width="3.5"/><path d="M10 26 H50 M10 36 H50" stroke="#fff" stroke-width="3"/>' % LN
		"bantal": b = '<path d="M10 18 Q30 12 50 18 Q54 31 50 44 Q30 50 10 44 Q6 31 10 18 Z" fill="#f3d6e6" stroke="%s" stroke-width="3.5"/>' % LN
		"koper": b = '<rect x="12" y="18" width="36" height="30" rx="6" fill="#c0533f" stroke="%s" stroke-width="3.5"/><path d="M24 18 v-6 h12 v6 M12 30 H48" fill="none" stroke="%s" stroke-width="3"/>' % [LN, LN]
		"obat": b = '<rect x="10" y="14" width="40" height="32" rx="6" fill="#fff" stroke="%s" stroke-width="3.5"/><path d="M26 20 h8 v7 h7 v8 h-7 v7 h-8 v-7 h-7 v-8 h7 Z" fill="#e0614a"/>' % LN
		"tiket": b = '<path d="M8 18 H52 V26 a4 4 0 0 0 0 8 V42 H8 V34 a4 4 0 0 0 0 -8 Z" fill="#f6d36b" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><path d="M22 18 V42" stroke="%s" stroke-width="2" stroke-dasharray="3 3"/>' % [LN, LN]
		"tanya": b = '<circle cx="30" cy="30" r="24" fill="#9cc8ea" stroke="%s" stroke-width="3.5"/><path d="M22 23 Q22 13 30 13 Q39 13 39 22 Q39 28 32 31 Q30 32 30 37" fill="none" stroke="%s" stroke-width="6" stroke-linecap="round"/><circle cx="30" cy="46" r="4" fill="%s"/>' % [LN, LN, LN]
		"trash": b = '<path d="M14 40 Q12 22 26 24 Q30 12 40 20 Q52 22 46 40 Z" fill="#c9b48a" stroke="%s" stroke-width="3"/><path d="M22 32 l6 4 M34 28 l4 6" stroke="#8a7a5a" stroke-width="3"/>' % LN
		"alert": b = '<circle cx="30" cy="30" r="24" fill="#e0614a" stroke="%s" stroke-width="3.5"/><rect x="26" y="12" width="8" height="24" rx="4" fill="#fff"/><circle cx="30" cy="44" r="4.5" fill="#fff"/>' % LN
		"wrench": b = '<circle cx="30" cy="30" r="24" fill="#f2b06b" stroke="%s" stroke-width="3.5"/><path d="M20 40 L36 24" stroke="%s" stroke-width="7" stroke-linecap="round"/><circle cx="38" cy="22" r="7" fill="none" stroke="%s" stroke-width="5"/>' % [LN, LN, LN]
		"star": b = '<path d="M30 6 L37 22 L54 23 L41 34 L45 51 L30 42 L15 51 L19 34 L6 23 L23 22 Z" fill="#f2a24a" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/>' % LN
		"coin": b = '<circle cx="30" cy="30" r="24" fill="#f2c14e" stroke="%s" stroke-width="3.5"/><circle cx="30" cy="30" r="15" fill="none" stroke="#c98f2e" stroke-width="3"/><rect x="24" y="24" width="12" height="12" rx="2" fill="#c98f2e"/>' % LN
		"dia": b = '<path d="M14 22 L22 10 H38 L46 22 L30 52 Z" fill="#8fd0f0" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><path d="M14 22 H46 M22 10 L30 22 L38 10 M30 22 V52" fill="none" stroke="#4a8fb8" stroke-width="2"/>' % LN
		"sun": b = '<circle cx="30" cy="30" r="13" fill="#f6d36b" stroke="%s" stroke-width="3"/><path d="M30 6 V12 M30 48 V54 M6 30 H12 M48 30 H54 M13 13 L17 17 M43 43 L47 47 M47 13 L43 17 M13 47 L17 43" stroke="#e7a93b" stroke-width="3.5" stroke-linecap="round"/>' % LN
		"moon": b = '<path d="M38 8 A22 22 0 1 0 52 40 A18 18 0 1 1 38 8 Z" fill="#f6e6a4" stroke="%s" stroke-width="3"/>' % LN
		"serve": b = '<ellipse cx="30" cy="44" rx="24" ry="6" fill="#d9d2c4" stroke="%s" stroke-width="3"/><path d="M10 42 Q10 18 30 18 Q50 18 50 42 Z" fill="#e8e8ee" stroke="%s" stroke-width="3"/><circle cx="30" cy="14" r="4" fill="#e8e8ee" stroke="%s" stroke-width="2.5"/>' % [LN, LN, LN]
		"decor": b = '<path d="M14 50 L34 26 L40 32 L18 54 Q12 56 14 50 Z" fill="#c98a52" stroke="%s" stroke-width="3" stroke-linejoin="round"/><path d="M32 24 Q36 8 54 6 Q54 24 42 34 Z" fill="#e0614a" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><circle cx="12" cy="14" r="5" fill="#f6d36b" stroke="%s" stroke-width="3"/><circle cx="24" cy="10" r="3.5" fill="#9fd08a" stroke="%s" stroke-width="2.5"/>' % [LN, LN, LN, LN]
		"broom": b = '<path d="M38 6 L26 34" stroke="#c08a4a" stroke-width="6" stroke-linecap="round"/><path d="M14 30 L36 38 L30 54 Q16 54 8 46 Z" fill="#f6d36b" stroke="%s" stroke-width="3" stroke-linejoin="round"/><circle cx="46" cy="14" r="3" fill="#9cc8ea"/><circle cx="50" cy="24" r="2" fill="#9cc8ea"/>' % LN
		"crew": b = '<circle cx="30" cy="26" r="13" fill="#f6d7bd" stroke="%s" stroke-width="3"/><path d="M16 20 L14 10 Q30 4 46 10 L44 20 Z" fill="#2f4a7a" stroke="%s" stroke-width="3"/><path d="M10 54 Q10 38 30 38 Q50 38 50 54 Z" fill="#2f4a7a" stroke="%s" stroke-width="3"/>' % [LN, LN, LN]
		"up": b = '<path d="M30 6 L52 30 H40 V54 H20 V30 H8 Z" fill="#f2b06b" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><path d="M12 54 H48" stroke="%s" stroke-width="3"/>' % [LN, LN]
		"wagon": b = '<rect x="6" y="12" width="48" height="32" rx="8" fill="#' + col + '" stroke="%s" stroke-width="3.5"/><rect x="12" y="18" width="10" height="10" rx="2" fill="#cfe8f6" stroke="%s" stroke-width="2"/><rect x="25" y="18" width="10" height="10" rx="2" fill="#cfe8f6" stroke="%s" stroke-width="2"/><rect x="38" y="18" width="10" height="10" rx="2" fill="#cfe8f6" stroke="%s" stroke-width="2"/><circle cx="18" cy="48" r="5" fill="#5a5a60" stroke="%s" stroke-width="2.5"/><circle cx="42" cy="48" r="5" fill="#5a5a60" stroke="%s" stroke-width="2.5"/>' % [LN, LN, LN, LN, LN, LN]
		"heart": b = '<path d="M30 52 L10 32 Q2 20 12 12 Q22 6 30 18 Q38 6 48 12 Q58 20 50 32 Z" fill="#f08a8a" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/>' % LN
		"plant": b = '<path d="M18 38 H42 L39 54 H21 Z" fill="#c9784a" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><path d="M30 38 Q22 26 12 24 Q16 36 30 38 Q26 22 30 8 Q36 22 30 38 Q38 26 48 24 Q44 36 30 38" fill="#7cbf6a" stroke="%s" stroke-width="3" stroke-linejoin="round"/><path d="M50 8 q2 4 0 6 M54 14 q2 4 0 6" stroke="#6ab0e0" stroke-width="3" stroke-linecap="round"/>' % [LN, LN]
		"chat": b = '<path d="M8 14 Q8 8 14 8 H46 Q52 8 52 14 V34 Q52 40 46 40 H26 L14 52 V40 Q8 40 8 34 Z" fill="#fff" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><circle cx="20" cy="24" r="3.5" fill="%s"/><circle cx="30" cy="24" r="3.5" fill="%s"/><circle cx="40" cy="24" r="3.5" fill="%s"/>' % [LN, LN, LN, LN]
		"seat": b = '<path d="M16 8 H32 Q36 8 36 12 V36 H16 Z" fill="#d9725a" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><path d="M12 36 H46 Q50 36 50 40 V44 H12 Z" fill="#d9725a" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><path d="M16 44 V54 M44 44 V54" stroke="%s" stroke-width="4" stroke-linecap="round"/>' % [LN, LN, LN]
		"guide": b = '<path d="M8 24 H34 V14 L54 30 L34 46 V36 H8 Z" fill="#8cc084" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/>' % LN
		"wave": b = '<path d="M20 54 Q10 44 12 30 L14 18 Q16 14 19 16 L20 28 L22 10 Q24 6 27 8 L28 26 L31 8 Q33 4 36 6 L36 26 L40 12 Q42 8 45 10 L42 34 L48 28 Q52 26 53 30 L42 48 Q36 56 20 54 Z" fill="#f6c7a6" stroke="%s" stroke-width="3" stroke-linejoin="round"/>' % LN
		"door": b = '<rect x="16" y="6" width="28" height="48" rx="3" fill="#c98a52" stroke="%s" stroke-width="3.5"/><rect x="21" y="12" width="18" height="14" rx="2" fill="#cfe8f6" stroke="%s" stroke-width="2.5"/><circle cx="38" cy="34" r="2.8" fill="%s"/>' % [LN, LN, LN]
		"light": b = '<path d="M30 6 Q46 6 46 22 Q46 30 38 38 V44 H22 V38 Q14 30 14 22 Q14 6 30 6 Z" fill="#ffe08a" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><rect x="22" y="44" width="16" height="8" rx="2" fill="#b9a99a" stroke="%s" stroke-width="3"/>' % [LN, LN]
		"cat": b = '<path d="M12 50 V22 L18 8 L26 20 H34 L42 8 L48 22 V50 Z" fill="#e9b26a" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><circle cx="23" cy="32" r="3" fill="%s"/><circle cx="37" cy="32" r="3" fill="%s"/><path d="M27 40 Q30 43 33 40" fill="none" stroke="%s" stroke-width="3" stroke-linecap="round"/>' % [LN, LN, LN, LN]
		"gear": b = '<circle cx="30" cy="30" r="16" fill="#cfc6b8" stroke="%s" stroke-width="4" stroke-dasharray="7 4"/><circle cx="30" cy="30" r="7" fill="#fff4dc" stroke="%s" stroke-width="3"/>' % [LN, LN]
		"dot": b = '<circle cx="30" cy="30" r="16" fill="#fff4dc" stroke="%s" stroke-width="5"/>' % LN
		"dot_on": b = '<circle cx="30" cy="30" r="18" fill="#e0614a" stroke="%s" stroke-width="5"/>' % LN
		_: b = '<circle cx="30" cy="30" r="20" fill="#ddd" stroke="%s" stroke-width="3"/>' % LN
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 60 60">%s</svg>' % [size, size, b]
	var img := Image.new()
	if img.load_svg_from_string(svg, 1.0) != OK:
		img = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var t := ImageTexture.create_from_image(img)
	_cache[k] = t
	return t
