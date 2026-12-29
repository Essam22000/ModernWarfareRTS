extends Node3D
const Ent = preload("res://ent.gd")
# cost, hp, damage, range, speed (0 = building), build time
const BASE = {
	"hq": [2000,3000,0,0,0,30], "power": [500,600,0,0,0,6], "supply": [900,800,0,0,0,8],
	"barracks": [600,900,0,0,0,7], "factory": [1200,1400,0,0,0,10], "turret": [700,900,28,18,0,8],
	"infantry": [150,100,9,11,5,4], "tank": [700,450,45,15,6,8], "special": [1100,300,60,20,8,10],
	"airfield": [1500,1000,0,0,0,12], "light": [450,220,22,13,10,6], "aa": [600,250,30,22,7,7], "sniper": [400,70,70,22,4,7],
	"rocketman": [300,110,55,13,4.5,5], "fighter": [1200,220,45,16,18,10], "bomber": [1500,300,220,9,13,14]}
const INFANTRY = ["infantry","sniper","rocketman"]
const FACTIONS = [
	{"name":"USA","color":Color(0.2,0.45,0.9),"cost":1.1,"hp":1.0,"dmg":1.15,"range":1.15,"speed":1.0,"special":"Gunship"},
	{"name":"China","color":Color(0.85,0.2,0.15),"cost":1.15,"hp":1.35,"dmg":1.1,"range":1.0,"speed":0.8,"special":"Artillery"},
	{"name":"Shadow","color":Color(0.35,0.65,0.25),"cost":0.75,"hp":0.75,"dmg":0.95,"range":1.0,"speed":1.4,"special":"Rocket Buggy"}]
const MAPS = [["Desert",Color(0.76,0.62,0.4),14,0],["City",Color(0.4,0.4,0.42),8,30],["Mountains",Color(0.45,0.4,0.32),30,0],["Military Base",Color(0.5,0.52,0.42),6,14],["Coast",Color(0.8,0.72,0.5),10,6],["Open Battlefield",Color(0.55,0.5,0.32),4,4]]
const DIFF = [["Easy",0.7,8,5.0],["Medium",1.0,7,3.0],["Hard",1.0,8,1.2]]
const HALF = 70.0
const INF_SCORE = 10000

var ents = []
var rocks = []
var money = [3000.0, 3000.0]
var faction = [0, 1]
var map_id = 0
var diff = 1
var playing = false
var selected = []
var group = []
var placing = ""
var box_mode = false
var cam: Camera3D
var focus = Vector3(-40, 0, 40)
var zoom = 40.0
var touches = {}
var press = Vector2.ZERO
var dragged = false
var ai_t = 0.0
var ui: CanvasLayer
var panels = []
var info: Label
var box: ColorRect
var mini: Control
var nav = AStarGrid2D.new()
var mats = {}
var level = [0, 0]
var eco = [0, 0]
var seen = {}
var attacking = false
var launch = 0

func _ready():
	cam = Camera3D.new()
	add_child(cam)
	var sun = DirectionalLight3D.new()
	sun.name = "DesertSun"
	sun.rotation_degrees = Vector3(-52, 32, 0)
	sun.light_color = Color(1.0, 0.88, 0.72)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 180
	sun.shadow_bias = 0.06
	add_child(sun)
	var env = WorldEnvironment.new()
	env.name = "Atmosphere"
	env.environment = Environment.new()
	var sky = Sky.new()
	var sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.12, 0.27, 0.48)
	sky_mat.sky_horizon_color = Color(0.78, 0.69, 0.55)
	sky_mat.ground_bottom_color = Color(0.22, 0.19, 0.15)
	sky_mat.ground_horizon_color = Color(0.72, 0.61, 0.46)
	sky.sky_material = sky_mat
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = sky
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.environment.ambient_light_energy = 0.72
	env.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.tonemap_exposure = 1.05
	env.environment.fog_enabled = true
	env.environment.fog_light_color = Color(0.72, 0.64, 0.52)
	env.environment.fog_density = 0.003
	add_child(env)
	ui = CanvasLayer.new()
	add_child(ui)
	_update_cam()
	_menu()

func _update_cam():
	cam.position = focus + Vector3(0, zoom, zoom * 0.75)
	cam.look_at(focus)

# ---------- menus ----------
func _button(parent, text, action):
	var b = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(100, 54)
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _option(parent, items, current):
	var o = OptionButton.new()
	o.custom_minimum_size = Vector2(420, 64)
	for i in items:
		o.add_item(i)
	o.select(current)
	parent.add_child(o)
	return o

