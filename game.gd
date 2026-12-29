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
var pointer = Vector2(830,415)
var pointer_time = 0.0
var pad_fire = false
var auto_fire = true
var locked = false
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
		"moving":false,"anim":randf(),"attack":0.0}

func start(level):
	depth = level
	stride = 0.0
	legs = Vector2.RIGHT
	kills = 0
	earned = 0
	remaining = DURATION
	next_wave = 4.0
	wave = 0
	dash = 0
	recharge = 0
	hero = unit(0,vault.center(Dungeon.MID))
	hero.max = 100+20*career.ranks[0]
	hero.hp = hero.max
	dungeon = Dungeon.new(randi())
	enter(Dungeon.START,Vector2i.ZERO)
	state = "ready" if selecting else "play"

func enter(coord,travel):
	locked = false
	room = coord
	revision += 1
	var data = dungeon.rooms[room]
	vault.build(data.rows,data.seed)
	flow.clear()
	for group in [orbs,sparks,beams]:
		group.clear()
	hero.p = vault.center(Dungeon.MID if travel==Vector2i.ZERO else dungeon.door(-travel)+travel)
	hero.moving = false
	immunity = .8 if travel==Vector2i.ZERO else maxf(immunity,.12)
	dash = 0
	sight.update(self)
	enemies = data.guards
	if not data.visited:
		data.visited = true
		reinforce(4+mini(6,depth+int(pressure()*4)))
	for e in enemies:
		if e.p.distance_to(hero.p)<110:
			e.p = vault.center(Dungeon.MID)
		e.face = e.p.direction_to(hero.p)

func pressure():
	return 1.0-remaining/DURATION

func reinforce(count):
	var points = []
	for y in [1,9]:
		for x in [1,4,7,11,14,17]:
			points.append(vault.center(Vector2i(x,y)))
	for x in [1,17]:
		for y in [3,5,7]:
			points.append(vault.center(Vector2i(x,y)))
	points.shuffle()
	for p in points:
		if count<=0 or enemies.size()>=mini(32,16+int(pressure()*14)+depth*2):
			break
		if p.distance_to(hero.p)<325 or enemies.any(func(e): return e.p.distance_to(p)<35):
			continue
		var roll = randf()
		var kind = 1 if roll<.65 else (2 if roll<.87 else 3)
		var alien = unit(kind,p)
		alien.hp += floori(depth/3.0)
		alien.max = alien.hp
		enemies.append(alien)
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
	return 135+48*career.ranks[4]

func loot(dt):
	var data = dungeon.rooms[room]
	if data.med and hero.hp<hero.max and hero.p.distance_to(vault.center(Dungeon.MID))<40:
		data.med = false
		hero.hp = mini(hero.max,hero.hp+30)
		burst(hero.p,CYAN,14)
		sound(640)
	var gained = 0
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

func transition(motion):
	for d in dungeon.rooms[room].exits:
		var delta_pos = hero.p-vault.center(dungeon.door(d))
		if motion.dot(Vector2(d))>.12 and delta_pos.length()<42 and delta_pos.dot(Vector2(d))>5:
			enter(room+d,d)
			return

func workshop(result):
	state = result
	choice = career.NAMES.size()
	career.save()

func workshop_input(key):
	if key in [KEY_UP,KEY_DOWN,KEY_W,KEY_S]:
		choice = posmod(choice+(-1 if key in [KEY_UP,KEY_W] else 1),career.NAMES.size()+1)
	if key in [KEY_ENTER,KEY_SPACE]:
		if choice==career.NAMES.size():
			start(depth+1 if state=="rescued" else 0)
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
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		if event is InputEventMouseButton or not using_pad or event.relative.length()>1:
			using_pad = false
			pointer = event.position
			pointer_time = .32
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
	if use_models and key in [KEY_UP,KEY_DOWN]:
		stage.tilt(1 if key==KEY_UP else -1)
		stage.sync(self)
		return
	if selecting:
		if key in [KEY_LEFT,KEY_RIGHT,KEY_V]:
			change_mode(not use_models if key==KEY_V else key==KEY_RIGHT)
		if key in [KEY_SPACE,KEY_ENTER]:
			selecting = false
			state = "play"
		return
	if key==KEY_F and not inspecting:
		auto_fire = not auto_fire
		locked = false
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
	while queue.size():
		var c = queue.pop_front()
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
	var t = actor.anim
	if actor.attack>0:
		action = "attack"
		t = .48-actor.attack
	return sets[actor.kind].sample(action,actor.face,t)

