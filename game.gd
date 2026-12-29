extends Node2D

const Sprites = preload("sprite_set.gd")
const CYAN = Color("53f7ff")
const GOLD = Color("ffc878")
const PINK = Color("ff6797")
const VIOLET = Color("cd79ff")
const WHITE = Color("e8f4ff")
const DIM = Color("9aaec9")
const Dungeon = preload("dungeon.gd")
const Career = preload("career.gd")
const TouchControls = preload("touch_controls.gd")
const DURATION = 300.0
const CAMERA_ZOOM = 1.25
const CAMERA_CENTER = Vector2(640,420)
const PLAYFIELD_RECT = Rect2(32,82,1216,704)
const WEAPON_NAMES = ["Laser","Machine gun","Rocket launcher","Grenades"]
const WEAPON_RECTS = [Rect2(110,525,250,70),Rect2(380,525,250,70),Rect2(650,525,250,70),Rect2(920,525,250,70)]
const SHIELD_DURATION = 30.0
const MAGNET_BOOST = 180.0
var profile = "user://career.cfg"
var career
var dungeon
var sight = preload("sight.gd").new()
var mapping = false
var room
var revision = 0
var remaining = DURATION
var next_wave = 0.0
var wave = 0
var choice = 0
var weapon = 0
var magnet_boost = false
var shield_time = 0.0
var earned = 0
var rescue_time = 0.0
@onready var vault = $Vault
const SOLDIER_SCALE = 1.13
const SCALES = [SOLDIER_SCALE,.88,1.14,1.08]
var selecting = true
var use_models = false
var stage
var pad = -1
var axes = {}
# pointer is a screen-space input position; mouse is a world-space aim point.
var pointer = Vector2(830,415)
var pointer_time = 0.0
var camera_focus = Vector2(640,420)
var camera_offset = Vector2.ZERO
var pad_fire = false
# Auto-fire is enabled for deliberate right-stick aiming, never while idle.
var auto_fire = true
var using_pad = false
var inspecting = false
var pose = 0
var direction = 2
var preview_time = 0.0
var sets = []
var enemies = []
var touch

var orbs = []
var sparks = []
var beams = []
var projectiles = []
var explosions = []
var flow = {}
var hero: Dictionary
var stride = 0.0
var legs = Vector2.RIGHT
const PIXELS_PER_STRIDE = 100.0
var depth = 0
var kills = 0
var state = "ready"
var elapsed = 0.0
var immunity = 0.0
var dash = 0.0
var recharge = 0.0
var dash_dir = Vector2.ZERO
var glow = GradientTexture2D.new()
var font = SystemFont.new()

var mouse = Vector2(830,415)
var audio_players = []
var sounds = {}

func _ready():
	career = Career.new(profile)
	font.font_names = ["Bahnschrift","DejaVu Sans"]
	font.font_weight = 700
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(.5,.5)
	glow.fill_to = Vector2(1,.5)
	glow.width = 128
	glow.height = 128
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0,.3,1])
	glow.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.45),Color(1,1,1,0)])
	for name_ in ["Marine","Drone","Spitter","Brute"]:
		var sheet = Sprites.new()
		var layers = ["color","upper","lower"] if name_=="Marine" else ["color"]
		var err = sheet.open("res://sprites/"+name_+".zip",layers)
		if err != OK:
			push_error("Cannot open "+name_)
			get_tree().quit(1)
			return
		sets.append(sheet)
	make_sounds()
	Input.joy_connection_changed.connect(connection)
	for device in Input.get_connected_joypads():
		connection(device,true)
	if Input.has_method("set_emulate_mouse_from_touch"):
		Input.set_emulate_mouse_from_touch(false)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	start(0)
	touch = TouchControls.new()
	touch.game = self
	add_child(touch)

func make_sounds():
	for pitch in [1300,240,90,640]:
		var data = PackedByteArray()
		var length = 3000 if pitch>500 else 6000
		for i in length:
			var t = float(i)/length
			var wave = sin(TAU*pitch*i/22050.0*(1-.44*t))
			if pitch<500:
				wave += randf_range(-.7,.7)
			data.append(int(128+wave*63*pow(1-t,2)))
		var stream = AudioStreamWAV.new()
		stream.mix_rate = 22050
		stream.format = AudioStreamWAV.FORMAT_8_BITS
		stream.data = data
		sounds[pitch] = stream
	for i in 8:
		var player = AudioStreamPlayer.new()
		add_child(player)
		audio_players.append(player)

func sound(pitch):
	var player = audio_players.pop_front()
	player.stream = sounds[pitch]
	player.volume_db = -14 if pitch==1300 else -8
	player.play()
	audio_players.append(player)

func unit(kind, p):
	var hp = [100,3,4,8,12][kind]
	return {"kind":kind,"p":p,"hp":hp,"max":hp,"face":Vector2.RIGHT,
		"cool":0.0 if kind==0 else randf_range(1,2.5),"flash":0.0,
		"moving":false,"walk":randf()*1.2,"anim":randf(),"attack":0.0}

func start(level):
	depth = level
	if level==0:
		# Pickups last for the current run; a new run starts with a clean slate.
		magnet_boost = false
		shield_time = 0.0
	stride = 0.0
	legs = Vector2.RIGHT
	kills = 0
	earned = 0
	remaining = DURATION
	next_wave = 4.0
	wave = 0
	dash = 0
	recharge = 0
	revision += 1
	dungeon = Dungeon.new(randi())
	vault.build_world(dungeon,depth)
	enemies.clear()
	hero = unit(0,vault.center(dungeon.room_center(Dungeon.START)))
	hero.max = 100+20*career.ranks[0]
	hero.hp = hero.max
	enter(Dungeon.START,Vector2i.ZERO)
	state = "ready" if selecting else "play"
	update_camera()

## Explicit entry is used by tests and stage setup. Normal play calls
## transition() instead, which only changes the current room label and never
## moves the hero or rebuilds the world.
func enter(coord,travel):
	room = coord
	revision += 1
	flow.clear()
	for group in [orbs,sparks,beams,projectiles,explosions]:
		group.clear()
	var local = Dungeon.MID if travel==Vector2i.ZERO else dungeon.door(-travel)+travel
	hero.p = vault.center(dungeon.global_cell(coord,local))
	hero.moving = false
	immunity = .8 if travel==Vector2i.ZERO else maxf(immunity,.12)
	dash = 0
	activate_room(coord)
	for e in enemies:
		e.face = e.p.direction_to(hero.p)
	sight.revision = -1
	sight.update(self)
	update_camera()

