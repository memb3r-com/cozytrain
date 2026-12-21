class_name Spr
extends RefCounted
## Karakter chibi (kepala besar, badan mungil) digambar dari SVG lalu di-cache sebagai tekstur.
## Beda dari Cozy Kost: semua orang di kereta punya seragam/aksesori sesuai perannya.

static var _cache := {}
const LN := "#5a3e2b"
static var RES := 1.6   # resolusi render; sprite di-skala 1/RES (alat sheet menaikkannya)


static func random_look(role := "", kacau := "") -> Dictionary:
	var fem := randf() < 0.5
	var age := "adult"
	var r := randf()
	if role == "" and kacau == "":
		if r < 0.12: age = "kid"
		elif r < 0.25: age = "old"
	if role != "" and D.CREW.has(role):
		var cd: Dictionary = D.CREW[role]
		if cd.get("fem", false): fem = true
		elif role == "pramugara": fem = false
	var styles := ["bob", "long", "bun", "pony"] if fem else ["short", "spiky", "side", "short"]
	if age == "old" and not fem and randf() < 0.4: styles = ["bald"]
	return {
		"skin": D.SKINS.pick_random(), "hair": ("b8b8b8" if age == "old" else D.HAIRS.pick_random()),
		"style": styles.pick_random(), "shirt": D.SHIRTS.pick_random(), "pants": D.PANTS.pick_random(),
		"fem": fem, "age": age, "glasses": (age == "old" and randf() < 0.6) or randf() < 0.12,
		"role": role, "kacau": kacau, "bag": randf() < 0.3, "bagc": D.BAGS.pick_random(),
	}


static func key(L: Dictionary) -> String:
	return "%s%s%s%s%s%s%s%s%s%s%s" % [L.skin, L.hair, L.style, L.shirt, L.pants, L.fem, L.age, L.glasses, L.role, L.kacau, L.bag]


## pose: stand | walk | sit | lie | work. face: happy | neutral | angry | sleepy
static func tex(L: Dictionary, pose: String, frame := 0, face := "happy") -> Texture2D:
	var k := "%s|%s|%d|%s" % [key(L), pose, frame, face]
	if _cache.has(k):
		return _cache[k]
	var svg := ""
	if pose == "lie":
		svg = '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="-95 -75 190 80">%s</svg>' % [roundi(190 * RES), roundi(80 * RES), _lie(L, face)]
	else:
		var body := _fig(L, pose, frame, face)
		if L.age == "kid":
			body = '<g transform="scale(0.8)">%s</g>' % body
		svg = '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="-60 -190 120 195">%s</svg>' % [roundi(120 * RES), roundi(195 * RES), body]
	var img := Image.new()
	if img.load_svg_from_string(svg, 1.0) != OK:
		img = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var t := ImageTexture.create_from_image(img)
	if _cache.size() > 600:
		_cache.clear()
	_cache[k] = t
	return t


static func _c(cx: float, cy: float, r: float, fill: String, sw := 3.0) -> String:
	return '<circle cx="%s" cy="%s" r="%s" fill="#%s" stroke="%s" stroke-width="%s"/>' % [cx, cy, r, fill, LN, sw]


static func _rr(x: float, y: float, w: float, h: float, rx: float, fill: String, sw := 3.0) -> String:
	return '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="#%s" stroke="%s" stroke-width="%s"/>' % [x, y, w, h, rx, fill, LN, sw]


static func _arm(x0: float, y0: float, x1: float, y1: float, sh: String, sk: String) -> String:
	return ('<path d="M%s %s L%s %s" stroke="%s" stroke-width="15" stroke-linecap="round"/>' % [x0, y0, x1, y1, LN]
		+ '<path d="M%s %s L%s %s" stroke="#%s" stroke-width="9.5" stroke-linecap="round"/>' % [x0, y0, x1, y1, sh]
		+ _c(x1, y1 + 3, 6, sk, 2.5))


static func _role(L: Dictionary) -> Dictionary:
	if L.role == "pemain":
		return {"uni": "e8765a", "hat": "pill", "hatc": "e8765a"}
	if L.role != "" and D.CREW.has(L.role):
		return D.CREW[L.role]
	return {}


