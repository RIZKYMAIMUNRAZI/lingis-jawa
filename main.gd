extends Node2D
# BHASKARA: PUSAKA GUNUNG - game aksi 2D ringan (Godot 4.x)
# Semua grafis digambar lewat kode, tanpa aset eksternal.

const W := 960.0
const H := 540.0
var ARENA := Rect2(30, 50, 900, 430)

enum S { MENU, STORY, PLAY, LOSE, WIN }

var STORY_TEXT := [
	"BABAK 1 - KEHILANGAN\n\nBhaskara, pendekar tua yang pernah ditakuti,\nhidup menyepi di hutan. Suatu malam makhluk dari gunung\nmenyerang desanya dan merampas pusaka keluarganya.\n\nBertahanlah dan lindungi sisa desa!",
	"BABAK 2 - PERJALANAN\n\nJejak penyerang mengarah ke rawa.\nPenjaga rawa menghadang di jalan.\n\nKalahkan dia dan rebut kembali kekuatanmu.",
	"BABAK 3 - PERTARUNGAN TERAKHIR\n\nDi puncak gunung, Raja Bayangan menunggu.\n\nIni pertarungan terakhir untuk menebus masa lalu.",
]
var END_TEXT := "TAMAT\n\nPusaka kembali, desa selamat.\nBhaskara akhirnya berdamai dengan masa lalunya.\n\nSentuh layar untuk kembali ke menu."
var LEVEL_NAMES := ["Hutan", "Rawa", "Puncak Gunung"]

var state: int = S.MENU
var level := 0
var tap_cd := 0.0
var elapsed := 0.0
var clear_t := 0.0
var banner := ""
var banner_t := 0.0
var shake := 0.0

var queue: Array = []
var enemies: Array = []
var fx: Array = []
var decor: Array = []

# pemain
var ppos := Vector2(480, 300)
var pvel := Vector2.ZERO
var face := Vector2.RIGHT
var hp := 100.0
var stamina := 100.0
var atk_t := 0.0
var atk_dur := 0.3
var atk_hit_at := 0.15
var atk_kind := "light"
var atk_done := true
var combo := 0
var combo_t := 0.0
var lunge := 0.0
var dodge_t := 0.0
var dodge_dir := Vector2.RIGHT
var inv := 0.0
var blocking := false
var buffer := ""
var buffer_t := 0.0

# sentuhan
var stick_id := -1
var stick_center := Vector2(130, 410)
var stick_vec := Vector2.ZERO
var block_id := -1
var buttons := {}


func _ready() -> void:
	randomize()
	buttons = {
		"light": {"p": Vector2(860, 440), "r": 42.0, "t": "Ringan"},
		"heavy": {"p": Vector2(760, 470), "r": 40.0, "t": "Berat"},
		"dodge": {"p": Vector2(880, 335), "r": 38.0, "t": "Dodge"},
		"block": {"p": Vector2(770, 365), "r": 38.0, "t": "Blok"},
	}
	for i in 24:
		decor.append(Vector3(randf_range(40, 920), randf_range(60, 470), randf_range(2, 6)))


