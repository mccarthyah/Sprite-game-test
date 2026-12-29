extends SubViewport

const ANGLES = [30,40,49,60,70,80,90]
var angle_index = 2
var pitch = deg_to_rad(49.0)
const UNIT = 40.0
const NAMES = ["Marine","Drone","Spitter","Brute"]
var models = []
var pool = [[],[],[],[]]
var camera = Camera3D.new()
var world = Node3D.new()
var hand = Vector2.ZERO
var sockets = []
var rifle = Node3D.new()
var walls = Node3D.new()
var sections = {}
var level = -1
var built_pitch = -1.0
var focus = Vector2(640,420)
var zoom = 1.0

func _ready():
	size = Vector2i(1280,840)
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_2X
	render_target_update_mode = UPDATE_ALWAYS
	add_child(world)
	world.add_child(walls)
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = size.y/UNIT
	tilt(0)
	var env = Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d1dfff")
	env.ambient_light_energy = .68
	camera.environment = env
	for i in 2:
		var light = DirectionalLight3D.new()
		world.add_child(light)
		light.rotation_degrees = Vector3(-48,35 if i==0 else -148,0)
		light.light_energy = 1.32 if i==0 else .9
		light.light_color = Color("ffe7c9") if i==0 else Color("92caff")
	for id in NAMES:
		models.append(load("res://models/"+id+".scn"))
	world.add_child(rifle)
	box(rifle,Vector3(0,0,.18),Vector3(.21,.2,.68),Color("35435b"))
	box(rifle,Vector3(0,.1,.36),Vector3(.09,.055,.55),Color("39ffff"),true)

func box(parent,p,dimensions,color,lit=false):
	var part = MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	part.mesh.size = dimensions
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	if lit:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	part.material_override = mat
	parent.add_child(part)
	part.position = p

func tilt(step):
	angle_index = clampi(angle_index+step,0,ANGLES.size()-1)
	pitch = deg_to_rad(ANGLES[angle_index])
	camera.position = Vector3(0,sin(pitch),cos(pitch))*55
	camera.rotation.x = -pitch
	# Keep the projected wall footprints on the shared collision grid.
	walls.scale.z = sin(deg_to_rad(49.0))/sin(pitch)

func ground(p):
	# Geometry uses one stable world coordinate system. The camera is translated
	# to the current focus in sync(), so scrolling never leaves walls behind.
	return Vector3((p.x-640)/UNIT,0,(p.y-420)/(UNIT*sin(pitch)))

func build_walls(game):
	for child in walls.get_children():
		child.free()
	level = game.revision
	built_pitch = pitch
	sections.clear()
	var w = 64/UNIT
	var d = w/sin(deg_to_rad(49.0))
	for c in game.vault.wall_cells:
		var section = Node3D.new()
		walls.add_child(section)
		sections[c] = section
		var p = ground(game.vault.center(c))+Vector3.DOWN*.34
		p.z /= walls.scale.z
		box(section,p+Vector3.UP*.39,Vector3(w-.02,.78,d-.02),Color("393957"))
		box(section,p+Vector3.UP*.82,Vector3(w-.035,.12,d-.035),Color("44465f"))
		box(section,p+Vector3.UP*.9,Vector3(w-.18,.06,d-.18),Color("363951"))
		if (c.x in [0,18] and c.y%2==0) or (c.y in [0,10] and c.x%4==0):
			box(section,p+Vector3.UP*.99,Vector3(1.05,.12,1.45),Color("616279"))
			box(section,p+Vector3.UP*1.06,Vector3(.9,.04,1.3),Color("292b45"))
		if game.vault.center(c) in game.vault.lamps:
			box(section,p+Vector3.UP*1.09,Vector3(.45,.34,.54),Color("8f5334"))
			box(section,p+Vector3.UP*1.27,Vector3(.55,.07,.63),Color("ffb346"),true)

func place(game,counts,k,p,face,action,t,mult):
	var group = pool[k]
	if group.size()==counts[k]:
		var model = models[k].instantiate()
		world.add_child(model)
		model.set_meta("base_scale",model.scale)
		model.get_node("AnimationPlayer").callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		group.append(model)
	var actor = group[counts[k]]
	counts[k] += 1
	actor.visible = true
	actor.position = ground(p)
	actor.scale = actor.get_meta("base_scale")*game.sets[k].manifest.pixels_per_unit*mult/UNIT
	actor.rotation.y = atan2(face.x if game.inspecting else face.x*sin(pitch),face.y)
	var player = actor.get_node("AnimationPlayer")
	var clip = actor.get_meta("actions")[action]
	if player.current_animation!=clip:
		# Manual seeks do not advance the imported transition clock.
		player.play(clip,0.0)
	player.seek(fmod(t,player.current_animation_length),true)
	if k==0 and action=="move" and not game.inspecting:
		var aim_yaw = actor.rotation.y
		actor.rotation.y = atan2(game.legs.x*sin(pitch),game.legs.y)
		var chest = actor.get_node("Rig/Hips/Chest")
		chest.rotation.y = wrapf(aim_yaw-actor.rotation.y,-PI,PI)
	var socket = actor.get_node(actor.get_meta("socket")).global_position
	var projected = camera.unproject_position(socket)
	if k==0:
		rifle.position = socket
		var aim = projected.direction_to(game.world_to_screen(game.mouse))
		rifle.rotation.y = atan2(aim.x*sin(pitch),aim.y)
		hand = projected
	sockets.append(projected)

func sync(game):
	var counts = [0,0,0,0]
	sockets.clear()
	if game.inspecting:
		# The inspector uses fixed screen-space preview positions.
		focus = Vector2(640,420)
		zoom = 1.0
	else:
		focus = game.camera_focus
		zoom = game.CAMERA_ZOOM
	camera.size = size.y/UNIT/zoom
	# Translate the camera rather than rebuilding or displacing world geometry.
	# This keeps 3D walls, actors, sockets and the 2D camera on the same transform.
	camera.position = Vector3(0,sin(pitch),cos(pitch))*55+ground(focus)
	if level!=game.revision or not is_equal_approx(built_pitch,pitch):
		build_walls(game)
	# Keep revealed walls in memory, but cull geometry outside the camera view.
	# This bounds WebGL work without forgetting terrain as the player moves.
	var view = game.vault.view_rect.grow(256)
	for c in sections:
		sections[c].visible = game.dungeon.seen.has(c) and view.has_point(game.vault.center(c))
	walls.visible = not game.inspecting
	rifle.visible = not game.inspecting
	if game.inspecting:
		for k in 4:
			place(game,counts,k,Vector2(178+k*308,491),Vector2.DOWN.rotated(-TAU*game.direction/16),["idle","move","attack"][game.pose],game.preview_time,2.35)
	else:
		for a in [game.hero]+game.enemies:
			if a.kind!=0 and not game.sight.visible.has(game.vault.cell(a.p)):
				continue
			if a.kind==0 and a.moving:
				place(game,counts,0,a.p,a.face,"move",game.stride,game.SCALES[0])
				continue
			var action = "move" if a.moving else "idle"
			var animation_time = a.walk if a.moving else a.anim
			place(game,counts,a.kind,a.p,a.face,"attack" if a.attack>0 else action,.48-a.attack if a.attack>0 else animation_time,game.SCALES[a.kind])
	for k in 4:
		for i in range(counts[k],pool[k].size()):
			pool[k][i].visible = false
