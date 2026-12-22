class_name Shapes
extends RefCounted
## Everything the arena is built from: the models, and the plain shapes that marks and effects use.

static var _materials := {}
static var _meshes := {}
static var _models := {}
static var _paint: ShaderMaterial
static var _horde_paint: ShaderMaterial
static var _hurt_paint: ShaderMaterial


static func material(color: Color, glows := false) -> StandardMaterial3D:
	var key := [color, glows]
	if not _materials.has(key):
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.roughness = 0.9
		if color.a < 1.0:
			made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glows:
			made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_materials[key] = made
	return _materials[key]


static func block(size: Vector3, color: Color, at := Vector3.ZERO, glows := false) -> MeshInstance3D:
	if not _meshes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		_meshes[size] = mesh
	return _place(_meshes[size], color, at, glows)


static func ball(radius: float, color: Color, at := Vector3.ZERO, glows := false) -> MeshInstance3D:
	var key := ["ball", radius]
	if not _meshes.has(key):
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = 12
		mesh.rings = 6
		_meshes[key] = mesh
	return _place(_meshes[key], color, at, glows)


static func tube(radius: float, length: float, color: Color, at := Vector3.ZERO, glows := false) -> MeshInstance3D:
	var key := ["tube", radius, length]
	if not _meshes.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = length
		mesh.radial_segments = 16
		mesh.rings = 0
		_meshes[key] = mesh
	return _place(_meshes[key], color, at, glows)


static func ring(radius: float, thickness: float, color: Color) -> MeshInstance3D:
	var key := ["ring", radius, thickness]
	if not _meshes.has(key):
		var mesh := TorusMesh.new()
		mesh.outer_radius = radius
		mesh.inner_radius = radius - thickness
		mesh.rings = 24
		mesh.ring_segments = 4
		_meshes[key] = mesh
	var made := _place(_meshes[key], color, Vector3.ZERO, true)
	made.scale.y = 0.3
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made