# ---------------------------------------------------------------- INPUT
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			on_press(event.index, event.position)
		else:
			on_release(event.index)
	elif event is InputEventScreenDrag:
		if event.index == stick_id:
			stick_vec = ((event.position - stick_center) / 60.0).limit_length(1.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		if state != S.PLAY:
			advance()
		else:
			match event.keycode:
				KEY_J:
					queue_action("light")
				KEY_K:
					queue_action("heavy")
				KEY_SPACE:
					queue_action("dodge")


func on_press(idx: int, pos: Vector2) -> void:
	if state != S.PLAY:
		advance()
		return
	for bname in buttons:
		var b = buttons[bname]
		if pos.distance_to(b["p"]) <= b["r"] + 12.0:
			if bname == "block":
				block_id = idx
			else:
				queue_action(bname)
			return
	if pos.x < W * 0.55 and stick_id == -1:
		stick_id = idx
		stick_center = pos
		stick_vec = Vector2.ZERO


func on_release(idx: int) -> void:
	if idx == stick_id:
		stick_id = -1
		stick_vec = Vector2.ZERO
	if idx == block_id:
		block_id = -1


func queue_action(a: String) -> void:
	if a == "dodge":
		start_dodge()
	else:
		buffer = a
		buffer_t = 0.3


func move_input() -> Vector2:
	var v := Vector2.ZERO
	if stick_id != -1 and stick_vec.length() > 0.2:
		v = stick_vec
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1.0
	return v.limit_length(1.0)


# ---------------------------------------------------------------- ALUR GAME
func advance() -> void:
	if tap_cd > 0.0:
		return
	tap_cd = 0.4
	match state:
		S.MENU:
			level = 0
			hp = 100.0
			state = S.STORY
		S.STORY:
			build_level(level)
			state = S.PLAY
		S.LOSE:
			hp = 100.0
			build_level(level)
			state = S.PLAY
		S.WIN:
			state = S.MENU


func build_level(n: int) -> void:
	enemies.clear()
	queue.clear()
	fx.clear()
	elapsed = 0.0
	clear_t = 0.0
	stamina = 100.0
	ppos = Vector2(480, 300)
	pvel = Vector2.ZERO
	atk_t = 0.0
	dodge_t = 0.0
	inv = 0.0
	combo = 0
	combo_t = 0.0
	buffer = ""
	stick_id = -1
	block_id = -1
	stick_vec = Vector2.ZERO
	match n:
		0:
			for i in 4:
				queue.append({"t": i * 2.5, "k": "grunt"})
		1:
			for i in 5:
				queue.append({"t": i * 2.2, "k": "grunt"})
			queue.append({"t": 9.0, "k": "mini"})
		2:
			queue.append({"t": 0.5, "k": "boss"})
			queue.append({"t": 4.0, "k": "grunt"})
			queue.append({"t": 8.0, "k": "grunt"})


func finish_level() -> void:
	clear_t = 0.0
	level += 1
	if level >= 3:
		state = S.WIN
	else:
		hp = min(100.0, hp + 35.0)
		state = S.STORY


func make_enemy(kind: String) -> Dictionary:
	var e := {"kind": kind, "vel": Vector2.ZERO, "cd": 1.0, "wind": 0.0, "stun": 0.0, "phase": 0, "flash": 0.0}
	var corners := [
		Vector2(ARENA.position.x + 30, ARENA.position.y + 30),
		Vector2(ARENA.end.x - 30, ARENA.position.y + 30),
		Vector2(ARENA.position.x + 30, ARENA.end.y - 30),
		Vector2(ARENA.end.x - 30, ARENA.end.y - 30),
	]
	e["pos"] = corners[randi() % 4]
	match kind:
		"grunt":
			e["hp"] = 40.0; e["max"] = 40.0; e["speed"] = 90.0; e["dmg"] = 8.0
			e["r"] = 16.0; e["range"] = 34.0; e["windup"] = 0.5; e["rcd"] = 1.4
		"mini":
			e["hp"] = 140.0; e["max"] = 140.0; e["speed"] = 80.0; e["dmg"] = 18.0
			e["r"] = 26.0; e["range"] = 50.0; e["windup"] = 0.7; e["rcd"] = 1.6
		_:
			e["hp"] = 360.0; e["max"] = 360.0; e["speed"] = 75.0; e["dmg"] = 24.0
			e["r"] = 38.0; e["range"] = 62.0; e["windup"] = 0.8; e["rcd"] = 1.5
	return e


# ---------------------------------------------------------------- UPDATE
func _process(delta: float) -> void:
	tap_cd = max(0.0, tap_cd - delta)
	banner_t = max(0.0, banner_t - delta)
	shake = max(0.0, shake - 30.0 * delta)
	position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake
	if state == S.PLAY:
		update_play(delta)
	for f in fx:
		f["t"] -= delta
	fx = fx.filter(func(f): return f["t"] > 0.0)
	queue_redraw()


func update_play(delta: float) -> void:
	elapsed += delta
	while queue.size() > 0 and queue[0]["t"] <= elapsed:
		enemies.append(make_enemy(queue[0]["k"]))
		queue.remove_at(0)

	blocking = (block_id != -1 or Input.is_key_pressed(KEY_L)) and atk_t <= 0.0 and dodge_t <= 0.0
	inv = max(0.0, inv - delta)
	combo_t = max(0.0, combo_t - delta)
	buffer_t = max(0.0, buffer_t - delta)

	var mv := move_input()
	if mv.length() > 0.2 and atk_t <= 0.0 and dodge_t <= 0.0:
		face = mv.normalized()

	if dodge_t > 0.0:
		dodge_t -= delta
		ppos += dodge_dir * 520.0 * delta
	elif atk_t > 0.0:
		atk_t -= delta
		ppos += face * lunge * delta
		lunge = max(0.0, lunge - 900.0 * delta)
		if not atk_done and atk_t <= atk_hit_at:
			atk_done = true
			do_hit()
		if atk_t <= 0.0 and atk_kind == "light":
			combo_t = 0.45
	else:
		var spd := 110.0 if blocking else 230.0
		ppos += mv * spd * delta
		if buffer != "" and buffer_t > 0.0:
			var k := buffer
			buffer = ""
			start_attack(k)
		stamina = min(100.0, stamina + (14.0 if blocking else 30.0) * delta)

	ppos += pvel * delta
	pvel = pvel.move_toward(Vector2.ZERO, 900.0 * delta)
	ppos = Vector2(
		clampf(ppos.x, ARENA.position.x + 14.0, ARENA.end.x - 14.0),
		clampf(ppos.y, ARENA.position.y + 14.0, ARENA.end.y - 14.0))

	update_enemies(delta)

	if queue.is_empty() and enemies.is_empty():
		clear_t += delta
		if clear_t > 1.5:
			finish_level()
	else:
		clear_t = 0.0


func aim_assist() -> void:
	if move_input().length() >= 0.2:
		return
	var best = null
	var bd := 170.0
	for e in enemies:
		var d: float = ppos.distance_to(e["pos"])
		if d < bd:
			bd = d
			best = e
	if best != null:
		face = (best["pos"] - ppos).normalized()


func start_attack(kind: String) -> void:
	var cost := 8.0 if kind == "light" else 22.0
	if stamina < cost * 0.5:
		return
	stamina = max(0.0, stamina - cost)
	aim_assist()
	atk_kind = kind
	atk_done = false
	if kind == "light":
		combo = combo + 1 if combo_t > 0.0 else 1
		if combo > 3:
			combo = 1
		atk_dur = 0.26
		atk_hit_at = 0.13
		lunge = 180.0
	else:
		combo = 0
		atk_dur = 0.55
		atk_hit_at = 0.27
		lunge = 120.0
	atk_t = atk_dur


func start_dodge() -> void:
	if state != S.PLAY or dodge_t > 0.0 or stamina < 15.0:
		return
	stamina -= 15.0
	var mv := move_input()
	dodge_dir = mv.normalized() if mv.length() > 0.2 else face
	dodge_t = 0.22
	inv = max(inv, 0.3)
	atk_t = 0.0
	buffer = ""


func do_hit() -> void:
	var heavy := atk_kind == "heavy"
	var dmg := 28.0 if heavy else (18.0 if combo == 3 else 10.0)
	var rng := 95.0 if heavy else (82.0 if combo == 3 else 70.0)
	var cos_a := 0.1 if heavy else (0.2 if combo == 3 else 0.5)
	var kb := 420.0 if heavy else 170.0
	var hit_any := false
	for e in enemies:
		var d: Vector2 = e["pos"] - ppos
		var dist := d.length()
		if dist <= rng + e["r"] and (dist < e["r"] + 12.0 or face.dot(d.normalized()) >= cos_a):
			hit_any = true
			e["hp"] -= dmg
			e["flash"] = 0.15
			var big: bool = e["kind"] != "grunt"
			e["vel"] += d.normalized() * kb * (0.25 if big else 1.0)
			e["stun"] = (0.35 if heavy else 0.18) * (0.3 if big else 1.0)
			if heavy and not big:
				e["wind"] = 0.0
				e["cd"] = 0.7
	fx.append({"p": ppos, "a": face.angle(), "w": acos(cos_a), "r": rng, "t": 0.18,
		"c": Color(1.0, 0.85, 0.4) if heavy else Color(1, 1, 1)})
	if hit_any:
		shake = 8.0 if heavy else 4.0
		Input.vibrate_handheld(25)
	enemies = enemies.filter(func(en): return en["hp"] > 0.0)


func update_enemies(delta: float) -> void:
	for i in enemies.size():
		var e = enemies[i]
		e["flash"] = max(0.0, e["flash"] - delta)
		e["pos"] += e["vel"] * delta
		e["vel"] = e["vel"].move_toward(Vector2.ZERO, 900.0 * delta)
		if e["kind"] == "boss":
			boss_phase(e)
		if e["stun"] > 0.0:
			e["stun"] -= delta
			continue
		var to_p: Vector2 = ppos - e["pos"]
		var dist := to_p.length()
		var pm: float = 1.0 + 0.3 * e["phase"]
		if e["wind"] > 0.0:
			e["wind"] -= delta
			if e["wind"] <= 0.0:
				enemy_strike(e)
		else:
			e["cd"] -= delta
			if dist > e["range"]:
				e["pos"] += to_p.normalized() * e["speed"] * pm * delta
			elif e["cd"] <= 0.0:
				e["wind"] = e["windup"] * (1.0 - 0.2 * e["phase"])
		for j in enemies.size():
			if j != i:
				var o = enemies[j]
				var sep: Vector2 = e["pos"] - o["pos"]
				var md: float = e["r"] + o["r"]
				var sl := sep.length()
				if sl < md and sl > 0.01:
					e["pos"] += sep.normalized() * (md - sl) * 0.5
		var r: float = e["r"]
		e["pos"] = Vector2(
			clampf(e["pos"].x, ARENA.position.x + r, ARENA.end.x - r),
			clampf(e["pos"].y, ARENA.position.y + r, ARENA.end.y - r))


func boss_phase(e: Dictionary) -> void:
	var ratio: float = e["hp"] / e["max"]
	var ph := 0 if ratio > 0.66 else (1 if ratio > 0.33 else 2)
	if ph > e["phase"]:
		e["phase"] = ph
		banner = "Raja Bayangan murka!"
		banner_t = 2.0
		shake = 10.0
		for i in 2:
			var g := make_enemy("grunt")
			g["pos"] = e["pos"] + Vector2(randf_range(-60, 60), randf_range(-60, 60))
			enemies.append(g)


func enemy_reach(e: Dictionary) -> float:
	var reach: float = e["range"] + 16.0
	if e["kind"] == "boss":
		reach += 30.0 * e["phase"]
	return reach


func enemy_strike(e: Dictionary) -> void:
	var reach := enemy_reach(e)
	e["cd"] = e["rcd"]
	fx.append({"p": e["pos"], "a": 0.0, "w": PI, "r": reach, "t": 0.2, "c": Color(1.0, 0.3, 0.2)})
	if ppos.distance_to(e["pos"]) <= reach + 12.0:
		hurt(e["dmg"], e["pos"])


func hurt(dmg: float, src: Vector2) -> void:
	if inv > 0.0 or state != S.PLAY:
		return
	var d := dmg
	if blocking and stamina > 0.0:
		d = dmg * 0.2
		stamina = max(0.0, stamina - 18.0)
		shake = 3.0
		pvel = (ppos - src).normalized() * 120.0
	else:
		shake = 7.0
		pvel = (ppos - src).normalized() * 260.0
		Input.vibrate_handheld(40)
	hp -= d
	inv = 0.45
	if hp <= 0.0:
		hp = 0.0
		state = S.LOSE


# ---------------------------------------------------------------- GAMBAR
func level_bg() -> Color:
	match level:
		1:
			return Color("12222b")
		2:
			return Color("2b1717")
		_:
			return Color("12261a")


func txt(s: String, y: float, size: int, col: Color = Color.WHITE, x: float = 0.0, w: float = W) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_CENTER, w, size, col)