func activate_room(coord):
	var data = dungeon.rooms[coord]
	data.visited = true
	if data.activated:
		return
	data.activated = true
	reinforce(4+mini(6,depth+int(pressure()*4)))

func pressure():
	return 1.0-remaining/DURATION

func room_spawn_points(coord):
	var points = []
	var o = dungeon.origin(coord)
	for y in [1,9]:
		for x in [1,4,7,11,14,17]:
			points.append(vault.center(o+Vector2i(x,y)))
	for x in [1,17]:
		for y in [3,5,7]:
			points.append(vault.center(o+Vector2i(x,y)))
	return points

func reinforce(count):
	var points = room_spawn_points(room)
	points.shuffle()
	var room_count = 0
	for e in enemies:
		if dungeon.room_at(vault.cell(e.p))==room:
			room_count += 1
	var cap = mini(32,16+int(pressure()*14)+depth*2)
	for p in points:
		if count<=0 or room_count>=cap:
			break
		if p.distance_to(hero.p)<325 or enemies.any(func(e): return e.p.distance_to(p)<35):
			continue
		var roll = randf()
		var kind = 1 if roll<.65 else (2 if roll<.87 else 3)
		var alien = unit(kind,p)
		alien.hp += floori(depth/3.0)
		alien.max = alien.hp
		enemies.append(alien)
		dungeon.rooms[room].guards.append(alien)
		room_count += 1
		burst(p,VIOLET,8)
		count -= 1

func wave_delay():
	return maxf(1.35,6.0-3.6*pressure()-.42*depth)

func clock_step(dt):
	remaining = maxf(0,remaining-dt)
	if remaining<.00001:
		remaining = 0
		state = "rescue"
		rescue_time = 0
		sound(640)
		career.save()
		return
	next_wave -= dt
	if next_wave<=0:
		wave += 1
		reinforce(2+int(pressure()*5)+mini(5,depth)+(3 if wave%5==0 else 0))
		next_wave += wave_delay()

func magnet():
	return 135+48*career.ranks[4]+(MAGNET_BOOST if magnet_boost else 0)

func pickup_position(coord: Vector2i, kind: String) -> Vector2:
	var p = vault.center(dungeon.room_center(coord))
	if kind=="magnet":
		return p+Vector2(-42,0)
	if kind=="shield":
		return p+Vector2(42,0)
	return p

func update_shield(dt):
	shield_time = maxf(0.0,shield_time-dt)

func loot(dt):
	var gained = 0
	for coord in dungeon.rooms:
		var data = dungeon.rooms[coord]
		var middle = vault.center(dungeon.room_center(coord))
		if data.med and hero.hp<hero.max and hero.p.distance_to(middle)<40:
			data.med = false
			hero.hp = mini(hero.max,hero.hp+30)
			burst(hero.p,CYAN,14)
			sound(640)
		var magnet_pickup = pickup_position(coord,"magnet")
		if data.magnet and hero.p.distance_to(magnet_pickup)<40:
			data.magnet = false
			magnet_boost = true
			burst(magnet_pickup,GOLD,18)
			sound(640)
		var shield_pickup = pickup_position(coord,"shield")
		if data.shield and hero.p.distance_to(shield_pickup)<40:
			data.shield = false
			shield_time = SHIELD_DURATION
			burst(shield_pickup,CYAN,18)
			sound(640)
		for gem in data.drops.duplicate():
			if gem.p.distance_to(hero.p)<=magnet():
				gem.pull = true
			if gem.pull:
				gem.p = gem.p.move_toward(hero.p,660*dt)
				if gem.p.distance_to(hero.p)<20:
					gained += gem.value
					data.drops.erase(gem)
	if gained:
		earned += gained
		career.xp += gained
		career.save()
		burst(hero.p,GOLD,5)

func transition(_motion):
	# Walking through a carved doorway simply changes which room's guards and
	# map label are current. There is no enter()/teleport/rebuild here.
	var next_room = dungeon.room_at(vault.cell(hero.p))
	if next_room!=room:
		room = next_room
		activate_room(room)
		sight.revision = -1
		sight.update(self)

func workshop(result):
	state = result
	choice = career.NAMES.size()
	career.save()

func workshop_input(key):
	if key in [KEY_UP,KEY_DOWN,KEY_W,KEY_S]:
		choice = posmod(choice+(-1 if key in [KEY_UP,KEY_W] else 1),career.NAMES.size()+1)
	if key in [KEY_ENTER,KEY_SPACE]:
		if choice==career.NAMES.size():
			if state=="rescued":
				start(depth+1)
			else:
				# Each new run returns to the weapon/renderer opening screen;
				# rescued stages keep the weapon chosen for that run.
				selecting = true
				weapon = 0
				start(0)
		elif career.buy(choice):
			sound(640)
		else:
			sound(90)

func connection(device,connected):
	if connected or device==pad:
		pad = device if connected else -1
		using_pad = connected
		pad_fire = false
		axes.clear()
		if not connected and state=="play":
			state = "paused"

func stick(x,y):
	var raw = Vector2(axes.get(x,0.0),axes.get(y,0.0))
	return raw.normalized()*clampf((raw.length()-.21)/.79,0,1)

func world_to_screen(p: Vector2) -> Vector2:
	return camera_offset+p*CAMERA_ZOOM

func screen_to_world(p: Vector2) -> Vector2:
	return (p-camera_offset)/CAMERA_ZOOM

func set_pointer_screen(p: Vector2):
	pointer = p
	pointer_time = .32
	mouse = screen_to_world(p)

func set_pointer_world(p: Vector2):
	mouse = p
	pointer = world_to_screen(p)
	pointer_time = .32