static func _fig(L: Dictionary, pose: String, f: int, face: String) -> String:
	var sk: String = L.skin
	var rd := _role(L)
	var sh: String = rd.get("uni", L.shirt)
	var pn: String = "2f3442" if not rd.is_empty() else L.pants
	var kc: String = L.kacau
	match kc:
		"pencopet": sh = "e8e8e0"
		"gelap": sh = "8a8f98"
		"pengemis": sh = "a08a6a"
		"perusuh": sh = "3a3a44"
		"maling_koper", "sabotase": sh = "2a2a30"; pn = "1d1d22"
		"selundup": sh = "8a6a44"
		"petugas_palsu": sh = "6a4a8a"
		"terlarang": sh = "4a5a4a"
	var s := ""
	# ---- kaki
	if pose == "sit":
		s += _rr(-17, -42, 14, 24, 6, pn) + _rr(3, -42, 14, 24, 6, pn)
		s += '<ellipse cx="-10" cy="-17" rx="9" ry="5" fill="#5a4030" stroke="%s" stroke-width="2.5"/><ellipse cx="10" cy="-17" rx="9" ry="5" fill="#5a4030" stroke="%s" stroke-width="2.5"/>' % [LN, LN]
	else:
		var a := 0
		if pose == "walk": a = 15 if f == 1 else -15
		s += '<g transform="rotate(%d -10 -40)">%s<ellipse cx="-10" cy="-3" rx="9" ry="5" fill="#5a4030" stroke="%s" stroke-width="2.5"/></g>' % [a, _rr(-16, -42, 12, 40, 5, pn), LN]
		s += '<g transform="rotate(%d 10 -40)">%s<ellipse cx="10" cy="-3" rx="9" ry="5" fill="#5a4030" stroke="%s" stroke-width="2.5"/></g>' % [-a, _rr(4, -42, 12, 40, 5, pn), LN]
	# ---- tas punggung (penumpang)
	if L.bag and rd.is_empty() and kc == "":
		s += _rr(-30, -84, 18, 34, 6, L.bagc)
	# ---- lengan belakang & badan
	var swing := 0.0
	if pose == "walk": swing = 9.0 if f == 1 else -9.0
	if L.fem and rd.is_empty() and kc == "" and pose != "sit":
		s += '<path d="M-26 -50 L26 -50 L32 -34 L-32 -34 Z" fill="#%s" stroke="%s" stroke-width="3" stroke-linejoin="round"/>' % [sh, LN]
	s += _rr(-26, -88, 52, 54, 18, sh)
	# detail seragam
	if not rd.is_empty():
		if rd.has("apron"):
			s += _rr(-18, -66, 36, 34, 6, rd.apron, 2.5)
		if L.role in ["masinis", "kondektur", "tiket", "keamanan", "petugas_palsu"]:
			s += '<path d="M0 -86 L0 -40" stroke="#e8d9a8" stroke-width="2"/>' + _c(-6, -70, 2.5, "e7c25a", 1.5) + _c(-6, -56, 2.5, "e7c25a", 1.5)
		if L.role in ["pramugari", "pramugara", "pemain"]:
			s += '<path d="M-10 -88 L0 -78 L10 -88 L6 -70 L0 -76 L-6 -70 Z" fill="#f6d36b" stroke="%s" stroke-width="2"/>' % LN
		if rd.get("cross", false):
			s += '<path d="M-4 -70 h8 v-6 h-8 Z M-9 -67 h18 v-6 h-18 Z" fill="#e0614a"/>'
		if L.role == "kebersihan" or L.role == "teknisi":
			s += '<path d="M-26 -60 L26 -60" stroke="#f6e27a" stroke-width="5"/>'
		s += '<rect x="9" y="-80" width="10" height="6" rx="2" fill="#f6d36b" stroke="%s" stroke-width="1.5"/>' % LN
	else:
		match kc:
			"pencopet":
				for i in 3: s += '<path d="M-24 %d L24 %d" stroke="#3a3a44" stroke-width="5"/>' % [-78 + i * 14, -78 + i * 14]
			"pengemis":
				s += _rr(-14, -64, 14, 12, 2, "c9b48a", 2) + _rr(6, -80, 10, 10, 2, "8a7a5a", 2)
			"vandalis":
				s += _c(-10, -70, 4, "e0614a", 0) + _c(8, -58, 5, "6ab0e0", 0) + _c(12, -76, 3, "f6d36b", 0)
			"selundup":
				s += '<path d="M-26 -88 L-6 -40 M26 -88 L6 -40" stroke="%s" stroke-width="3"/>' % LN
			"petugas_palsu":
				s += _c(-6, -70, 2.5, "e7c25a", 1.5) + '<rect x="9" y="-80" width="10" height="6" rx="2" fill="#c0c0c0"/>'
			_:
				s += '<path d="M-9 -87 L0 -79 L9 -87" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="3" stroke-linecap="round"/>'
	# ---- lengan & aksesori tangan
	var tool := _tool(L, pose)
	if pose == "work":
		s += _arm(-22, -80, -32, -50, sh, sk)
		s += _arm(22, -80, 34, -98, sh, sk)
		s += tool.replace("@X", "34").replace("@Y", "-102")
	elif pose == "sit":
		s += _arm(-22, -80, -26, -50, sh, sk) + _arm(22, -80, 26, -50, sh, sk)
	else:
		s += _arm(-22, -80, -30 - swing * 0.4, -48 + absf(swing) * 0.2, sh, sk)
		s += _arm(22, -80, 30 + swing * 0.4, -48 + absf(swing) * 0.2, sh, sk)
		if tool != "":
			s += tool.replace("@X", str(30 + swing * 0.4)).replace("@Y", "-46")
	# ---- kepala
	s += _head(L, face)
	return s