func bar(p: Vector2, w: float, h: float, ratio: float, col: Color) -> void:
	draw_rect(Rect2(p, Vector2(w, h)), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(p, Vector2(w * clampf(ratio, 0.0, 1.0), h)), col)
	draw_rect(Rect2(p, Vector2(w, h)), Color(1, 1, 1, 0.5), false, 1.0)


func _draw() -> void:
	var bg := level_bg() if state != S.MENU else Color("0e1620")
	draw_rect(Rect2(-30, -30, W + 60, H + 60), bg)
	match state:
		S.MENU:
			txt("BHASKARA", 190, 56, Color(1.0, 0.8, 0.3))
			txt("PUSAKA GUNUNG", 245, 32, Color(1.0, 0.8, 0.3))
			txt("Game aksi mitologi Nusantara", 290, 20, Color(1, 1, 1, 0.8))
			txt("Sentuh layar untuk mulai", 380, 24)
			txt("PC: WASD gerak, J ringan, K berat, Spasi dodge, L blok", 480, 14, Color(1, 1, 1, 0.5))
		S.STORY:
			draw_multiline_string(ThemeDB.fallback_font, Vector2(60, 130), STORY_TEXT[level],
				HORIZONTAL_ALIGNMENT_CENTER, W - 120, 24, -1, Color.WHITE)
			if level == 0:
				txt("Joystick kiri: gerak | Ringan: kombo 3x | Berat: serangan kuat", 400, 16, Color(1, 0.9, 0.5))
				txt("Dodge: menghindar | Blok: kurangi damage | Hindari lingkaran merah!", 424, 16, Color(1, 0.9, 0.5))
			txt("Sentuh layar untuk lanjut", 490, 18, Color(1, 1, 1, 0.7))
		S.WIN:
			draw_multiline_string(ThemeDB.fallback_font, Vector2(60, 170), END_TEXT,
				HORIZONTAL_ALIGNMENT_CENTER, W - 120, 26, -1, Color(1.0, 0.85, 0.4))
		_:
			draw_world()
			draw_hud()
			draw_controls()
			if state == S.LOSE:
				draw_rect(Rect2(-30, -30, W + 60, H + 60), Color(0, 0, 0, 0.65))
				txt("Bhaskara gugur...", 240, 40, Color(1.0, 0.4, 0.4))
				txt("Sentuh layar untuk mencoba lagi", 300, 22)