func update_camera():
	if hero.is_empty() or dungeon==null or vault.world_size==Vector2i.ZERO:
		return
	var old_offset = camera_offset
	var old_focus = camera_focus
	var old_view = vault.view_rect
	var old_position = vault.position
	var old_scale = vault.scale
	var world_min = vault.BASE
	var world_max = vault.BASE+Vector2(vault.world_size)*vault.TILE
	var desired = CAMERA_CENTER-hero.p*CAMERA_ZOOM
	var minimum = PLAYFIELD_RECT.end-world_max*CAMERA_ZOOM
	var maximum = PLAYFIELD_RECT.position-world_min*CAMERA_ZOOM
	camera_offset = Vector2(clampf(desired.x,minimum.x,maximum.x),clampf(desired.y,minimum.y,maximum.y))
	camera_focus = screen_to_world(CAMERA_CENTER)
	vault.position = camera_offset
	vault.scale = Vector2.ONE*CAMERA_ZOOM
	var top_left = screen_to_world(PLAYFIELD_RECT.position)
	var bottom_right = screen_to_world(PLAYFIELD_RECT.end)
	vault.view_rect = Rect2(top_left,bottom_right-top_left)
	# Detailed floor/masonry redraws are expensive in the Web renderer. Only
	# rebuild them when the camera or vault transform actually changes.
	if old_offset!=camera_offset or old_focus!=camera_focus or old_view!=vault.view_rect or old_position!=vault.position or old_scale!=vault.scale:
		vault.queue_redraw()
	if stage and not inspecting:
		stage.focus = camera_focus
		stage.zoom = CAMERA_ZOOM
		stage.camera.size = stage.size.y/stage.UNIT/CAMERA_ZOOM

func change_mode(enabled):
	use_models = enabled
	vault.show_masonry = not enabled
	vault.queue_redraw()
	if enabled and not stage:
		stage = preload("models.gd").new()
		add_child(stage)
	if stage:
		stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
		if enabled:
			stage.sync(self)

func _process(_dt):
	update_camera()
	if use_models:
		stage.sync(self)

func _input(event):
	if touch and touch.handle_event(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadMotion or event is InputEventJoypadButton:
		if event.device!=pad:
			if event is InputEventJoypadMotion and absf(event.axis_value)<.25:
				return
			connection(event.device,true)
		if event is InputEventJoypadMotion:
			axes[event.axis] = event.axis_value
			if selecting and event.axis==JOY_AXIS_LEFT_X and absf(event.axis_value)>.6:
				change_mode(event.axis_value>0)
			if absf(event.axis_value)>.23:
				using_pad = true
			return
		using_pad = true
		if event.button_index==JOY_BUTTON_RIGHT_SHOULDER:
			pad_fire = event.pressed
		if not event.pressed:
			return
		var bindings = {JOY_BUTTON_A:KEY_SPACE,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_V,
			JOY_BUTTON_RIGHT_STICK:KEY_F,JOY_BUTTON_LEFT_SHOULDER:KEY_M,JOY_BUTTON_Y:KEY_TAB,JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_BACK:KEY_R,
			JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,
			JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT}
		press(bindings.get(event.button_index,KEY_NONE))
		return
	if event is InputEventMouseButton and event.pressed and selecting and touch:
		# The same menu hit targets work for mouse and touch without turning a
		# menu click into an explicit gameplay shot.
		if touch._menu_press(event.position):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		if event is InputEventMouseButton or not using_pad or event.relative.length()>1:
			using_pad = false
			set_pointer_screen(event.position)
	if event is InputEventKey and event.pressed:
		using_pad = false
	if event is InputEventKey and event.pressed and not event.echo:
		press(event.keycode)

func press(key):
	if mapping:
		if key in [KEY_M,KEY_ESCAPE]:
			mapping = false
		return
	if key==KEY_M and state=="play" and not inspecting:
		mapping = true
		return
	if state in ["dead","rescued","retired"]:
		workshop_input(key)
		return
	if state=="rescue":
		return
	if use_models and not selecting and key in [KEY_UP,KEY_DOWN]:
		stage.tilt(1 if key==KEY_UP else -1)
		stage.sync(self)
		return
	if selecting:
		# Number keys provide direct weapon choice; arrows cycle the same four
		# options. Renderer selection remains on the left/right controls.
		if key in [KEY_1,KEY_2,KEY_3,KEY_4]:
			weapon = key-KEY_1
		elif key in [KEY_UP,KEY_DOWN]:
			weapon = posmod(weapon+(-1 if key==KEY_UP else 1),WEAPON_NAMES.size())
		elif key in [KEY_LEFT,KEY_RIGHT,KEY_V]:
			change_mode(not use_models if key==KEY_V else key==KEY_RIGHT)
		elif key in [KEY_SPACE,KEY_ENTER]:
			selecting = false
			state = "play"
		return
	if key==KEY_F and not inspecting:
		auto_fire = not auto_fire
		return
	if key==KEY_V:
		change_mode(not use_models)
		return
	if key!=KEY_NONE:
		if key==KEY_TAB:
			inspecting = not inspecting
			return
		if inspecting:
			if key in [KEY_LEFT,KEY_RIGHT]:
				direction = posmod(direction+(1 if key==KEY_RIGHT else -1),16)
			if key==KEY_SPACE:
				pose = (pose+1)%3
				preview_time = 0
			if key==KEY_ESCAPE:
				inspecting = false
			return
		if key==KEY_R:
			workshop("retired")
			return
		if key==KEY_ESCAPE and state in ["play","paused"]:
			state = "paused" if state=="play" else "play"
		if key==KEY_SPACE and state in ["ready","play"] and recharge<=0:
			state = "play"
			dash_dir = move_input()
			if dash_dir==Vector2.ZERO:
				dash_dir = hero.face
			dash = .15
			immunity = maxf(.28,immunity)
			recharge = 1.6
			sound(640)

func move_input():
	if touch and touch.move_active():
		return touch.move_vector
	if using_pad:
		return stick(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)
	return Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))).normalized()

func blocked(p: Vector2, radius: float):
	for offset in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		if vault.walls.has(vault.cell(p+offset*radius)):
			return true
	return false

func slide(actor, v: Vector2):
	for step in [Vector2(v.x,0),Vector2(0,v.y)]:
		if not blocked(actor.p+step,15):
			actor.p += step

# One reverse breadth-first search supplies a route for the whole swarm.
func routes():
	var goal = vault.cell(hero.p)
	if flow.get(goal)==goal:
		return
	flow.clear()
	flow[goal] = goal
	var queue = [goal]
	var index = 0
	while index<queue.size():
		var c = queue[index]
		index += 1
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var n = c+d
			if not flow.has(n) and not vault.walls.has(n):
				flow[n] = c
				queue.append(n)