func _menu():
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	var v = VBoxContainer.new()
	v.position = Vector2(430, 120)
	ui.add_child(v)
	var title = Label.new()
	title.text = "MODERN WARFARE RTS - Skirmish"
	title.add_theme_font_size_override("font_size", 30)
	v.add_child(title)
	var f = _option(v, FACTIONS.map(func(x): return x.name), cfg.get_value("s", "faction", 0))
	var m = _option(v, MAPS.map(func(x): return x[0]), cfg.get_value("s", "map", 0))
	var d = _option(v, DIFF.map(func(x): return x[0]), cfg.get_value("s", "diff", 1))
	_button(v, "START", func():
		cfg.set_value("s", "faction", f.selected)
		cfg.set_value("s", "map", m.selected)
		cfg.set_value("s", "diff", d.selected)
		cfg.save("user://settings.cfg")
		faction = [f.selected, (f.selected + 1 + randi() % 2) % 3]
		map_id = m.selected
		diff = d.selected
		v.queue_free()
		_start())

func _hud():
	info = Label.new()
	info.position = Vector2(20, 12)
	info.add_theme_font_size_override("font_size", 22)
	ui.add_child(info)
	var rows = []
	for y in [-174, -116, -58]:
		var h = HBoxContainer.new()
		ui.add_child(h)
		h.position = Vector2(6, get_viewport().get_visible_rect().size.y + y)
		rows.append(h)
		panels.append(h)
	for k in ["power", "supply", "barracks", "factory", "airfield", "turret"]:
		_button(rows[0], "%s $%d" % [k.capitalize(), _cost(0, k)], func(): placing = k)
	_button(rows[0], "Upgrade army", func(): _upgrade(0, level, 1500))
	_button(rows[0], "Upgrade economy", func(): _upgrade(0, eco, 1200))
	for k in ["infantry", "sniper", "rocketman", "tank", "light", "aa", "special", "fighter", "bomber"]:
		var n = FACTIONS[faction[0]].special if k == "special" else k.capitalize()
		_button(rows[1], "%s $%d" % [n, _cost(0, k)], func(): _train(0, k))
	_button(rows[2], "Box select", func(): box_mode = true)
	_button(rows[2], "Attack", func(): _order_all(_hq(1)))
	_button(rows[2], "Defend", func():
		for u in selected:
			if is_instance_valid(u):
				u.dest = null
				u.target = null)
	_button(rows[2], "Retreat", func():
		for u in selected:
			if is_instance_valid(u) and _hq(0) != null:
				u.target = null
				u.attack_move = false
				u.dest = _hq(0).position)
	_button(rows[2], "Set group", func(): group = selected.duplicate())
	_button(rows[2], "Group", func(): selected = group.filter(func(u): return is_instance_valid(u)))
	box = ColorRect.new()
	box.color = Color(0.3, 1, 0.3, 0.2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.hide()
	ui.add_child(box)
	mini = Control.new()
	mini.position = Vector2(get_viewport().get_visible_rect().size.x - 210, 10)
	mini.size = Vector2(200, 200)
	mini.draw.connect(func():
		mini.draw_rect(Rect2(0, 0, 200, 200), Color(0, 0, 0, 0.6))
		for r in rocks:
			mini.draw_circle((Vector2(r[0].x, r[0].z) + Vector2(HALF, HALF)) * (100.0 / HALF), r[1], Color(0.5, 0.45, 0.4))
		for e in ents:
			var p = (Vector2(e.position.x, e.position.z) + Vector2(HALF, HALF)) * (100.0 / HALF)
			mini.draw_circle(p, 3 if e.s.speed > 0 else 5, FACTIONS[faction[e.team]].color))
	ui.add_child(mini)
	panels.append(mini)

# ---------- world ----------
func _mesh(parent, mesh, pos, color, rot = Vector3.ZERO):
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	if not mats.has(color):
		var mat = StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.6
		mat.metallic = 0.25
		mats[color] = mat
	mi.material_override = mats[color]
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

func _box(parent, size, pos, color, rot = Vector3.ZERO):
	var m = BoxMesh.new()
	m.size = size
	return _mesh(parent, m, pos, color, rot)

func _ground_surface(base_color):
	var image = Image.create(256, 256, false, Image.FORMAT_RGB8)
	var noise = FastNoiseLite.new()
	noise.seed = 8241 + map_id * 113
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	for y in 256:
		for x in 256:
			var n = noise.get_noise_2d(float(x), float(y))
			var grain = randf_range(-0.035, 0.035)
			var shade = clampf(0.88 + n * 0.16 + grain, 0.68, 1.08)
			image.set_pixel(x, y, Color(base_color.r * shade, base_color.g * shade, base_color.b * shade))
	var tex = ImageTexture.create_from_image(image)
	var mat = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color.WHITE
	mat.roughness = 1.0
	mat.uv1_scale = Vector3(12, 12, 1)
	var plane = PlaneMesh.new()
	plane.size = Vector2(HALF * 2, HALF * 2)
	plane.subdivide_width = 32
	plane.subdivide_depth = 32
	var ground = MeshInstance3D.new()
	ground.name = "DetailedTerrain"
	ground.mesh = plane
	ground.material_override = mat
	ground.position.y = -0.08
	add_child(ground)

func _add_map_details():
	# Road shoulders, lane markings and scattered desert debris add scale to the battlefield.
	for z in [-45.0, 45.0]:
		_box(self, Vector3(100, 0.035, 0.22), Vector3(0, 0.035, z - 2.7), Color(0.83, 0.73, 0.57))
		_box(self, Vector3(100, 0.035, 0.22), Vector3(0, 0.035, z + 2.7), Color(0.83, 0.73, 0.57))
		for x in range(-48, 49, 12):
			_box(self, Vector3(4.2, 0.045, 0.16), Vector3(float(x), 0.045, z), Color(0.86, 0.79, 0.63))
	for i in 34:
		var p = Vector3(randf_range(-62, 62), 0, randf_range(-62, 62))
		if p.distance_to(Vector3(-45, 0, 45)) < 17 or p.distance_to(Vector3(45, 0, -45)) < 17:
			continue
		var size = randf_range(0.25, 0.75)
		var bush = _ball(self, size, p + Vector3(0, size * 0.35, 0), Color(0.38, 0.34, 0.24))
		bush.scale = Vector3(1.6, 0.55, 1.1)
	for i in 12:
		var p = Vector3(randf_range(-60, 60), 0, randf_range(-60, 60))
		if p.distance_to(Vector3(-45, 0, 45)) < 20 or p.distance_to(Vector3(45, 0, -45)) < 20:
			continue
		var post = _cyl(self, 0.10, 0.14, 1.1, p + Vector3(0, 0.55, 0), Color(0.34, 0.29, 0.22))
		post.rotation_degrees.z = randf_range(-8, 8)

func _cyl(parent, top, bottom, h, pos, color, rot = Vector3.ZERO):
	var m = CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 10
	return _mesh(parent, m, pos, color, rot)

func _ball(parent, r, pos, color):
	var m = SphereMesh.new()
	m.radius = r
	m.height = r * 2
	m.radial_segments = 8
	m.rings = 4
	return _mesh(parent, m, pos, color)

func _model(e, k, c):
	var dark = c.darkened(0.55)
	var black = Color(0.08, 0.08, 0.08)
	if k in INFANTRY:
		for x in [-0.17, 0.17]:
			_cyl(e, 0.12, 0.1, 0.7, Vector3(x, 0.35, 0), dark)
		_cyl(e, 0.28, 0.22, 0.7, Vector3(0, 1.05, 0), c)
		_ball(e, 0.2, Vector3(0, 1.6, 0), Color(0.82, 0.62, 0.48))
		_ball(e, 0.23, Vector3(0, 1.7, 0), dark)
		_box(e, Vector3(0.34, 0.55, 0.25), Vector3(0, 1.05, 0.38), dark)
		for arm_side in [-1, 1]:
			_box(e, Vector3(0.16, 0.62, 0.18), Vector3(arm_side * 0.28, 1.08, -0.08), c.darkened(0.12), Vector3(0, 0, arm_side * -12))
		var length = 1.6 if k == "sniper" else 0.9
		_cyl(e.turret, 0.16 if k == "rocketman" else 0.05, 0.05 if k != "rocketman" else 0.16, length, Vector3(0.32, 1.25, -0.4), black, Vector3(90, 0, 0))
	elif k in ["fighter", "bomber"]:
		var z = 1.7 if k == "bomber" else 1.0
		_cyl(e, 0.35 * z, 0.45 * z, 3.4 * z, Vector3.ZERO, c, Vector3(90, 0, 0))
		_cyl(e, 0.0, 0.35 * z, 1.0, Vector3(0, 0, -2.2 * z), dark, Vector3(-90, 0, 0))
		for side in [-1, 1]:
			_box(e, Vector3(2.0 * z, 0.08, 0.9 * z), Vector3(side * 1.2 * z, 0, 0.3), c.darkened(0.2), Vector3(0, side * -22, 0))
			_box(e, Vector3(0.9, 0.06, 0.5), Vector3(side * 0.6, 0, 1.6 * z), dark, Vector3(0, side * -25, 0))
		_box(e, Vector3(0.08, 0.9, 0.7), Vector3(0, 0.55, 1.5 * z), dark)
		_ball(e, 0.25, Vector3(0, 0.35, -0.9), Color(0.2, 0.6, 0.9))
	else:
		var w = 0.8 if k in ["light", "aa"] else 1.0
		if not e.s.fly:
			for side in [-1, 1]:
				_box(e, Vector3(0.55, 0.55, 3.3 * w), Vector3(side * 1.15 * w, 0.4, 0), black)
				for i in 5:
					var wz = (i - 2) * 0.68 * w
					var wheel = _cyl(e, 0.30 * w, 0.30 * w, 0.64 * w, Vector3(side * 1.17 * w, 0.36, wz), dark, Vector3(0, 0, 90))
					wheel.visibility_range_end = 95.0
					_cyl(e, 0.11 * w, 0.11 * w, 0.67 * w, Vector3(side * 1.18 * w, 0.36, wz), Color(0.48, 0.46, 0.41), Vector3(0, 0, 90))
		_box(e, Vector3(1.9 * w, 0.6, 3.0 * w), Vector3(0, 0.8, 0), c)
		_box(e, Vector3(1.65 * w, 0.12, 0.42 * w), Vector3(0, 1.13, 0.92 * w), c.lightened(0.18))
		for side in [-1, 1]:
			_box(e, Vector3(0.18, 0.16, 0.22), Vector3(side * 0.72 * w, 0.92, -1.52 * w), Color(1.0, 0.78, 0.34))
		_box(e, Vector3(1.8 * w, 0.12, 0.9), Vector3(0, 1.0, -1.45 * w), c.lightened(0.1), Vector3(25, 0, 0))
		_cyl(e.turret, 0.55 * w, 0.85 * w, 0.55, Vector3(0, 1.38, 0.1), c.lightened(0.18))
		_cyl(e.turret, 0.2, 0.2, 0.15, Vector3(0.25, 1.72, 0.3), dark)
		_cyl(e.turret, 0.25, 0.25, 0.10, Vector3(-0.28, 1.70, 0.12), Color(0.20, 0.22, 0.20))
		_box(e.turret, Vector3(0.12, 0.18, 0.38), Vector3(0.68 * w, 1.45, 0.10), dark)
		if k == "aa":
			for x in [-0.45, 0.45]:
				_cyl(e.turret, 0.09, 0.09, 1.8, Vector3(x, 1.9, -0.6), black, Vector3(60, 0, 0))
		else:
			var length = 3.4 if k == "special" else 2.3
			_cyl(e.turret, 0.11, 0.14, length, Vector3(0, 1.45, -length / 2 - 0.3), black, Vector3(90, 0, 0))
		if e.s.fly:
			_box(e, Vector3(0.3, 0.3, 2.5), Vector3(0, 0.9, 2.5), c)
			var rotor = _box(e, Vector3(5.5, 0.06, 0.3), Vector3(0, 2.1, 0), black)
			rotor.create_tween().set_loops().tween_property(rotor, "rotation:y", TAU, 0.25).from(0.0)

func _start():
	var m = MAPS[map_id]
	_ground_surface(m[1])
	_add_map_details()
	for z in [-45, 45]:
		_box(self, Vector3(96, 0.08, 5), Vector3(0, 0.01, z), Color(0.24, 0.22, 0.19))
	_box(self, Vector3(5, 0.08, 96), Vector3(0, 0.02, 0), Color(0.24, 0.22, 0.19))
	if map_id == 4:
		_box(self, Vector3(40, 0.2, HALF * 2), Vector3(-90, -0.2, 0), Color(0.1, 0.4, 0.7))
	seed(map_id + 7)
	for i in m[2] + m[3]:
		var p = Vector3(randf_range(-55, 55), 0, randf_range(-55, 55))
		if p.distance_to(Vector3(-45, 0, 45)) < 30 or p.distance_to(Vector3(45, 0, -45)) < 30:
			continue
		var r = randf_range(3, 6)
		if i < m[2]:
			var cone = CylinderMesh.new()
			cone.top_radius = 0.3
			cone.bottom_radius = r
			cone.height = r * 1.6
			cone.radial_segments = 7
			_mesh(self, cone, p + Vector3(0, r * 0.8, 0), m[1].darkened(0.35))
		else:
			_box(self, Vector3(r, r * 1.5, r), p + Vector3(0, r * 0.75, 0), Color(0.62, 0.58, 0.52))
		rocks.append([p, r])
	randomize()
	nav.region = Rect2i(0, 0, 70, 70)
	nav.cell_size = Vector2(2, 2)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	for r in rocks:
		_block(r[0], r[1] + 0.8, true)
	for t in 2:
		var side = Vector3(-45, 0, 45) if t == 0 else Vector3(45, 0, -45)
		var dir = 1 if t == 0 else -1
		_spawn(t, "hq", side)
		_spawn(t, "power", side + Vector3(-12 * dir, 0, 0))
		_spawn(t, "supply", side + Vector3(0, 0, 12 * dir))
		for i in 3:
			_spawn(t, "infantry", side + Vector3((8 + i * 2) * dir, 0, -8 * dir))
	_hud()
	playing = true

func _cost(t, k):
	return int(BASE[k][0] * FACTIONS[faction[t]].cost)

func _spawn(t, k, pos):
	var f = FACTIONS[faction[t]]
	var b = BASE[k]
	var e = Ent.new()
	e.team = t
	e.kind = k
	var fly = k in ["fighter", "bomber"] or (k == "special" and faction[t] == 0)
	e.s = {"hp": b[1] * f.hp * (1 + 0.1 * level[t]), "dmg": b[2] * f.dmg * (1 + 0.1 * level[t]), "range": b[3] * f.range, "speed": b[4] * f.speed, "time": b[5], "fly": fly}
	if k == "special" and faction[t] == 1:
		e.s.range = 28.0
	e.hp = e.s.hp
	if k == "fighter":
		e.ammo = 8
	if k == "bomber":
		e.ammo = 2
	e.position = pos + Vector3(0, 6 if fly else 0, 0)
	add_child(e)
	var c = f.color
	var dark = c.darkened(0.5)
	e.turret = Node3D.new()
	e.add_child(e.turret)
	if b[4] > 0:
		_model(e, k, c)
	elif k == "turret":
		_cyl(e, 1.2, 1.6, 1.8, Vector3(0, 0.9, 0), dark)
		_ball(e.turret, 0.8, Vector3(0, 2.3, 0), c)
		_cyl(e.turret, 0.15, 0.15, 2.4, Vector3(0, 2.4, -1.4), Color.BLACK, Vector3(90, 0, 0))
	else:
		var sz = {"hq": Vector3(8, 4, 8), "power": Vector3(4, 2, 4), "supply": Vector3(6, 2, 5), "barracks": Vector3(5, 2.5, 4), "factory": Vector3(7, 3.5, 6), "airfield": Vector3(5, 0.3, 9)}[k]
		_box(e, sz, Vector3(0, sz.y / 2, 0), c.darkened(0.15))
		_box(e, Vector3(sz.x * 1.05, 0.25, sz.z * 1.05), Vector3(0, sz.y, 0), dark)
		for i in 3:
			_box(e, Vector3(0.7, 0.6, 0.1), Vector3((i - 1) * 1.4, sz.y * 0.55, sz.z / 2 + 0.05), Color(0.2, 0.35, 0.5))
		_box(e, Vector3(sz.x * 0.9, 0.12, 0.16), Vector3(0, sz.y * 0.78, sz.z / 2 + 0.10), c.lightened(0.22))
		for side in [-1, 1]:
			_box(e, Vector3(0.12, sz.y * 0.72, 0.12), Vector3(side * sz.x * 0.43, sz.y * 0.5, sz.z / 2 + 0.10), dark)
		_box(e, Vector3(0.9, 0.08, 0.9), Vector3(-sz.x * 0.28, sz.y + 0.08, -sz.z * 0.25), dark)
		if k == "power":
			for x in [-1, 1]:
				_cyl(e, 0.6, 1.0, 3, Vector3(x, 3.4, 0), Color(0.75, 0.75, 0.72))
		elif k == "airfield":
			_box(e, Vector3(0.4, 0.05, 8), Vector3(0, 0.35, 0), Color.WHITE)
			_cyl(e, 0.5, 0.7, 3.5, Vector3(3, 1.75, 0), c.lightened(0.3))
		elif k == "hq":
			_cyl(e, 0.08, 0.08, 4, Vector3(2, 6, 2), dark)
			_box(e, Vector3(1.6, 0.9, 0.08), Vector3(2.8, 7.5, 2), c.lightened(0.2))
		_block(pos, max(sz.x, sz.z) / 2, true)
	if k == "turret":
		_block(pos, 1.5, true)
	var ring = TorusMesh.new()
	ring.inner_radius = 1.6
	ring.outer_radius = 1.85
	e.ring = _mesh(e, ring, Vector3(0, 0.1, 0), Color(0.2, 1, 0.3))
	e.ring.hide()
	e.bar = _box(e, Vector3(2, 0.2, 0.2), Vector3(0, 6.5 if k == "hq" else 4.5, 0), Color.GREEN)
	ents.append(e)
	return e

func _hq(t):
	for e in ents:
		if e.team == t and e.kind == "hq":
			return e
	return null

func _count(t, k):
	return ents.filter(func(e): return e.team == t and e.kind == k).size()

func _powered(t):
	return _count(t, "power") * 10 + 5 >= (_count(t, "barracks") + _count(t, "factory") + _count(t, "turret") + _count(t, "supply")) * 3 - _count(t, "airfield") * 3

func _block(pos, r, solid):
	for x in 70:
		for y in 70:
			if Vector2(x * 2 - 69 - pos.x, y * 2 - 69 - pos.z).length() <= r:
				nav.set_point_solid(Vector2i(x, y), solid)

func _cell(p):
	return Vector2i(clampi(int((p.x + HALF) / 2), 0, 69), clampi(int((p.z + HALF) / 2), 0, 69))

func _upgrade(t, stat, price):
	var cost = price * (stat[t] + 1)
	if stat[t] >= 3 or money[t] < cost:
		return
	money[t] -= cost
	stat[t] += 1
	if is_same(stat, level):
		for e in ents:
			if e.team == t:
				e.s.dmg *= 1.1
				e.s.hp *= 1.1
				e.hp *= 1.1

func _train(t, k):
	var need = "barracks" if k in INFANTRY else "factory"
	if k in ["fighter", "bomber"] or (k == "special" and faction[t] == 0):
		need = "airfield"
	var list = ents.filter(func(e): return e.team == t and e.kind == need)
	if list.is_empty() or money[t] < _cost(t, k):
		return
	list.sort_custom(func(a, b): return a.queue.size() < b.queue.size())
	money[t] -= _cost(t, k)
	list[0].queue.append(k)

func _build(t, k, pos):
	if money[t] < _cost(t, k) or abs(pos.x) > HALF - 5 or abs(pos.z) > HALF - 5:
		return false
	if ents.any(func(e): return e.s.speed == 0 and e.position.distance_to(pos) < 8):
		return false
	if rocks.any(func(r): return r[0].distance_to(pos) < r[1] + 4):
		return false
	if not ents.any(func(e): return e.team == t and e.s.speed == 0 and e.position.distance_to(pos) < 30):
		return false
	money[t] -= _cost(t, k)
	_spawn(t, k, pos)
	return true

# ---------- simulation ----------
func _process(delta):
	if not playing:
		return
	for t in 2:
		money[t] += _count(t, "supply") * 25.0 * (1 + 0.25 * eco[t]) * delta * (DIFF[diff][1] if t == 1 else 1.0)
	for e in ents.duplicate():
		if e.hp > 0:
			_tick(e, delta)
	ai_t += delta
	if ai_t > DIFF[diff][3]:
		ai_t = 0
		_ai()
	selected = selected.filter(func(u): return is_instance_valid(u) and u.hp > 0)
	for e in ents:
		e.ring.visible = e in selected
	info.text = "$%d   Power: %s   Selected: %d %s" % [money[0], "OK" if _powered(0) else "LOW", selected.size(), ("- tap ground to place " + placing) if placing != "" else ""]
	mini.queue_redraw()
	if _hq(0) == null or _hq(1) == null:
		_end(_hq(1) == null)

func _can_hit(a, b):
	if a.kind == "fighter":
		return b.s.fly
	if a.kind == "bomber":
		return b.s.speed == 0
	return not b.s.fly or a.kind in ["infantry", "rocketman", "turret", "aa"]

func _mult(a, b):
	if a.kind == "aa" and b.s.fly:
		return 2.0
	if a.kind == "sniper":
		return 1.5 if b.kind in INFANTRY else 0.2
	if a.kind == "rocketman" and b.s.speed > 0 and not b.kind in INFANTRY:
		return 1.4
	return 1.0

func _hurt(a, b):
	b.hp -= a.s.dmg * _mult(a, b)
	_puff(b.position + Vector3(0, 1.2, 0), 0.3, Color(1, 0.6, 0.1))
	if b.s.speed == 0 and b.hp < b.s.hp * 0.5:
		_puff(b.position + Vector3(randf_range(-2, 2), 4, 0), 1.0, Color(0.15, 0.15, 0.15), 1.5)
	if b.hp <= 0:
		_boom(b.position)
		if b.s.speed == 0:
			_block(b.position, 4.0, false)
		ents.erase(b)
		b.queue_free()

func _puff(p, size, color, time = 0.4):
	var m = _ball(self, size, p, color)
	var tw = m.create_tween().set_parallel()
	tw.tween_property(m, "position", p + Vector3(0, size * 2, 0), time)
	tw.tween_property(m, "scale", Vector3.ONE * 0.1, time)
	tw.chain().tween_callback(m.queue_free)

func _tick(e, delta):
	e.bar.scale.x = max(e.hp / e.s.hp, 0.0)
	if not e.queue.is_empty():
		e.progress += delta * (1.0 if _powered(e.team) else 0.5)
		if e.progress >= BASE[e.queue[0]][5]:
			e.progress = 0
			_spawn(e.team, e.queue.pop_front(), e.position + Vector3(randf_range(-3, 3), 0, 6 if e.team == 0 else -6))
	e.cool -= delta
	if e.ammo == 0:
		var fields = ents.filter(func(o): return o.team == e.team and o.kind == "airfield")
		if not fields.is_empty():
			var home = fields[0].position
			if _flat(e, home) < 3:
				e.ammo = 8 if e.kind == "fighter" else 2
			else:
				_move(e, home, delta)
		return
	if not is_instance_valid(e.target) or e.target.hp <= 0:
		e.target = null
	var foe = e.target
	if foe == null and e.s.dmg > 0:
		var best = e.s.range + (6.0 if e.s.speed > 0 else 0.0)
		for o in ents:
			if o.team != e.team and o.hp > 0 and _can_hit(e, o) and _flat(e, o.position) < best:
				best = _flat(e, o.position)
				foe = o
	var in_range = foe != null and _flat(e, foe.position) <= e.s.range
	var far = foe != null and e.team == 1 and diff == 2 and e.s.range > 20 and e.s.speed > 0 and _flat(e, foe.position) < e.s.range * 0.5
	if in_range and (e.kind != "turret" or _powered(e.team)):
		var look = Vector3(foe.position.x, e.position.y, foe.position.z)
		if look.distance_to(e.position) > 0.1:
			e.turret.look_at(look)
		if e.cool <= 0:
			e.cool = 1.1
			if e.ammo > 0:
				e.ammo -= 1
			_shot(e.position + Vector3(0, 1.4, 0), foe.position + Vector3(0, 1, 0))
			_hurt(e, foe)
	if e.s.speed == 0:
		return
	if far:
		_move(e, e.position * 2 - foe.position, delta)
		return
	var goal = e.dest
	if e.target != null:
		goal = null if in_range else e.target.position
	elif in_range and (e.attack_move or e.dest == null):
		goal = null
	elif e.dest == null and is_instance_valid(foe):
		goal = foe.position
	if goal == null:
		return
	if _flat(e, goal) < 1.0:
		e.dest = null
		return
	_move(e, goal, delta)

func _move(e, goal, delta):
	var point = goal
	if not e.s.fly:
		if e.path_goal == null or e.path_goal.distance_to(goal) > 4:
			e.path = nav.get_id_path(_cell(e.position), _cell(goal), true)
			e.path_goal = goal
		while not e.path.is_empty() and _flat(e, Vector3(e.path[0].x * 2 - 69, 0, e.path[0].y * 2 - 69)) < 1.5:
			e.path.pop_front()
		if e.path.size() > 1:
			point = Vector3(e.path[0].x * 2 - 69, 0, e.path[0].y * 2 - 69)
	var dir = Vector3(point.x - e.position.x, 0, point.z - e.position.z).normalized()
	if not e.s.fly:
		for o in ents:
			if o != e and o.s.speed > 0 and not o.s.fly and _flat(e, o.position) < 2.2:
				dir = (dir + Vector3(e.position.x - o.position.x, 0, e.position.z - o.position.z).normalized() * 0.8).normalized()
	if dir.length() < 0.1:
		return
	var next = e.position + dir * e.s.speed * delta
	if e.s.fly or not nav.is_point_solid(_cell(next)) or nav.is_point_solid(_cell(e.position)):
		e.position = next
		if not e.s.fly and not e.kind in INFANTRY and randf() < delta * 4:
			_puff(e.position - dir * 1.8, 0.3, Color(0.7, 0.6, 0.45))
	e.look_at(e.position + dir)
	e.turret.rotation.y = 0

func _flat(e, p):
	return Vector2(e.position.x - p.x, e.position.z - p.z).length()

func _shot(a, b):
	if a.distance_to(b) < 0.2:
		return
	var m = _box(self, Vector3(0.12, 0.12, a.distance_to(b)), (a + b) / 2, Color(1, 0.85, 0.2))
	m.look_at(b)
	get_tree().create_timer(0.08).timeout.connect(m.queue_free)

func _boom(p):
	var s = SphereMesh.new()
	s.radial_segments = 8
	s.rings = 4
	var m = _mesh(self, s, p + Vector3(0, 1, 0), Color(1, 0.45, 0.05))
	var tw = m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE * 5, 0.35)
	tw.tween_callback(m.queue_free)