func ecol(kind: String) -> Color:
	match kind:
		"grunt":
			return Color(0.75, 0.3, 0.3)
		"mini":
			return Color(0.8, 0.5, 0.2)
		_:
			return Color(0.55, 0.2, 0.7)


func draw_world() -> void:
	var bg := level_bg()
	draw_rect(ARENA, bg.lightened(0.08))
	draw_rect(ARENA, Color(1, 1, 1, 0.25), false, 3.0)
	for d in decor:
		draw_circle(Vector2(d.x, d.y), d.z, bg.lightened(0.18))

	for e in enemies:
		var p: Vector2 = e["pos"]
		if e["wind"] > 0.0:
			var reach := enemy_reach(e)
			draw_circle(p, reach, Color(1, 0.1, 0.1, 0.15))
			draw_arc(p, reach, 0, TAU, 32, Color(1, 0.2, 0.2, 0.7), 2.0)
		var col := ecol(e["kind"])
		if e["flash"] > 0.0:
			col = Color.WHITE
		draw_circle(p, e["r"], col)
		draw_arc(p, e["r"], 0, TAU, 24, Color(0, 0, 0, 0.6), 2.0)
		var dir: Vector2 = (ppos - p).normalized()
		draw_circle(p + dir * e["r"] * 0.5, e["r"] * 0.18, Color.BLACK)
		if e["kind"] != "boss":
			bar(Vector2(p.x - 20, p.y - e["r"] - 12), 40, 5, e["hp"] / e["max"], Color(0.9, 0.2, 0.2))

	var pc := Color(0.35, 0.65, 1.0)
	if inv > 0.0 and int(inv * 20.0) % 2 == 0:
		pc = Color(1, 1, 1, 0.5)
	draw_circle(ppos, 14, pc)
	draw_arc(ppos, 14, 0, TAU, 24, Color(0, 0, 0, 0.6), 2.0)
	draw_line(ppos, ppos + face * 24.0, Color(0.9, 0.9, 0.9), 3.0)
	if atk_t > 0.0:
		var prog := 1.0 - atk_t / atk_dur
		var a := face.angle() - 1.0 + prog * 2.0
		var rr := 95.0 if atk_kind == "heavy" else 70.0
		draw_line(ppos + Vector2.from_angle(a) * 12.0, ppos + Vector2.from_angle(a) * (rr * 0.8), Color(1.0, 0.7, 0.2), 6.0)
	if blocking:
		draw_arc(ppos, 24.0, face.angle() - 0.9, face.angle() + 0.9, 12, Color(0.4, 0.9, 1.0), 5.0)

	for f in fx:
		var c: Color = f["c"]
		c.a = clampf(f["t"] / 0.2, 0.0, 1.0)
		draw_arc(f["p"], f["r"], f["a"] - f["w"], f["a"] + f["w"], 20, c, 4.0)