static func _tool(L: Dictionary, pose: String) -> String:
	var kc: String = L.kacau
	match kc:
		"pengamen": return '<g transform="translate(@X @Y) rotate(-30)"><ellipse cx="0" cy="8" rx="13" ry="16" fill="#d9a05a" stroke="%s" stroke-width="2.5"/><circle cx="0" cy="8" r="4" fill="#5a3e2b"/><rect x="-3" y="-34" width="6" height="30" fill="#8a5a34" stroke="%s" stroke-width="2"/></g>' % [LN, LN]
		"asongan": return '<g transform="translate(-6 -60)"><rect x="-30" y="0" width="60" height="16" rx="3" fill="#d9a46a" stroke="%s" stroke-width="2.5"/><rect x="-24" y="-8" width="10" height="10" fill="#e0614a"/><rect x="-8" y="-9" width="10" height="11" fill="#6ab0e0"/><rect x="8" y="-7" width="12" height="9" fill="#f6d36b"/></g>' % LN
		"pengemis": return '<g transform="translate(@X @Y)"><path d="M-8 0 L8 0 L6 12 L-6 12 Z" fill="#c9c9c0" stroke="%s" stroke-width="2"/></g>' % LN
		"pemabuk": return '<g transform="translate(@X @Y) rotate(20)"><rect x="-5" y="-22" width="10" height="26" rx="3" fill="#6a9a5a" stroke="%s" stroke-width="2"/><rect x="-2.5" y="-30" width="5" height="9" fill="#6a9a5a" stroke="%s" stroke-width="1.5"/></g>' % [LN, LN]
		"ribut": return ""
		"vandalis": return '<g transform="translate(@X @Y)"><rect x="-6" y="-20" width="12" height="22" rx="3" fill="#e0614a" stroke="%s" stroke-width="2"/><rect x="-3" y="-26" width="6" height="6" fill="#ddd"/></g>' % LN
		"maling_koper": return '<g transform="translate(@X @Y)"><path d="M-12 -4 Q0 -14 12 -4 L14 22 L-14 22 Z" fill="#b59a6a" stroke="%s" stroke-width="2.5"/></g>' % LN
		"selundup": return '<g transform="translate(@X @Y)"><rect x="-16" y="-6" width="30" height="24" rx="2" fill="#c9965a" stroke="%s" stroke-width="2.5"/><path d="M-16 4 H14" stroke="#8a5a34" stroke-width="2"/></g>' % LN
		"tiket_palsu": return '<g transform="translate(@X @Y)"><rect x="-4" y="-14" width="18" height="10" fill="#f6d36b" stroke="%s" stroke-width="1.5" transform="rotate(-20)"/><rect x="-2" y="-12" width="18" height="10" fill="#f3a9a0" stroke="%s" stroke-width="1.5" transform="rotate(5)"/></g>' % [LN, LN]
		"terlarang": return '<g transform="translate(@X @Y)"><rect x="-14" y="-4" width="26" height="22" rx="3" fill="#3a3a3a" stroke="%s" stroke-width="2.5"/><text x="-1" y="14" font-size="16" font-weight="bold" text-anchor="middle" fill="#f6d36b">!</text></g>' % LN
		"sabotase": return '<g transform="translate(@X @Y) rotate(-35)"><rect x="-3" y="-28" width="6" height="30" fill="#9aa4ad" stroke="%s" stroke-width="2"/><circle cx="0" cy="-30" r="7" fill="none" stroke="#9aa4ad" stroke-width="5"/></g>' % LN
	if pose != "work":
		return ""
	match L.role:
		"kebersihan": return '<g transform="translate(@X @Y) rotate(25)"><rect x="-3" y="-10" width="6" height="80" fill="#c08a4a" stroke="%s" stroke-width="2"/><path d="M-14 70 L14 70 L18 92 L-18 92 Z" fill="#f6d36b" stroke="%s" stroke-width="2.5"/></g>' % [LN, LN]
		"teknisi": return '<g transform="translate(@X @Y) rotate(-30)"><rect x="-3" y="-30" width="6" height="32" fill="#9aa4ad" stroke="%s" stroke-width="2"/><circle cx="0" cy="-32" r="7" fill="none" stroke="#9aa4ad" stroke-width="5"/></g>' % LN
		"kondektur", "tiket": return '<g transform="translate(@X @Y)"><rect x="-12" y="-16" width="22" height="28" rx="3" fill="#fff4dc" stroke="%s" stroke-width="2.5"/><path d="M-7 -8 H5 M-7 -2 H5 M-7 4 H2" stroke="#9a8a7a" stroke-width="2"/></g>' % LN
		"keamanan": return '<g transform="translate(@X @Y)"><path d="M-10 -6 L10 -6 L8 10 L-8 10 Z" fill="#f6d36b" stroke="%s" stroke-width="2"/></g>' % LN
		"medis": return '<g transform="translate(@X @Y)"><rect x="-14" y="-10" width="28" height="20" rx="4" fill="#fff" stroke="%s" stroke-width="2.5"/><path d="M-2 -6 h4 v4 h4 v4 h-4 v4 h-4 v-4 h-4 v-4 h4 Z" fill="#e0614a"/></g>' % LN
		"bagasi": return '<g transform="translate(@X @Y)"><rect x="-16" y="-12" width="30" height="24" rx="5" fill="#c0533f" stroke="%s" stroke-width="2.5"/><path d="M-6 -12 v-6 h10 v6" fill="none" stroke="%s" stroke-width="2.5"/></g>' % [LN, LN]
	# baki dengan cangkir (pelayan, barista, koki, pemain)
	return '<g transform="translate(@X @Y)"><ellipse cx="0" cy="0" rx="20" ry="5" fill="#d9d2c4" stroke="%s" stroke-width="2.5"/><path d="M-8 -14 L8 -14 L6 -2 L-6 -2 Z" fill="#fff" stroke="%s" stroke-width="2"/><path d="M-3 -22 q3 -4 0 -8" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round"/></g>' % [LN, LN]