# ---------- enemy AI ----------
func _send(units, pos):
	for u in units:
		u.target = null
		u.dest = pos
		u.attack_move = true

func _best_target():
	var best = _hq(0).position
	var score = -INF_SCORE
	var value = {"supply": 60, "power": 55, "factory": 50, "airfield": 50, "hq": 40, "barracks": 30}
	for k in seen:
		if is_instance_valid(k) and value.has(k.kind):
			var v = value[k.kind]
			if diff == 2:
				for d in seen:
					if is_instance_valid(d) and d.s.dmg > 0 and d.position.distance_to(k.position) < 20:
						v -= 8
			if v > score:
				score = v
				best = k.position
	return best

func _ai():
	var hq = _hq(1)
	if hq == null or _hq(0) == null:
		return
	var own = ents.filter(func(e): return e.team == 1)
	var mine = own.filter(func(e): return e.s.speed > 0)
	for k in seen.keys():
		if not is_instance_valid(k):
			seen.erase(k)
	for p in ents:
		if p.team == 0 and own.any(func(a): return _flat(a, p.position) < 30):
			seen[p] = true
	var want = ""
	if not _powered(1) or _count(1, "power") == 0:
		want = "power"
	else:
		var plan = [["supply", 1], ["barracks", 1], ["factory", 1], ["supply", 2], ["turret", 2]]
		if diff > 0:
			plan += [["airfield", 1], ["supply", 3], ["factory", 2], ["turret", 4]]
		if diff == 2:
			plan += [["supply", 5], ["barracks", 2], ["airfield", 2]]
		for p in plan:
			if _count(1, p[0]) < p[1]:
				want = p[0]
				break
	if want != "":
		for i in 8:
			if _build(1, want, hq.position + Vector3(randf_range(-26, 18), 0, randf_range(-18, 26))):
				break
	if diff > 0 and money[1] > 3000:
		_upgrade(1, level if randf() < 0.6 else eco, 1500)
	var theirs = seen.keys().filter(func(k): return k.s.speed > 0)
	var queued = own.reduce(func(n, e): return n + e.queue.size(), 0)
	if queued < [2, 4, 7][diff] and (want == "" or money[1] > 1500):
		var pool = ["infantry", "rocketman", "tank", "tank", "light", "special"]
		if theirs.any(func(e): return e.s.fly):
			pool += ["aa", "aa", "fighter"]
		if theirs.any(func(e): return e.kind in INFANTRY):
			pool += ["sniper", "light"]
		if diff > 0:
			pool += ["bomber", "aa"]
		_train(1, pool.pick_random())
	var air = mine.filter(func(e): return e.kind in ["fighter", "bomber"])
	var ground = mine.filter(func(e): return not e in air)
	if diff > 0 and ground.size() > 0 and seen.keys().all(func(k): return k.s.speed > 0):
		var scouts = ground.filter(func(e): return e.kind == "light")
		var scout = scouts[0] if not scouts.is_empty() else ground[0]
		if scout.dest == null:
			_send([scout], _hq(0).position + Vector3(randf_range(-15, 15), 0, randf_range(-15, 15)))
		ground.erase(scout)
	var threats = theirs.filter(func(t): return own.any(func(b): return b.s.speed == 0 and _flat(b, t.position) < 20))
	if not threats.is_empty():
		_send(mine, threats[0].position)
		return
	for a in air:
		if a.kind == "bomber" and a.ammo > 0:
			_send([a], _best_target())
		elif a.kind == "fighter":
			var planes = theirs.filter(func(t): return t.s.fly)
			_send([a], planes[0].position if not planes.is_empty() else hq.position)
	if attacking and ground.size() < launch * 0.4:
		attacking = false
		_send(ground, hq.position + Vector3(-12, 0, 12))
	elif not attacking and ground.size() >= DIFF[diff][2]:
		attacking = true
		launch = ground.size()
	if attacking:
		var goal = _best_target()
		if diff == 2 and ground.size() >= 12:
			_send(ground.slice(0, ground.size() / 3), _hq(0).position)
			_send(ground.slice(ground.size() / 3), goal)
		else:
			_send(ground, goal)