func acquire():
	var nearest = INF
	var best = null
	for e in enemies:
		var distance = hero.p.distance_squared_to(e.p)
		if distance>=nearest or not sight.visible.has(vault.cell(e.p)):
			continue
		var point = e.p-Vector2(0,15)
		if not clear_path(hero.p,e.p) or not clear_path(hero.p-Vector2(0,20),point):
			continue
		best = point
		nearest = distance
	if best==null:
		return false
	mouse = best
	var direction_to_target = (hero.p-Vector2(0,20)).direction_to(mouse)
	if direction_to_target!=Vector2.ZERO:
		hero.face = direction_to_target
	return true

func shoot():
	hero.cool = .105/(1+.15*career.ranks[2])
	sound(1300)
	if use_models:
		stage.sync(self)
	var start_pos = stage.hand if use_models else hero.p+frame(hero).socket*SOLDIER_SCALE
	if locked and (vault.walls.has(vault.cell(start_pos)) or not clear_path(start_pos,mouse)):
		start_pos = hero.p-Vector2(0,20)
	var dir = start_pos.direction_to(mouse)
	if dir==Vector2.ZERO:
		dir = hero.face
	var end = start_pos
	var target = null
	var targets = enemies.filter(func(e): return sight.visible.has(vault.cell(e.p))) if locked else enemies
	for i in 250:
		end += dir*6
		if not Rect2(32,82,1216,704).has_point(end) or vault.walls.has(vault.cell(end)):
			break
		for e in targets:
			if end.distance_to(e.p-Vector2(0,15))<[0,23,23,31,34][e.kind]:
				target = e
				break
		if target:
			break
	beams.append([start_pos,end,.088])
	burst(end,CYAN,4)
	if target:
		target.hp -= 1+.2*career.ranks[1]
		target.flash = .08
		if target.hp<.0001:
			burst(target.p,VIOLET,26)
			sound(240)
			dungeon.rooms[room].drops.append({"p":target.p,"value":[0,2,3,5][target.kind],"pull":false})
			enemies.erase(target)
			kills += 1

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
		var ranged = e.kind==2 and visible and dist<345 and sight.visible.has(c)
		e.moving = not ranged and dist>30
		var v = e.face*[0,89,62,51][e.kind]*(1+.35*pressure()+.08*depth) if e.moving else Vector2.ZERO
		for other in enemies:
			if other!=e and other.p.distance_to(e.p)<42:
				v += other.p.direction_to(e.p)*49
		slide(e,v*dt)
		if e.cool<=0 and (ranged or dist<43):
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
	if touch and touch.fire_held and touch.pointer_finger<0 and touch.aim_vector.length()<=.06:
		pointer = origin+hero.face*235
	if using_pad:
		var aim = stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
		if aim.length()>.06:
			hero.face = aim.normalized()
		elif motion!=Vector2.ZERO:
			hero.face = motion.normalized()
	elif fire or pointer_time>0:
		mouse = pointer
		if mouse!=origin:
			hero.face = origin.direction_to(mouse)
		return
	elif motion!=Vector2.ZERO:
		hero.face = motion.normalized()
	# Retain the last heading when both sticks return to center.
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
	for group in [beams,sparks]:
		for item in group.duplicate():
			item[-1] -= dt
			if item.size()==4:
				item[0] += item[1]*dt
			if item[-1]<=0:
				group.erase(item)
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
	locked = auto_fire and not fire and not stick_aim and acquire()
	if not locked:
		update_facing(dash_dir if dash>0 else motion,fire,dt)
	fire = fire or locked or (auto_fire and stick_aim)
	update_stride(hero.p-previous)
	if fire and hero.cool<=0:
		shoot()
	loot(dt)
	swarm(dt)
	if state=="play":
		transition(motion)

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
		var v = a.face
		draw_colored_polygon([p+v*39,p+v*29+v.orthogonal()*6,p+v*29-v.orthogonal()*6],CYAN)
	if use_models:
		if not player and a.hp<a.max:
			bar(p-Vector2(19,56),float(a.hp)/a.max,38,PINK)
		if a.flash>0 or (player and immunity>0):
			light(p,PINK,40,.55)
		return
	var tint = Color.WHITE if player else Color(1.18,1.14,1.18)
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
	if mapping:
		sight.atlas(self)
		return
	if inspecting:
		draw_inspector()
		return
	draw_loot()
	var actors = enemies.filter(func(e): return sight.visible.has(vault.cell(e.p)))+[hero]
	actors.sort_custom(func(a,b):return a.p.y<b.p.y)
	for a in actors:
		draw_set_transform(a.p,0,Vector2(1,.48))
		draw_circle(Vector2.ZERO,25 if a.kind==3 else 19,Color(0,0,0,.47))
		draw_set_transform(Vector2.ZERO)
		draw_actor(a)
	if use_models:
		draw_texture(stage.get_texture(),Vector2.ZERO)
	for p in vault.lamps:
		if not sight.visible.has(vault.cell(p)):
			continue
		var flicker = sin(elapsed*9+p.x+p.y)
		light(p,Color("ff832d"),122+9*flicker,.45)
		light(p,GOLD,41,.82)
		draw_colored_polygon([p+Vector2(-8,0),p+Vector2(-5,-15),p+Vector2(4*flicker,-26),p+Vector2(8,0)],Color("ff932d"))
		draw_circle(p-Vector2(0,6),6,Color("fff8bc"))
		for i in 3:
			draw_circle(p+Vector2(sin(i*2+elapsed*3)*9,-fmod(elapsed*25+i*14,42)),1.6,GOLD)
	for orb in orbs:
		if not sight.visible.has(vault.cell(orb[0])):
			continue
		light(orb[0],PINK,38,.85)
		draw_circle(orb[0],8,PINK)
		draw_circle(orb[0],4,WHITE)
	for b in beams:
		for w in [17,8,4]:
			draw_line(b[0],b[1],Color(CYAN,b[2]*11*4/w),w,true)
		draw_line(b[0],b[1],Color.WHITE,2,true)
		light(b[1],CYAN,38,.86)
	for s in sparks:
		draw_line(s[0],s[0]+s[1]*.035,Color(s[2],minf(1,s[3]*7)),3,true)
	sight.shade(self)
	draw_exits()
	hud()
	if state in ["rescued","dead","retired"]:
		draw_workshop()
		return
	if state=="rescue":
		draw_rescue()
		return
	if selecting:
		draw_rect(Rect2(0,0,1280,840),Color(.02,.03,.07,.74))
		label(Vector2(0,589),"Survive five minutes for rescue. Follow cyan arrows and collect gold XP.",19,WHITE,1280,1)
		label(Vector2(0,305),"R I F T W A T C H",44,WHITE,1280,1)
		for i in 2:
			var x = 326+i*324
			var active = i==int(use_models)
			draw_rect(Rect2(x,365,304,92),Color("153448") if active else Color("121b2e"))
			draw_rect(Rect2(x,365,304,92),CYAN if active else DIM,false,2)
			label(Vector2(x,421),["2D   /   Sprites","3D   /   Models"][i],26,WHITE if active else DIM,304,1)
		if not (touch and touch.touch_mode):
			label(Vector2(0,520),"D-PAD   Choose       A   Play       X   Switch in game" if using_pad else "Left / Right   Choose       Enter   Play       V   Switch in game",20,GOLD,1280,1)
		return
	if state=="paused":
		draw_rect(Rect2(0,0,1280,840),Color(.018,.025,.06,.79))
		label(Vector2(0,405),"PAUSED",52,WHITE,1280,1)
		if not (touch and touch.touch_mode):
			label(Vector2(0,451),"Start   Resume      Back   End run" if using_pad else "Esc   Resume      R   End run",20,CYAN,1280,1)
	if locked:
		ring(mouse,18,GOLD)
	if not (touch and touch.touch_mode):
		var cursor = mouse if using_pad else pointer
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
	var seconds = ceili(remaining)
	label(Vector2(0,24),"STAGE %02d    /    RESCUE IN"%(depth+1),15,GOLD,1280,1)
	label(Vector2(0,58),"%02d:%02d"%[seconds/60,seconds%60],32,PINK if remaining<=30 else WHITE,1280,1)
	for i in 3:
		var x = 905+116*i
		label(Vector2(x,29),["XP","SWARM","KILLS"][i],15,[GOLD,PINK,DIM][i])
		label(Vector2(x,56),str([career.xp,wave+1,kills][i]),23,WHITE)
	draw_map()
	label(Vector2(119,819),"Room %s%d"%[char(65+room.x),room.y+1],17,CYAN)
	var mode = "AUTO" if auto_fire else "MANUAL"
	label(Vector2(230,819),("TOUCH  " if touch and touch.touch_mode else ("R3  " if using_pad else "F  "))+mode,17,GOLD if auto_fire else DIM)
	var help = "Left stick Move   Right stick Aim/fire   FIRE   DASH   MAP   II Pause" if touch and touch.touch_mode else ("LS  Move   RS  Aim   RT  Fire   A  Dash   X  2D/3D   Y  Inspect   LB  Map   Start  Pause   Back  End run" if using_pad else "WASD  Move   LMB  Fire   Space  Dash   V  2D/3D   Tab  Inspect   M  Map   Esc  Pause   R  End run")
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
	for c in dungeon.rooms:
		var p = base+Vector2(c)*12
		for d in dungeon.rooms[c].known:
			draw_line(p,p+Vector2(d)*7,WHITE if dungeon.rooms[c+d].visited else GOLD,2)
	for c in dungeon.rooms:
		var data = dungeon.rooms[c]
		if not data.visited:
			continue
		var color = CYAN if c==room else WHITE
		draw_rect(Rect2(base+Vector2(c)*12-Vector2(4,4),Vector2(8,8)),color)