static func _head(L: Dictionary, face: String, ox := 0.0, oy := 0.0) -> String:
	var sk: String = L.skin
	var hr: String = L.hair
	var kc: String = L.kacau
	var rd := _role(L)
	var s := '<g transform="translate(%s %s)">' % [ox, oy]
	var st: String = L.style
	if kc in ["gelap"]:
		st = "hood"
	# rambut belakang
	match st:
		"long": s += '<path d="M-38 -128 Q-44 -80 -30 -84 L30 -84 Q44 -80 38 -128 Z" fill="#%s" stroke="%s" stroke-width="3"/>' % [hr, LN]
		"pony": s += '<path d="M28 -140 Q56 -120 40 -92 Q34 -110 26 -118 Z" fill="#%s" stroke="%s" stroke-width="3"/>' % [hr, LN]
		"hood": s += _c(0, -122, 42, "7a808a")
	s += '<ellipse cx="-35" cy="-118" rx="6" ry="8" fill="#%s" stroke="%s" stroke-width="2.5"/><ellipse cx="35" cy="-118" rx="6" ry="8" fill="#%s" stroke="%s" stroke-width="2.5"/>' % [sk, LN, sk, LN]
	s += _c(0, -122, 35, sk)
	# rambut depan
	match st:
		"short": s += '<path d="M-35 -124 Q-36 -160 0 -160 Q36 -160 35 -124 Q24 -140 0 -138 Q-20 -140 -35 -124 Z" fill="#%s" stroke="%s" stroke-width="3" stroke-linejoin="round"/>' % [hr, LN]
		"spiky": s += '<path d="M-36 -122 L-34 -148 L-22 -142 L-16 -162 L-4 -148 L6 -164 L14 -148 L28 -158 L28 -142 L37 -124 Q20 -138 0 -136 Q-20 -138 -36 -122 Z" fill="#%s" stroke="%s" stroke-width="3" stroke-linejoin="round"/>' % [hr, LN]
		"side": s += '<path d="M-35 -120 Q-38 -160 4 -160 Q38 -158 35 -122 Q30 -134 12 -142 Q-6 -132 -35 -120 Z" fill="#%s" stroke="%s" stroke-width="3" stroke-linejoin="round"/>' % [hr, LN]
		"bob", "long": s += '<path d="M-37 -100 Q-44 -162 0 -160 Q44 -162 37 -100 L30 -100 Q30 -128 14 -136 Q-6 -126 -30 -128 L-30 -100 Z" fill="#%s" stroke="%s" stroke-width="3" stroke-linejoin="round"/>' % [hr, LN]
		"bun": s += _c(0, -162, 14, hr) + '<path d="M-36 -116 Q-40 -160 0 -158 Q40 -160 36 -116 Q30 -138 0 -138 Q-30 -138 -36 -116 Z" fill="#%s" stroke="%s" stroke-width="3" stroke-linejoin="round"/>' % [hr, LN]
		"pony": s += '<path d="M-36 -118 Q-40 -160 0 -158 Q40 -160 36 -118 Q26 -138 -4 -136 Q-24 -134 -36 -118 Z" fill="#%s" stroke="%s" stroke-width="3" stroke-linejoin="round"/>' % [hr, LN]
		"bald": s += '<path d="M-35 -118 Q-38 -134 -30 -136 M35 -118 Q38 -134 30 -136" fill="none" stroke="#%s" stroke-width="7" stroke-linecap="round"/>' % hr
		"hood": s += '<path d="M-42 -112 Q-46 -168 0 -166 Q46 -168 42 -112 Q36 -150 0 -150 Q-36 -150 -42 -112 Z" fill="#7a808a" stroke="%s" stroke-width="3"/>' % LN
	# wajah
	var ey := -118.0
	match face:
		"sleepy": s += '<path d="M-17 %s q5 4 10 0 M7 %s q5 4 10 0" fill="none" stroke="%s" stroke-width="3" stroke-linecap="round"/>' % [ey, ey, LN]
		_:
			s += '<ellipse cx="-12" cy="%s" rx="4" ry="5.5" fill="#3a2a20"/><ellipse cx="12" cy="%s" rx="4" ry="5.5" fill="#3a2a20"/>' % [ey, ey]
			s += '<circle cx="-10.5" cy="%s" r="1.6" fill="#fff"/><circle cx="13.5" cy="%s" r="1.6" fill="#fff"/>' % [ey - 2, ey - 2]
	if face == "angry" or kc in ["perusuh", "sabotase", "pencopet", "maling_koper"]:
		s += '<path d="M-20 -130 L-6 -125 M20 -130 L6 -125" stroke="%s" stroke-width="3.5" stroke-linecap="round"/>' % LN
	if kc != "sabotase":
		var bl := "e0614a" if kc == "pemabuk" else "f39a8a"
		s += '<ellipse cx="-21" cy="-106" rx="6" ry="3.5" fill="#%s" opacity="%s"/><ellipse cx="21" cy="-106" rx="6" ry="3.5" fill="#%s" opacity="%s"/>' % [bl, ".8" if kc == "pemabuk" else ".55", bl, ".8" if kc == "pemabuk" else ".55"]
	match face:
		"angry": s += '<path d="M-6 -100 Q0 -106 6 -100" fill="none" stroke="%s" stroke-width="3" stroke-linecap="round"/>' % LN
		"neutral": s += '<path d="M-5 -103 H5" stroke="%s" stroke-width="3" stroke-linecap="round"/>' % LN
		_:
			if kc == "ribut": s += '<ellipse cx="0" cy="-101" rx="6" ry="5" fill="#7a3a2a" stroke="%s" stroke-width="2"/>' % LN
			else: s += '<path d="M-6 -104 Q0 -98 6 -104" fill="none" stroke="%s" stroke-width="3" stroke-linecap="round"/>' % LN
	if L.glasses:
		s += '<circle cx="-12" cy="-118" r="9" fill="none" stroke="%s" stroke-width="2.5"/><circle cx="12" cy="-118" r="9" fill="none" stroke="%s" stroke-width="2.5"/><path d="M-3 -118 H3" stroke="%s" stroke-width="2.5"/>' % [LN, LN, LN]
	# aksesori wajah pengacau
	match kc:
		"pencopet": s += '<rect x="-26" y="-125" width="52" height="12" rx="6" fill="#2a2a30"/><circle cx="-12" cy="-119" r="3" fill="#fff"/><circle cx="12" cy="-119" r="3" fill="#fff"/>'
		"tiket_palsu", "terlarang": s += '<rect x="-25" y="-126" width="21" height="14" rx="5" fill="#1d1d22"/><rect x="4" y="-126" width="21" height="14" rx="5" fill="#1d1d22"/><path d="M-4 -120 H4" stroke="#1d1d22" stroke-width="3"/>'
		"sabotase": s += '<path d="M-35 -110 Q-38 -160 0 -160 Q38 -160 35 -110 L35 -100 Q0 -90 -35 -100 Z" fill="#2a2a30" stroke="%s" stroke-width="3"/><rect x="-24" y="-126" width="48" height="16" rx="8" fill="#%s"/><circle cx="-11" cy="-118" r="4" fill="#3a2a20"/><circle cx="11" cy="-118" r="4" fill="#3a2a20"/>' % [LN, sk]
		"perusuh": s += '<path d="M-36 -134 Q0 -150 36 -134 L36 -126 Q0 -140 -36 -126 Z" fill="#e0614a" stroke="%s" stroke-width="2.5"/>' % LN
		"petugas_palsu": s += '<path d="M-12 -108 Q-6 -112 0 -108 Q6 -112 12 -108" fill="none" stroke="#3a2a20" stroke-width="4" stroke-linecap="round"/>'
		"ribut": s += '<rect x="30" y="-132" width="10" height="20" rx="3" fill="#3a3a44" stroke="%s" stroke-width="2"/>' % LN
	# topi
	var hat: String = rd.get("hat", "none")
	var hc: String = rd.get("hatc", "2f4a7a")
	match kc:
		"pencopet", "maling_koper": hat = "beanie"; hc = "2a2a30"
		"pengamen", "vandalis": hat = "cap"; hc = "e07a5f" if kc == "pengamen" else "4a7fa8"
		"asongan": hat = "none"
		"petugas_palsu": hat = "peak"; hc = "6a4a8a"
		"selundup": hat = "fedora"; hc = "6b4a35"
	match hat:
		"cap": s += '<path d="M-34 -138 Q-34 -166 0 -166 Q34 -166 34 -138 Z" fill="#%s" stroke="%s" stroke-width="3"/><path d="M-6 -138 Q26 -140 44 -132 Q30 -128 -6 -132 Z" fill="#%s" stroke="%s" stroke-width="2.5"/>' % [hc, LN, hc, LN]
		"peak": s += '<path d="M-36 -140 L-40 -160 Q0 -172 40 -160 L36 -140 Z" fill="#%s" stroke="%s" stroke-width="3" stroke-linejoin="round"/><path d="M-36 -142 H36" stroke="#e7c25a" stroke-width="4"/><path d="M-30 -140 Q0 -128 30 -140" fill="#2a2a30" stroke="%s" stroke-width="2.5"/>' % [hc, LN, LN]
		"pill": s += '<rect x="-18" y="-168" width="36" height="16" rx="5" fill="#%s" stroke="%s" stroke-width="2.5" transform="rotate(-8 0 -160)"/><path d="M-30 -86 Q0 -74 30 -86" fill="none" stroke="#f6d36b" stroke-width="6" stroke-linecap="round"/>' % [hc, LN]
		"chef": s += '<path d="M-26 -144 Q-40 -170 -18 -176 Q-10 -196 6 -184 Q26 -194 30 -172 Q44 -164 26 -144 Z" fill="#fff" stroke="%s" stroke-width="3" stroke-linejoin="round"/><rect x="-26" y="-150" width="52" height="12" rx="4" fill="#fff" stroke="%s" stroke-width="2.5"/>' % [LN, LN]
		"beanie": s += '<path d="M-36 -132 Q-38 -170 0 -170 Q38 -170 36 -132 Z" fill="#%s" stroke="%s" stroke-width="3"/><rect x="-37" y="-140" width="74" height="10" rx="4" fill="#%s" stroke="%s" stroke-width="2.5"/>' % [hc, LN, hc, LN]
		"beret": s += '<ellipse cx="-6" cy="-152" rx="36" ry="14" fill="#%s" stroke="%s" stroke-width="3" transform="rotate(-10 0 -152)"/>' % [hc, LN]
		"helmet": s += '<path d="M-38 -134 Q-38 -172 0 -172 Q38 -172 38 -134 Z" fill="#%s" stroke="%s" stroke-width="3"/><rect x="-42" y="-138" width="84" height="8" rx="4" fill="#%s" stroke="%s" stroke-width="2.5"/>' % [hc, LN, hc, LN]
		"nurse": s += '<path d="M-22 -150 L-18 -168 L18 -168 L22 -150 Z" fill="#fff" stroke="%s" stroke-width="2.5"/><path d="M-2 -165 h4 v4 h4 v4 h-4 v4 h-4 v-4 h-4 v-4 h4 Z" fill="#e0614a"/>' % LN
		"fedora": s += '<path d="M-48 -140 Q0 -132 48 -140 Q40 -146 26 -146 L22 -168 Q0 -176 -22 -168 L-26 -146 Q-40 -146 -48 -140 Z" fill="#%s" stroke="%s" stroke-width="3" stroke-linejoin="round"/>' % [hc, LN]
	s += '</g>'
	return s