func _end(won):
	playing = false
	var v = VBoxContainer.new()
	v.position = Vector2(500, 260)
	ui.add_child(v)
	var l = Label.new()
	l.text = "VICTORY" if won else "DEFEAT"
	l.add_theme_font_size_override("font_size", 64)
	v.add_child(l)
	_button(v, "Main menu", func(): get_tree().reload_current_scene())

# ---------- touch ----------
func _ground(p):
	var hit = Plane(Vector3.UP, 0).intersects_ray(cam.project_ray_origin(p), cam.project_ray_normal(p))
	return hit if hit != null else focus

func _order_all(enemy):
	for u in selected:
		if is_instance_valid(u) and enemy != null:
			u.target = enemy if _can_hit(u, enemy) else null
			u.dest = enemy.position

func _tap(p):
	var g = _ground(p)
	if placing != "":
		if _build(0, placing, g):
			placing = ""
		return
	var hit = null
	var best = 45.0
	for e in ents:
		var d = cam.unproject_position(e.position + Vector3(0, 1, 0)).distance_to(p)
		if d < best:
			best = d
			hit = e
	if hit != null and hit.team == 0 and hit.s.speed > 0:
		selected = [hit]
	elif hit != null and hit.team == 1:
		_order_all(hit)
	else:
		for i in selected.size():
			var u = selected[i]
			u.target = null
			u.attack_move = false
			u.dest = g + Vector3((i % 4) * 2.5, 0, (i / 4) * 2.5)