func draw_hud() -> void:
	bar(Vector2(30, 14), 240, 16, hp / 100.0, Color(0.85, 0.2, 0.2))
	bar(Vector2(30, 36), 190, 8, stamina / 100.0, Color(0.95, 0.8, 0.2))
	draw_string(ThemeDB.fallback_font, Vector2(0, 28), "Level %d: %s" % [level + 1, LEVEL_NAMES[level]],
		HORIZONTAL_ALIGNMENT_RIGHT, W - 30, 16, Color.WHITE)
	for e in enemies:
		if e["kind"] != "grunt":
			bar(Vector2(330, 16), 300, 14, e["hp"] / e["max"], Color(0.7, 0.3, 0.9))
			break
	if banner_t > 0.0:
		txt(banner, 120, 28, Color(1.0, 0.8, 0.3))


func draw_controls() -> void:
	var base := stick_center if stick_id != -1 else Vector2(130, 410)
	draw_circle(base, 60, Color(1, 1, 1, 0.10))
	draw_arc(base, 60, 0, TAU, 32, Color(1, 1, 1, 0.35), 2.0)
	draw_circle(base + stick_vec * 40.0, 26, Color(1, 1, 1, 0.3))
	for bname in buttons:
		var b = buttons[bname]
		var pressed: bool = bname == "block" and block_id != -1
		draw_circle(b["p"], b["r"], Color(1, 1, 1, 0.28 if pressed else 0.12))
		draw_arc(b["p"], b["r"], 0, TAU, 24, Color(1, 1, 1, 0.4), 2.0)
		draw_string(ThemeDB.fallback_font, b["p"] + Vector2(-b["r"], 5), b["t"],
			HORIZONTAL_ALIGNMENT_CENTER, b["r"] * 2.0, 14, Color.WHITE)