static func _lie(L: Dictionary, face: String) -> String:
	# tidur menyamping di ranjang susun: kepala di kiri, selimut menutup badan
	var s := '<g transform="rotate(-90 -40 -30) translate(-40 92)">' + _head(L, face) + '</g>'
	s += '<path d="M-48 -44 Q10 -58 86 -44 L88 -4 L-50 -4 Z" fill="#9cc8ea" stroke="%s" stroke-width="3" stroke-linejoin="round"/>' % LN
	s += '<path d="M-30 -30 Q20 -40 80 -30" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="3"/>'
	return s


# ---------------------------------------------------------------- ikon kecil (gelembung pesanan, tombol)
static func icon(id: String, size := 44) -> Texture2D:
	var k := "icon|%s|%d" % [id, size]
	if _cache.has(k):
		return _cache[k]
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
		"trash": b = '<path d="M14 40 Q12 22 26 24 Q30 12 40 20 Q52 22 46 40 Z" fill="#c9b48a" stroke="%s" stroke-width="3"/><path d="M22 32 l6 4 M34 28 l4 6" stroke="#8a7a5a" stroke-width="3"/>' % LN
		"alert": b = '<circle cx="30" cy="30" r="24" fill="#e0614a" stroke="%s" stroke-width="3.5"/><rect x="26" y="12" width="8" height="24" rx="4" fill="#fff"/><circle cx="30" cy="44" r="4.5" fill="#fff"/>' % LN
		"wrench": b = '<circle cx="30" cy="30" r="24" fill="#f2b06b" stroke="%s" stroke-width="3.5"/><path d="M20 40 L36 24" stroke="%s" stroke-width="7" stroke-linecap="round"/><circle cx="38" cy="22" r="7" fill="none" stroke="%s" stroke-width="5"/>' % [LN, LN, LN]
		"star": b = '<path d="M30 6 L37 22 L54 23 L41 34 L45 51 L30 42 L15 51 L19 34 L6 23 L23 22 Z" fill="#f2a24a" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/>' % LN
		"coin": b = '<circle cx="30" cy="30" r="24" fill="#f2c14e" stroke="%s" stroke-width="3.5"/><circle cx="30" cy="30" r="15" fill="none" stroke="#c98f2e" stroke-width="3"/><rect x="24" y="24" width="12" height="12" rx="2" fill="#c98f2e"/>' % LN
		"dia": b = '<path d="M14 22 L22 10 H38 L46 22 L30 52 Z" fill="#8fd0f0" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><path d="M14 22 H46 M22 10 L30 22 L38 10 M30 22 V52" fill="none" stroke="#4a8fb8" stroke-width="2"/>' % LN
		"sun": b = '<circle cx="30" cy="30" r="13" fill="#f6d36b" stroke="%s" stroke-width="3"/><path d="M30 6 V12 M30 48 V54 M6 30 H12 M48 30 H54 M13 13 L17 17 M43 43 L47 47 M47 13 L43 17 M13 47 L17 43" stroke="#e7a93b" stroke-width="3.5" stroke-linecap="round"/>' % LN
		"moon": b = '<path d="M38 8 A22 22 0 1 0 52 40 A18 18 0 1 1 38 8 Z" fill="#f6e6a4" stroke="%s" stroke-width="3"/>' % LN
		"serve": b = '<ellipse cx="30" cy="44" rx="24" ry="6" fill="#d9d2c4" stroke="%s" stroke-width="3"/><path d="M10 42 Q10 18 30 18 Q50 18 50 42 Z" fill="#e8e8ee" stroke="%s" stroke-width="3"/><circle cx="30" cy="14" r="4" fill="#e8e8ee" stroke="%s" stroke-width="2.5"/>' % [LN, LN, LN]
		"broom": b = '<path d="M38 6 L26 34" stroke="#c08a4a" stroke-width="6" stroke-linecap="round"/><path d="M14 30 L36 38 L30 54 Q16 54 8 46 Z" fill="#f6d36b" stroke="%s" stroke-width="3" stroke-linejoin="round"/><circle cx="46" cy="14" r="3" fill="#9cc8ea"/><circle cx="50" cy="24" r="2" fill="#9cc8ea"/>' % LN
		"crew": b = '<circle cx="30" cy="26" r="13" fill="#f6d7bd" stroke="%s" stroke-width="3"/><path d="M16 20 L14 10 Q30 4 46 10 L44 20 Z" fill="#2f4a7a" stroke="%s" stroke-width="3"/><path d="M10 54 Q10 38 30 38 Q50 38 50 54 Z" fill="#2f4a7a" stroke="%s" stroke-width="3"/>' % [LN, LN, LN]
		"up": b = '<path d="M30 6 L52 30 H40 V54 H20 V30 H8 Z" fill="#f2b06b" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/><path d="M12 54 H48" stroke="%s" stroke-width="3"/>' % [LN, LN]
		"wagon": b = '<rect x="6" y="12" width="48" height="32" rx="8" fill="#' + col + '" stroke="%s" stroke-width="3.5"/><rect x="12" y="18" width="10" height="10" rx="2" fill="#cfe8f6" stroke="%s" stroke-width="2"/><rect x="25" y="18" width="10" height="10" rx="2" fill="#cfe8f6" stroke="%s" stroke-width="2"/><rect x="38" y="18" width="10" height="10" rx="2" fill="#cfe8f6" stroke="%s" stroke-width="2"/><circle cx="18" cy="48" r="5" fill="#5a5a60" stroke="%s" stroke-width="2.5"/><circle cx="42" cy="48" r="5" fill="#5a5a60" stroke="%s" stroke-width="2.5"/>' % [LN, LN, LN, LN, LN, LN]
		"heart": b = '<path d="M30 52 L10 32 Q2 20 12 12 Q22 6 30 18 Q38 6 48 12 Q58 20 50 32 Z" fill="#f08a8a" stroke="%s" stroke-width="3.5" stroke-linejoin="round"/>' % LN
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