func clear_path(a: Vector2,b: Vector2,r=0):
	var steps = ceili(a.distance_to(b)/14)
	for i in range(1,steps):
		if blocked(a.lerp(b,float(i)/steps),r):
			return false
	return true

func burst(p,color,n):
	for i in n:
		sparks.append([p,Vector2.RIGHT.rotated(randf()*TAU)*randf_range(40,210),color,randf_range(.12,.38)])

func hurt(amount):
	if shield_time>0:
		burst(hero.p,CYAN,8)
		sound(640)
		return
	if immunity>0:
		return
	immunity = .65
	hero.hp = maxi(0,hero.hp-amount)
	sound(90)
	burst(hero.p,PINK,14)
	if hero.hp==0:
		workshop("dead")

# Follow actual displacement so walls stop the gait. Reverse the walk cycle
# when backing up rather than twisting the waist through 180 degrees.
func update_stride(delta_pos: Vector2):
	# Advance the legs independently of the aim direction.
	hero.moving = delta_pos.length_squared()>.0001
	if not hero.moving:
		return
	var sign_dir = -1 if delta_pos.normalized().dot(hero.face)<-.05 else 1
	legs = delta_pos.normalized()*sign_dir
	stride = fposmod(stride + sign_dir*delta_pos.length()/PIXELS_PER_STRIDE,1.0)

func frame(actor):
	if actor.kind==0 and actor.moving:
		var lower = sets[0].sample("move",legs,stride,"lower")
		var upper = sets[0].sample("move",actor.face,stride,"upper")
		var offset = lower.waist-upper.waist
		upper.origin -= offset
		upper.socket += offset
		upper.lower = lower
		return upper
	var action = "move" if actor.moving else "idle"
	var t = actor.walk if actor.moving else actor.anim
	if actor.attack>0:
		action = "attack"
		t = .48-actor.attack
	return sets[actor.kind].sample(action,actor.face,t)

func damage_enemy(target, amount: float):
	if target==null or not enemies.has(target):
		return
	target.hp -= amount
	target.flash = .08
	if target.hp>=.0001:
		return
	burst(target.p,VIOLET,26)
	sound(240)
	var target_room = dungeon.room_at(vault.cell(target.p))
	dungeon.rooms[target_room].drops.append({"p":target.p,"value":[0,2,3,5][target.kind],"pull":false})
	enemies.erase(target)
	kills += 1

func fire_hitscan(start_pos: Vector2, dir: Vector2, damage: float, color: Color):
	var end = start_pos
	var target = null
	var world_bounds = Rect2(vault.BASE,Vector2(vault.world_size)*vault.TILE)
	for i in 250:
		end += dir*6
		if not world_bounds.has_point(end) or vault.walls.has(vault.cell(end)):
			break
		for e in enemies:
			if end.distance_to(e.p-Vector2(0,15))<[0,23,23,31,34][e.kind]:
				target = e
				break
		if target:
			break
	beams.append([start_pos,end,.088,color])
	burst(end,color,4)
	if target:
		damage_enemy(target,damage)

func launch_projectile(start_pos: Vector2, dir: Vector2):
	if weapon==2:
		projectiles.append({"p":start_pos,"v":dir*470.0,"kind":"rocket","life":2.2,
			"radius":92.0,"damage":5.0+depth*.5})
	else:
		projectiles.append({"p":start_pos,"v":dir*330.0,"kind":"grenade","life":.75,
			"radius":128.0,"damage":7.0+depth})
	burst(start_pos,GOLD,6)

func explode_projectile(projectile):
	var p = projectile.p
	explosions.append({"p":p,"radius":projectile.radius,"time":.32,"duration":.32})
	burst(p,GOLD,20)
	sound(90)
	for e in enemies.duplicate():
		if e.p.distance_to(p)<=projectile.radius:
			damage_enemy(e,projectile.damage)

func update_projectiles(dt: float):
	var world_bounds = Rect2(vault.BASE,Vector2(vault.world_size)*vault.TILE)
	for projectile in projectiles.duplicate():
		var previous = projectile.p
		projectile.p += projectile.v*dt
		projectile.life -= dt
		var remove = false
		if projectile.kind=="rocket":
			if not world_bounds.has_point(projectile.p) or blocked(projectile.p,5):
				explode_projectile(projectile)
				remove = true
			else:
				for e in enemies:
					if projectile.p.distance_to(e.p-Vector2(0,15))<28:
						explode_projectile(projectile)
						remove = true
						break
		elif blocked(projectile.p,5):
			# Grenades stop at masonry but still explode on their fuse.
			projectile.p = previous
			projectile.v = Vector2.ZERO
		if projectile.life<=0 and not remove:
			explode_projectile(projectile)
			remove = true
		if remove:
			projectiles.erase(projectile)
	for explosion in explosions.duplicate():
		explosion.time -= dt
		if explosion.time<=0:
			explosions.erase(explosion)

func shoot():
	var start_pos = hero.p+frame(hero).socket*SOLDIER_SCALE
	if use_models:
		stage.sync(self)
		start_pos = screen_to_world(stage.hand)
	var dir = start_pos.direction_to(mouse)
	if dir==Vector2.ZERO:
		dir = hero.face
	if weapon==2:
		hero.cool = .72/(1+.15*career.ranks[2])
		sound(240)
		launch_projectile(start_pos,dir)
		return
	if weapon==3:
		hero.cool = 1.05/(1+.15*career.ranks[2])
		sound(240)
		launch_projectile(start_pos,dir)
		return
	hero.cool = (.065 if weapon==1 else .105)/(1+.15*career.ranks[2])
	sound(1300)
	if weapon==1:
		dir = dir.rotated(randf_range(-.045,.045))
	var damage = (.65 if weapon==1 else 1.0)*(1+.2*career.ranks[1])
	fire_hitscan(start_pos,dir,damage,GOLD if weapon==1 else CYAN)