func _input(ev):
	if not playing:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if panels.any(func(c): return c.get_global_rect().has_point(ev.position)):
				if mini.get_global_rect().has_point(ev.position):
					var q = (ev.position - mini.global_position) * (HALF / 100.0) - Vector2(HALF, HALF)
					focus = Vector3(q.x, 0, q.y)
					_update_cam()
				return
			touches[ev.index] = ev.position
			press = ev.position
			dragged = touches.size() > 1
		elif touches.has(ev.index):
			touches.erase(ev.index)
			if box_mode and dragged:
				var r = Rect2(press, ev.position - press).abs()
				selected = ents.filter(func(e): return e.team == 0 and e.s.speed > 0 and r.has_point(cam.unproject_position(e.position)))
				box_mode = false
				box.hide()
			elif not dragged and touches.is_empty():
				_tap(ev.position)
	elif ev is InputEventScreenDrag and touches.has(ev.index):
		if touches.size() == 2:
			var other = touches[touches.keys().filter(func(k): return k != ev.index)[0]]
			var before = touches[ev.index].distance_to(other)
			zoom = clamp(zoom * before / max(ev.position.distance_to(other), 1.0), 20, 80)
		elif ev.position.distance_to(press) > 15 or dragged:
			dragged = true
			if box_mode:
				var r = Rect2(press, ev.position - press).abs()
				box.position = r.position
				box.size = r.size
				box.show()
			else:
				focus += _ground(touches[ev.index]) - _ground(ev.position)
				focus = focus.clamp(Vector3(-HALF, 0, -HALF), Vector3(HALF, 0, HALF))
		touches[ev.index] = ev.position
		_update_cam()