## A slice of a flat ring, one meter out, pointing along x.
static func gust(spread: float, color: Color) -> MeshInstance3D:
	var key := ["gust", spread]
	if not _meshes.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for step in 11:
			var angle := lerpf(-spread, spread, step / 10.0)
			for radius: float in [0.7, 1.0]:
				tool.add_vertex(Vector3(cos(angle), 0, sin(angle)) * radius)
		_meshes[key] = tool.commit()
	var made := _place(_meshes[key], color, Vector3.ZERO, true)
	(made.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made


## A model built by tools/build_models.py, all in the one shared material.
static func model(name: String) -> Node3D:
	if not _models.has(name):
		_models[name] = load("res://game/models/%s.glb" % name)
	var made: Node3D = _models[name].instantiate()
	for mesh: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = paint()
	return made


## Every model's colors are painted on its corners, so one material draws them all.
static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = _painted(preload("res://game/paint.gdshader"))
	return _paint


static func _painted(shader: Shader) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = shader
	made.set_shader_parameter("grain", preload("res://game/textures/grain.png"))
	return made


## What someone's painted with for the moment after a hit.
static func hurt_paint() -> ShaderMaterial:
	if _hurt_paint == null:
		_hurt_paint = _painted(paint().shader)
		_hurt_paint.set_shader_parameter("hurt", 0.7)
	return _hurt_paint


## Every painted mesh in something, for painting it over and back.
static func painted_in(whole: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in whole.find_children("*", "MeshInstance3D", true, false):
		if mesh.material_override == paint():
			found.append(mesh)
	return found


## What a shot looks like on its way, pointing along x.
static func shot(weapon: StringName) -> Node3D:
	match weapon:
		&"pea_shooter":
			var pea := ball(0.16, Palette.PEA, Vector3.ZERO, true)
			pea.scale = Vector3(1.5, 1.0, 1.0)
			return pea
		&"stapler":
			return block(Vector3(0.36, 0.07, 0.16), Palette.STAPLE, Vector3.ZERO, true)
		&"tape":
			return block(Vector3(0.34, 0.1, 0.1), Palette.BLAST, Vector3.ZERO, true)
	return model("rocket")


static func horde_paint() -> ShaderMaterial:
	if _horde_paint == null:
		_horde_paint = _painted(preload("res://game/horde.gdshader"))
	return _horde_paint


## Lets light through a window, as in Scenery.PLACES, onto everything painted. sun is the way it travels.
static func let_the_sun_in(window: Dictionary, sun: Vector3, contact: Texture2D) -> void:
	for material: ShaderMaterial in [paint(), horde_paint(), hurt_paint()]:
		material.set_shader_parameter("contact", contact)
		material.set_shader_parameter("window_at", window.at)
		material.set_shader_parameter("window_size", window.size)
		material.set_shader_parameter("window_turn", window.turn)
		material.set_shader_parameter("window_panes", window.panes)
		material.set_shader_parameter("sun_slope", Vector2(sun.x, sun.z) / -sun.y)


## A square on the floor where a box is about to land.
static func landing_mark(at: Vector3) -> Node3D:
	var mark := Node3D.new()
	mark.position = at
	for side: float in [-0.46, 0.46]:
		for bar: MeshInstance3D in [block(Vector3(1.0, 0.02, 0.1), Palette.MARK, Vector3(0, 0, side), true), block(Vector3(0.1, 0.02, 1.0), Palette.MARK, Vector3(side, 0, 0), true)]:
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mark.add_child(bar)
	return mark


static func cardboard() -> Node3D:
	return model("box")


## A four-legged fighter facing +X. The parts that move are returned by name.
## Everyone in a squad has a coat of their own; the kerchief says whose side they're on.
const DRAWN := 1.24
const COATS := [["cat_ginger", "cat_calico", "cat_silver", "cat_cream"], ["rat_slate", "rat_umber"]]


static func coat(squad: int, which: int) -> String:
	return COATS[squad][which % COATS[squad].size()]


static func fighter(squad: int, which := 0) -> Dictionary:
	var root := Node3D.new()
	var made := model(coat(squad, which))
	# Drawn a little larger than they stand, so they read from up where the camera is.
	made.scale = Vector3.ONE * DRAWN
	root.add_child(made)
	var part := func(name: String) -> Node3D: return made.find_child(name, true, false)
	var legs: Array[Node3D] = []
	for leg in 4:
		legs.append(part.call("leg_%d" % leg))
	var load: Node3D = part.call("load")
	load.scale = Vector3.ONE / DRAWN
	load.add_child(cardboard())
	return {
		"root": root, "body": part.call("body"), "head": part.call("head"), "tail": part.call("tail"),
		"mouth": part.call("mouth"), "load": load, "legs": legs, "leg_height": legs[0].position.y,
		"weapon": &"", "backing": false, "effort": 0.0,
	}


## Just a head, for poking out of a box.
static func face(squad: int, which := 0) -> Node3D:
	var whole := model(coat(squad, which))
	var head: Node3D = whole.find_child("head", true, false)
	for part: Node in [head] + head.find_children("*", "", true, false):
		part.owner = null
	head.get_parent().remove_child(head)
	head.scale = Vector3.ONE * 1.35
	whole.free()
	return head


static func weapon(name: StringName) -> Node3D:
	return Node3D.new() if name == &"claws" else model(name)


static func boss(kind: StringName) -> Dictionary:
	var made := fighter(1)
	made.root.scale = Vector3.ONE * float(Critter.KINDS[kind].size)
	var crown := model("crown")
	crown.position = Vector3(-0.02, 0.17, 0)
	made.head.add_child(crown)
	# What each has on its back is what it's here to do.
	made.load.visible = true
	made.load.get_child(0).visible = kind == &"collector"
	if kind == &"collector":
		var second := cardboard()
		second.scale = Vector3.ONE * 0.7
		second.position = Vector3(-0.05, 1.0, 0.05)
		second.rotation.y = 0.4
		made.load.add_child(second)
		made.load.scale = Vector3.ONE * 0.62
	else:
		var gear := model("iron" if kind == &"flattener" else "fork")
		if kind == &"hunter":
			# Strapped to the side, clear of the crown.
			gear.position = Vector3(0.1, -0.12, 0.26)
		made.load.add_child(gear)
	return made


## Draws every rat of a kind at once, with their legs swinging in the shader.
static func horde(kind: StringName) -> MultiMeshInstance3D:
	var whole := model(kind)
	var meshes := whole.find_children("*", "MeshInstance3D", true, false)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	# Unused, but the Compatibility renderer draws them black without a color each.
	many.use_colors = true
	many.mesh = (meshes[0] as MeshInstance3D).mesh
	many.instance_count = Endless.MOST_AT_ONCE
	many.visible_instance_count = 0
	for place in many.instance_count:
		many.set_instance_color(place, Color.WHITE)
	whole.free()
	var made := MultiMeshInstance3D.new()
	made.multimesh = many
	made.material_override = horde_paint()
	# The wave is all over the arena, so it's never worth asking whether it's in view.
	made.custom_aabb = AABB(Vector3.ZERO, Vector3(ArenaMap.SIZE.x, 3, ArenaMap.SIZE.y))
	return made


static func tank(squad: int) -> Node3D:
	return model("tank_cats" if squad == 0 else "tank_rats")


static func _place(mesh: Mesh, color: Color, at: Vector3, glows: bool) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = material(color, glows)
	made.position = at
	return made