func swarm(dt):
	routes()
	for e in enemies:
		e.cool -= dt
		e.flash -= dt
		e.attack -= dt
		var dist = e.p.distance_to(hero.p)
		var visible = clear_path(e.p,hero.p,14)
		var dest = hero.p
		var c = vault.cell(e.p)
		if not visible and flow.has(c):
			dest = vault.center(flow[c])
			if not clear_path(e.p,dest,15):
				dest = vault.center(c)
		e.face = e.p.direction_to(dest)
		var ranged = e.kind==2 and visible and dist<345
		e.moving = not ranged and dist>30
		var v = e.face*[0,89,62,51][e.kind]*(1+.35*pressure()+.08*depth) if e.moving else Vector2.ZERO
		for other in enemies:
			if other!=e and other.p.distance_to(e.p)<42:
				v += other.p.direction_to(e.p)*49
		var previous_enemy_p = e.p
		slide(e,v*dt)
		var traveled = e.p.distance_to(previous_enemy_p)
		if e.moving and traveled>.001:
			# Travel lasts 1.2 seconds in the supplied alien clips. Advancing
			# by displacement keeps the gait visible and stops it at walls.
			e.walk = fmod(e.walk+traveled/75.0,1.2)
		e.moving = e.moving and traveled>.001
		if e.cool<=0 and (ranged or (dist<43 and visible)):
			e.attack = .48
			e.cool = 1.9 if ranged else .8
			if ranged:
				orbs.append([e.p,e.face*221])
			else:
				hurt((16 if e.kind==3 else 8)+depth)
	for orb in orbs.duplicate():
		orb[0] += orb[1]*dt
		if blocked(orb[0],5):
			orbs.erase(orb)
		elif orb[0].distance_to(hero.p)<24:
			hurt(10+depth)
			orbs.erase(orb)

func update_facing(motion: Vector2,fire: bool,dt: float):
	var origin = hero.p-Vector2(0,20)
	pointer_time = maxf(0,pointer_time-dt)
	if touch and touch.aim_vector.length()>.06:
		hero.face = touch.aim_vector.normalized()
		mouse = origin+hero.face*235
		return
	if using_pad:
		var aim = stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
		if aim.length()>.06:
			hero.face = aim.normalized()
		elif motion!=Vector2.ZERO:
			hero.face = motion.normalized()
		# Retain the last heading when both sticks return to center.
		mouse = origin+hero.face*235
		return
	if fire or pointer_time>0:
		mouse = screen_to_world(pointer)
		if mouse!=origin:
			hero.face = origin.direction_to(mouse)
		return
	if motion!=Vector2.ZERO:
		hero.face = motion.normalized()
	mouse = origin+hero.face*235

func _physics_process(dt):
	queue_redraw()
	if selecting or mapping:
		return
	if inspecting:
		preview_time += dt
		return
	if state=="rescue":
		rescue_time += dt
		if rescue_time>=2:
			workshop("rescued")
		return
	if state!="play":
		return
	elapsed += dt
	update_shield(dt)
	for actor in enemies+[hero]:
		actor.anim += dt
	var motion = move_input()
	var fire = (pad_fire or axes.get(JOY_AXIS_TRIGGER_RIGHT,0.0)>.35) if using_pad else Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if touch:
		fire = fire or touch.is_firing()
		touch.clear_fire_pulse()
	clock_step(dt)
	if state!="play":
		return
	for beam in beams.duplicate():
		beam[2] -= dt
		if beam[2]<=0:
			beams.erase(beam)
	for spark in sparks.duplicate():
		spark[3] -= dt
		spark[0] += spark[1]*dt
		if spark[3]<=0:
			sparks.erase(spark)
	immunity -= dt
	recharge -= dt
	dash -= dt
	hero.cool -= dt
	var previous = hero.p
	if dash>0:
		burst(hero.p,CYAN,3)
	slide(hero,(dash_dir*890 if dash>0 else motion*240*(1+.07*career.ranks[3]))*dt)
	sight.update(self)
	var stick_aim = using_pad and stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y).length()>.06
	if touch and touch.aim_vector.length()>.06:
		stick_aim = true
	# There is no idle auto-target shot. Auto-fire is a right-stick action;
	# the dedicated fire button, mouse button and trigger remain explicit fire.
	update_facing(dash_dir if dash>0 else motion,fire,dt)
	fire = fire or (auto_fire and stick_aim)
	update_stride(hero.p-previous)
	if fire and hero.cool<=0:
		shoot()
	update_projectiles(dt)
	loot(dt)
	swarm(dt)
	if state=="play":
		transition(motion)
	update_camera()

func light(p,color,r,alpha):
	draw_texture_rect(glow,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(color,alpha))