func draw_exits():
	for d in dungeon.rooms[room].known:
		var v = Vector2(d)
		var p = vault.center(dungeon.door(d))+v*38
		var side = v.orthogonal()
		draw_line(p-side*38,p+side*38,Color("07121e"),21)
		draw_line(p-side*37,p+side*37,CYAN,4)
		light(p,CYAN,58,.37)
		for i in 2:
			var tip = p-v*(16+i*13-4*sin(5*elapsed))
			draw_polyline([tip-v*10+side*12,tip,tip-v*10-side*12],CYAN,4,true)

func draw_loot():
	var data = dungeon.rooms[room]
	if data.med and sight.visible.has(Dungeon.MID):
		var p = vault.center(Dungeon.MID)
		light(p,Color("47ffc4"),54,.48)
		draw_circle(p,20,Color("163440"))
		ring(p,20,CYAN)
		draw_line(p-Vector2(10,0),p+Vector2(10,0),WHITE,6)
		draw_line(p-Vector2(0,10),p+Vector2(0,10),WHITE,6)
	if data.drops.any(func(g): return sight.visible.has(vault.cell(g.p))):
		draw_arc(hero.p,magnet(),0,TAU,96,Color(GOLD,.16),1.5,true)
	for gem in data.drops:
		if not sight.visible.has(vault.cell(gem.p)):
			continue
		var p = gem.p+Vector2(0,sin(elapsed*5+gem.p.x)*3)
		light(p,GOLD,29,.48)
		draw_colored_polygon([p+Vector2(0,-10),p+Vector2(7,0),p+Vector2(0,10),p-Vector2(7,0)],GOLD)
		draw_circle(p,3,WHITE)

func draw_rescue():
	var p = hero.p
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