func label(p,s,size,color,width=0,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(font,p,s,align,width,size,color)

func bar(p,ratio,w,color):
	draw_rect(Rect2(p-Vector2(2,2),Vector2(w+4,8)),Color("10101d"))
	draw_rect(Rect2(p,Vector2(w*ratio,4)),color)

func ring(p,r,color):
	draw_arc(p,r,0,TAU,56,color,2,true)

func draw_actor(a):
	var p = a.p
	var player = a==hero
	var sample = {} if use_models else frame(a)
	var scale_factor = SCALES[a.kind]
	if player:
		light(p,CYAN,84,.22)
		ring(p,29,CYAN)
		if shield_time>0:
			light(p,CYAN,58,.28)
			ring(p,38+sin(elapsed*5)*2,CYAN)
		var v = a.face
		draw_colored_polygon([p+v*39,p+v*29+v.orthogonal()*6,p+v*29-v.orthogonal()*6],CYAN)
	else:
		# A restrained violet ground glow keeps monsters readable against floors.
		light(p,PINK if a.kind==3 else VIOLET,34,.14)
		ring(p,23 if a.kind==3 else 19,Color(PINK if a.kind==3 else VIOLET,.34))
	if use_models:
		if not player and a.hp<a.max:
			bar(p-Vector2(19,56),float(a.hp)/a.max,38,PINK)
		if a.flash>0 or (player and immunity>0):
			light(p,PINK,40,.55)
		return
	var tint = Color.WHITE if player else Color(1.35,1.25,1.3)
	if a.flash>0 or (player and immunity>0 and sin(elapsed*42)>0):
		tint = Color(2.7,2.5,2.5)
	if sample.has("lower"):
		var lower = sample.lower
		var leg_rect = Rect2(p-lower.origin*scale_factor,Vector2(lower.region.size)*scale_factor)
		draw_texture_rect_region(lower.texture,leg_rect,lower.region,tint)
	var rect = Rect2(p-sample.origin*scale_factor,Vector2(sample.region.size)*scale_factor)
	draw_texture_rect_region(sample.texture,rect,sample.region,tint)
	if player:
		var hand = p+sample.socket*scale_factor
		var dir = hand.direction_to(mouse)
		draw_line(hand-dir*7,hand+dir*24,Color("0c1221"),10)
		draw_line(hand,hand+dir*21,Color("8196aa"),6)
		draw_line(hand+dir*5,hand+dir*24,CYAN,2)
		light(hand+dir*23,CYAN,17,.8)
	elif a.hp<a.max:
		bar(p-Vector2(19,56),float(a.hp)/a.max,38,PINK)

func _draw():
	draw_set_transform(Vector2.ZERO)
	if mapping:
		sight.atlas(self)
		return
	if inspecting:
		draw_inspector()
		return
	update_camera()
	var world_scale = Vector2.ONE*CAMERA_ZOOM
	draw_set_transform(camera_offset,0,world_scale)
	draw_loot()
	var actors = enemies.duplicate()
	actors.append(hero)
	actors.sort_custom(func(a,b):return a.p.y<b.p.y)
	for a in actors:
		draw_set_transform(camera_offset+a.p*CAMERA_ZOOM,0,Vector2(CAMERA_ZOOM,CAMERA_ZOOM*.48))
		draw_circle(Vector2.ZERO,25 if a.kind==3 else 19,Color(0,0,0,.47))
		draw_set_transform(camera_offset,0,world_scale)
		draw_actor(a)
	if use_models:
		# The SubViewport already renders in screen space.
		draw_set_transform(Vector2.ZERO)
		draw_texture(stage.get_texture(),Vector2.ZERO)
		draw_set_transform(camera_offset,0,world_scale)
	for p in vault.lamps:
		if not vault.view_rect.grow(160).has_point(p):
			continue
		var flicker = sin(elapsed*9+p.x+p.y)
		light(p,Color("ff832d"),122+9*flicker,.45)
		light(p,GOLD,41,.82)
		draw_colored_polygon([p+Vector2(-8,0),p+Vector2(-5,-15),p+Vector2(4*flicker,-26),p+Vector2(8,0)],Color("ff932d"))
		draw_circle(p-Vector2(0,6),6,Color("fff8bc"))
		for i in 3:
			draw_circle(p+Vector2(sin(i*2+elapsed*3)*9,-fmod(elapsed*25+i*14,42)),1.6,GOLD)
	for orb in orbs:
		light(orb[0],PINK,38,.85)
		draw_circle(orb[0],8,PINK)
		draw_circle(orb[0],4,WHITE)
	for b in beams:
		var beam_color = b[3] if b.size()>3 else CYAN
		for w in [17,8,4]:
			draw_line(b[0],b[1],Color(beam_color,b[2]*11*4/w),w,true)
		draw_line(b[0],b[1],Color.WHITE,2,true)
		light(b[1],beam_color,38,.86)
	for projectile in projectiles:
		var p = projectile.p
		if projectile.kind=="rocket":
			light(p,GOLD,48,.72)
			draw_line(p,p-projectile.v.normalized()*22,PINK,7,true)
			draw_circle(p,7,GOLD)
			draw_circle(p,3,WHITE)
		else:
			light(p,GOLD,28,.45)
			draw_circle(p,8,GOLD)
			draw_arc(p,11,0,TAU*clampf(projectile.life/.75,0,1),24,CYAN,2,true)
	for explosion in explosions:
		var progress = 1.0-explosion.time/explosion.duration
		light(explosion.p,GOLD,explosion.radius*.65,.35*(1-progress))
		ring(explosion.p,explosion.radius*progress,Color(GOLD,1-progress))
	for s in sparks:
		draw_line(s[0],s[0]+s[1]*.035,Color(s[2],minf(1,s[3]*7)),3,true)
	sight.shade(self)
	draw_exits()
	draw_set_transform(Vector2.ZERO)
	sight.screen_frame(self)
	hud()
	if state in ["rescued","dead","retired"]:
		draw_workshop()
		return
	if state=="rescue":
		draw_rescue()
		return
	if selecting:
		draw_rect(Rect2(0,0,1280,840),Color(.02,.03,.07,.74))
		label(Vector2(0,305),"R I F T W A T C H",44,WHITE,1280,1)
		for i in 2:
			var x = 326+i*324
			var active = i==int(use_models)
			draw_rect(Rect2(x,365,304,92),Color("153448") if active else Color("121b2e"))
			draw_rect(Rect2(x,365,304,92),CYAN if active else DIM,false,2)
			label(Vector2(x,421),["2D   /   Sprites","3D   /   Models"][i],26,WHITE if active else DIM,304,1)
		label(Vector2(0,500),"CHOOSE YOUR WEAPON",20,GOLD,1280,1)
		var descriptions = ["Precise hitscan","Rapid fire","Impact blast","Timed area blast"]
		for i in WEAPON_RECTS.size():
			var rect = WEAPON_RECTS[i]
			var active = i==weapon
			draw_rect(rect,Color("204258") if active else Color("121b2e"))
			draw_rect(rect,CYAN if active else DIM,false,2)
			label(Vector2(rect.position.x+14,rect.position.y+29),str(i+1),22,CYAN if active else DIM)
			label(Vector2(rect.position.x+42,rect.position.y+29),WEAPON_NAMES[i],20,WHITE if active else DIM)
			label(Vector2(rect.position.x+14,rect.position.y+55),descriptions[i],14,DIM)
		label(Vector2(0,615),"1-4 / Up-Down   Weapon       Left-Right   Renderer",18,GOLD,1280,1)
		if not (touch and touch.touch_mode):
			label(Vector2(0,665),"Enter / A   Start run       V   Switch renderer in game",20,CYAN,1280,1)
		label(Vector2(0,755),"Survive five minutes for rescue. Follow cyan arrows and collect gold XP.",19,WHITE,1280,1)
		return
	if state=="paused":
		draw_rect(Rect2(0,0,1280,840),Color(.018,.025,.06,.79))
		label(Vector2(0,405),"PAUSED",52,WHITE,1280,1)
		if not (touch and touch.touch_mode):
			label(Vector2(0,451),"Start   Resume      Back   End run" if using_pad else "Esc   Resume      R   End run",20,CYAN,1280,1)
	if not (touch and touch.touch_mode):
		var cursor = world_to_screen(mouse) if using_pad else pointer
		for i in 4:
			var v = Vector2.RIGHT.rotated(i*PI/2)
			draw_line(cursor+v*6,cursor+v*15,Color("0a1926"),5)
			draw_line(cursor+v*6,cursor+v*15,WHITE,2)
		draw_circle(cursor,2,CYAN)

func camera_hint(y):
	if use_models:
		if touch and touch.touch_mode:
			label(Vector2(0,y),"Touch  Up/Down   %d°"%stage.ANGLES[stage.angle_index],16,CYAN,1280,1)
		else:
			var controls = "D-pad" if using_pad else "Arrows"
			label(Vector2(0,y),"%s ↑ ↓   %d°"%[controls,stage.ANGLES[stage.angle_index]],16,CYAN,1280,1)

func hud():
	if use_models:
		if touch and touch.touch_mode:
			label(Vector2(734,39),"Touch  %d°"%stage.ANGLES[stage.angle_index],16,CYAN,167,1)
		else:
			label(Vector2(734,39),("D-pad" if using_pad else "Arrows")+" ↑ ↓  %d°"%stage.ANGLES[stage.angle_index],16,CYAN,167,1)
	label(Vector2(38,37),"VITALS",17,CYAN)
	label(Vector2(210,37),"%03d / %03d"%[hero.hp,hero.max],17,WHITE)
	for i in 20:
		draw_rect(Rect2(39+13*i,48,11,10),(CYAN if hero.hp>30 else PINK) if i*hero.max<hero.hp*20 else Color("30364c"))
	label(Vector2(338,37),"DASH",17,DIM)
	bar(Vector2(338,51),clampf(1-recharge/1.6,0,1),88,CYAN)
	label(Vector2(38,76),"%d %s"%[weapon+1,WEAPON_NAMES[weapon]],13,GOLD)
	label(Vector2(220,76),"MAGNET +" if magnet_boost else "MAGNET",13,GOLD if magnet_boost else DIM)
	label(Vector2(350,76),"SHIELD %.1fs"%shield_time if shield_time>0 else "SHIELD --",13,CYAN if shield_time>0 else DIM)
	var seconds = ceili(remaining)
	label(Vector2(0,24),"STAGE %02d    /    RESCUE IN"%(depth+1),15,GOLD,1280,1)
	label(Vector2(0,58),"%02d:%02d"%[seconds/60,seconds%60],32,PINK if remaining<=30 else WHITE,1280,1)
	for i in 3:
		var x = 905+116*i
		label(Vector2(x,29),["XP","SWARM","KILLS"][i],15,[GOLD,PINK,DIM][i])
		label(Vector2(x,56),str([career.xp,wave+1,kills][i]),23,WHITE)
	draw_map()
	label(Vector2(119,819),"Sector %s%d"%[char(65+room.x),room.y+1],17,CYAN)
	var mode = "R3 AUTO" if auto_fire else "MANUAL"
	label(Vector2(230,819),mode,17,GOLD if auto_fire else DIM)
	var help = "Left stick Move   Right stick Aim/auto-fire   FIRE   DASH   MAP   II Pause" if touch and touch.touch_mode and auto_fire else "Left stick Move   Right stick Aim   FIRE   DASH   MAP   II Pause" if touch and touch.touch_mode else ("LS  Move   RS  Aim/auto-fire   RT  Fire   A  Dash   X  2D/3D   Y  Inspect   LB  Map   Start  Pause   Back  End run" if using_pad and auto_fire else "LS  Move   RS  Aim   RT  Fire   A  Dash   X  2D/3D   Y  Inspect   LB  Map   Start  Pause   Back  End run" if using_pad else "WASD  Move   LMB  Fire   F  Right-stick auto   Space  Dash   V  2D/3D   Tab  Inspect   M  Map   Esc  Pause")
	label(Vector2(0,819),help,16,DIM,1240,2)
	if career.failed:
		label(Vector2(0,118),"Unable to save XP",20,PINK,1280,1)

func draw_inspector():
	draw_rect(Rect2(0,0,1280,840),Color("0c1120"))
	label(Vector2(0,110),"3D    M O D E L    I N S P E C T O R" if use_models else "S P R I T E    I N S P E C T O R",21,GOLD,1280,1)
	var action = ["idle","move","attack"][pose]
	var facing = Vector2.DOWN.rotated(-TAU*direction/16)
	label(Vector2(0,172),action.capitalize()+"    /    "+sets[0].manifest.directions[direction].to_upper(),37,WHITE,1280,1)
	for i in 4:
		var sheet = sets[i]
		var clip = sheet.clips[sheet.manifest.actions[action]]
		var duration = sheet.manifest.animations[clip].duration
		var sample = sheet.sample(action,facing,fmod(preview_time,duration))
		var p = Vector2(178+i*308,491)
		var color = CYAN if i==0 else VIOLET
		light(p-Vector2(0,55),color,167,.16)
		draw_line(p-Vector2(133,0),p+Vector2(133,0),Color(color,.45),1)
		if not use_models:
			draw_texture_rect_region(sample.texture,Rect2(p-sample.origin*2.35,Vector2(sample.region.size)*2.35),sample.region)
		draw_circle(p,3,color)
		if not use_models:
			ring(p+sample.socket*2.35,5,GOLD)
		label(Vector2(p.x-145,589),["Siege Soldier","Drone","Spitter","Brute"][i],26,WHITE,290,1)
		label(Vector2(p.x-145,625),clip,18,color,290,1)
	if use_models:
		draw_texture(stage.get_texture(),Vector2.ZERO)
		for socket in stage.sockets:
			ring(socket,5,GOLD)
	camera_hint(677)
	label(Vector2(0,719),"Gold ring shows the attachment socket. The dot marks ground contact.",17,DIM,1280,1)
	label(Vector2(0,782),"D-PAD   Rotate       A   Animation       X   2D/3D       Y   Return" if using_pad else "LEFT / RIGHT   Rotate       SPACE   Animation       V   2D/3D       TAB   Return",20,WHITE,1280,1)

func draw_map():
	var base = Vector2(45,796)
	# The complete dungeon is visible; there are no hidden rooms or exits.
	for c in dungeon.rooms:
		var p = base+Vector2(c)*12
		for d in dungeon.rooms[c].exits:
			draw_line(p,p+Vector2(d)*7,CYAN if dungeon.rooms[c+d].visited else DIM,2)
	for c in dungeon.rooms:
		var color = CYAN if c==room else WHITE
		draw_rect(Rect2(base+Vector2(c)*12-Vector2(4,4),Vector2(8,8)),color)

func draw_exits():
	for d in dungeon.rooms[room].known:
		var v = Vector2(d)
		var p = vault.center(dungeon.door_world(room,d))+v*38
		if not vault.view_rect.grow(100).has_point(p):
			continue
		var side = v.orthogonal()
		draw_line(p-side*38,p+side*38,Color("07121e"),21)
		draw_line(p-side*37,p+side*37,CYAN,4)
		light(p,CYAN,58,.37)
		for i in 2:
			var tip = p-v*(16+i*13-4*sin(5*elapsed))
			draw_polyline([tip-v*10+side*12,tip,tip-v*10-side*12],CYAN,4,true)

func draw_loot():
	var show_magnet = false
	for coord in dungeon.rooms:
		var data = dungeon.rooms[coord]
		var middle = vault.center(dungeon.room_center(coord))
		if data.med and vault.view_rect.grow(80).has_point(middle):
			light(middle,Color("47ffc4"),54,.48)
			draw_circle(middle,20,Color("163440"))
			ring(middle,20,CYAN)
			draw_line(middle-Vector2(10,0),middle+Vector2(10,0),WHITE,6)
			draw_line(middle-Vector2(0,10),middle+Vector2(0,10),WHITE,6)
		var magnet_pickup = pickup_position(coord,"magnet")
		if data.magnet and vault.view_rect.grow(80).has_point(magnet_pickup):
			light(magnet_pickup,GOLD,42,.55)
			draw_arc(magnet_pickup,15,PI,TAU,24,GOLD,5,true)
			draw_line(magnet_pickup+Vector2(-15,0),magnet_pickup+Vector2(-15,13),GOLD,5,true)
			draw_line(magnet_pickup+Vector2(15,0),magnet_pickup+Vector2(15,13),GOLD,5,true)
			draw_circle(magnet_pickup,3,WHITE)
		var shield_pickup = pickup_position(coord,"shield")
		if data.shield and vault.view_rect.grow(80).has_point(shield_pickup):
			light(shield_pickup,CYAN,42,.55)
			var outline = [shield_pickup+Vector2(0,-18),shield_pickup+Vector2(15,-10),
				shield_pickup+Vector2(12,8),shield_pickup+Vector2(0,18),
				shield_pickup+Vector2(-12,8),shield_pickup+Vector2(-15,-10)]
			draw_colored_polygon(outline,Color(CYAN,.32))
			outline.append(outline[0])
			draw_polyline(outline,CYAN,2,true)
		for gem in data.drops:
			show_magnet = true
			if not vault.view_rect.grow(80).has_point(gem.p):
				continue
			var p = gem.p+Vector2(0,sin(elapsed*5+gem.p.x)*3)
			light(p,GOLD,29,.48)
			draw_colored_polygon([p+Vector2(0,-10),p+Vector2(7,0),p+Vector2(0,10),p-Vector2(7,0)],GOLD)
			draw_circle(p,3,WHITE)
	if show_magnet:
		draw_arc(hero.p,magnet(),0,TAU,96,Color(GOLD,.16),1.5,true)

func draw_rescue():
	var p = world_to_screen(hero.p)
	draw_rect(Rect2(0,0,1280,840),Color(.01,.04,.09,.55))
	light(p,CYAN,230,.85)
	for i in 5:
		var t = fmod(rescue_time+i*.2,1.0)
		ring(p-Vector2(0,t*200),65*(1-t*.6),Color(CYAN,1-t))
	draw_colored_polygon([p-Vector2(60,0),p+Vector2(60,0),Vector2(p.x+120,0),Vector2(p.x-120,0)],Color(CYAN,.32))
	label(Vector2(0,404),"RESCUE INBOUND",42,WHITE,1280,1)
	label(Vector2(0,450),"Stage %02d survived"%(depth+1),23,CYAN,1280,1)

func draw_workshop():
	draw_rect(Rect2(0,0,1280,840),Color(.01,.02,.05,.89))
	draw_rect(Rect2(237,51,806,738),Color("101929"))
	draw_rect(Rect2(237,51,806,738),Color("344c64"),false,2)
	var success = state=="rescued"
	label(Vector2(0,113),{"rescued":"RESCUED","dead":"SIGNAL LOST","retired":"RUN ENDED"}[state],38,CYAN if success else PINK,1280,1)
	label(Vector2(0,153),"Stage %02d      /      %d kills      /      +%d XP collected"%[depth+1,kills,earned],19,WHITE,1280,1)
	label(Vector2(294,219),"PERMANENT SKILLS",19,DIM)
	label(Vector2(0,219),"%d XP available"%career.xp,22,GOLD,985,2)
	for i in career.NAMES.size():
		var y = 241+68*i
		var selected = i==choice
		var rank = career.ranks[i]
		draw_rect(Rect2(288,y,704,60),Color("204258") if selected else Color("192639"))
		if selected:
			draw_rect(Rect2(288,y,704,60),CYAN,false,2)
		label(Vector2(308,y+38),career.NAMES[i],21,WHITE)
		label(Vector2(487,y+37),career.BENEFITS[i],17,DIM)
		for j in 5:
			draw_rect(Rect2(690+j*24,y+24,19,12),CYAN if j<rank else Color("415474"))
		label(Vector2(0,y+38),"MAX" if rank==5 else "%d XP"%career.cost(i),19,GOLD if career.xp>=career.cost(i) else DIM,967,2)
	var active = choice==career.NAMES.size()
	draw_rect(Rect2(288,610,704,65),CYAN if active else Color("243950"))
	label(Vector2(0,651),"Deploy to stage %02d"%(depth+2) if success else "Start a new run",23,Color("092135") if active else WHITE,1280,1)
	if not (touch and touch.touch_mode):
		label(Vector2(0,718),"D-pad ↑ ↓   Select      A   Buy or deploy" if using_pad else "↑ ↓   Select      Enter   Buy or deploy",18,WHITE,1280,1)
	label(Vector2(0,753),"Save failed. Check the user data folder." if career.failed else "Unspent XP and skills carry over to every run.",17,PINK if career.failed else DIM,1280,1)
