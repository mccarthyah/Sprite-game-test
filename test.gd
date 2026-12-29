extends SceneTree

func _initialize():
	run.call_deferred()

func button(game,index):
	var event = InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = true
	game._input(event)

func axis(game,index,value):
	var event = InputEventJoypadMotion.new()
	event.axis = index
	event.axis_value = value
	game._input(event)

func run():
	var game = load("res://dungeon.tscn").instantiate()
	game.profile = ("res://" if DisplayServer.get_name()=="headless" else "user://")+"profile-test-%d.log"%Time.get_ticks_usec()
	root.add_child(game)
	button(game,JOY_BUTTON_DPAD_RIGHT)
	button(game,JOY_BUTTON_A)
	assert(game.use_models and not game.selecting)
	assert(check_auto(game))
	game.start(0)
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://preview3d.png")
	for angle in [30,90,49]:
		for i in (2 if angle==30 else 6 if angle==90 else 4):
			button(game,JOY_BUTTON_DPAD_UP if angle==90 else JOY_BUTTON_DPAD_DOWN)
		var stage = game.stage
		assert(stage.ANGLES[stage.angle_index]==angle)
		await process_frame
		await process_frame
		stage.sync(game)
		for p in [game.hero.p,Vector2(180,200),Vector2(1100,635)]:
			var projected = stage.camera.unproject_position(stage.ground(p))
			assert(projected.distance_to(game.world_to_screen(p))<1.0)
		var tip = stage.camera.unproject_position(stage.rifle.to_global(Vector3(0,0,.6)))
		assert(stage.hand.direction_to(tip).dot(stage.hand.direction_to(game.world_to_screen(game.mouse)))>.999)
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://previewAngle%d.png"%angle)
	button(game,JOY_BUTTON_Y)
	button(game,JOY_BUTTON_A)
	assert(game.inspecting and game.pose==1)
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://previewModels.png")
	button(game,JOY_BUTTON_Y)
	assert(check_facing(game))
	axis(game,JOY_AXIS_LEFT_X,.1)
	assert(game.move_input()==Vector2.ZERO)
	axis(game,JOY_AXIS_LEFT_X,.9)
	axis(game,JOY_AXIS_RIGHT_Y,-1)
	axis(game,JOY_AXIS_TRIGGER_RIGHT,.8)
	var origin = game.hero.p
	game._physics_process(.016)
	assert(game.hero.p.x>origin.x and game.hero.face.y<-.9 and game.beams.size()==1)
	assert(check_stride(game))
	button(game,JOY_BUTTON_A)
	assert(game.dash>0)
	button(game,JOY_BUTTON_START)
	assert(game.state=="paused")
	button(game,JOY_BUTTON_X)
	assert(not game.use_models and game.state=="paused")
	button(game,JOY_BUTTON_BACK)
	assert(game.state=="retired")
	button(game,JOY_BUTTON_A)
	assert(game.selecting)
	game.press(KEY_1)
	button(game,JOY_BUTTON_A)
	assert(not game.selecting and game.state=="play")
	game.connection(0,false)
	game.mouse = Vector2(830,415)
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://preview.png")
	game.inspecting = true
	for pose in 3:
		game.pose = pose
		for angle in 16:
			game.direction = angle
			for sheet in game.sets:
				assert(not sheet.sample(["idle","move","attack"][pose],Vector2.DOWN.rotated(-TAU*angle/16),.25).is_empty())
		game.direction = 2
		game.queue_redraw()
		await process_frame
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://preview%d.png"%pose)
	game.inspecting = false
	for level in 8:
		game.start(level)
		var seen = [game.room]
		var pending = [game.room]
		while pending.size():
			var coord = pending.pop_back()
			for d in game.dungeon.rooms[coord].exits:
				assert(-d in game.dungeon.rooms[coord+d].exits)
				assert(game.dungeon.floors.has(game.dungeon.door_world(coord,d)))
				assert(game.clear_path(game.vault.center(game.dungeon.room_center(coord)),game.vault.center(game.dungeon.door_world(coord,d)),15))
				if coord+d not in seen:
					seen.append(coord+d)
					pending.append(coord+d)
		assert(seen.size()==16)
		# The global flood fill must reach every floor, including every corridor.
		game.routes()
		assert(game.flow.size()==game.dungeon.floors.size())
		assert(game.vault.walls.size()+game.dungeon.floors.size()==game.dungeon.WORLD_SIZE.x*game.dungeon.WORLD_SIZE.y)
	game.start(0)
	var initial = game.room
	var a = Vector2i.ZERO
	var wall = {Vector2i.RIGHT:true}
	assert(game.sight.reaches(a,Vector2i.RIGHT,wall))
	assert(not game.sight.reaches(a,Vector2i(2,0),wall))
	wall[Vector2i.DOWN] = true
	assert(not game.sight.reaches(a,Vector2i.ONE,wall))
	var memory = game.dungeon.seen
	assert(memory.has(game.vault.cell(game.hero.p)))
	var first_view = memory.duplicate()
	var remembered_cell = first_view.keys()[0]
	var d = game.dungeon.rooms[initial].exits[0]
	game.hero.p = game.vault.center(game.dungeon.door_world(initial,d))+Vector2(d)*12
	game.sight.revision = -1
	game.sight.update(game)
	assert(game.dungeon.rooms[initial].known.has(d))
	var before_transition = game.hero.p
	game.transition(Vector2(d))
	assert(game.hero.p==before_transition)
	var destination = initial+d
	game.hero.p = game.vault.center(game.dungeon.door_world(destination,-d))
	before_transition = game.hero.p
	game.transition(Vector2(d))
	assert(game.room==destination and game.hero.p==before_transition)
	assert(game.dungeon.rooms[destination].known.has(-d))
	assert(game.dungeon.seen.has_all(first_view.keys()))
	assert(game.dungeon.seen.has(remembered_cell))
	button(game,JOY_BUTTON_LEFT_SHOULDER)
	var paused_time = game.remaining
	game._physics_process(.2)
	assert(game.mapping and game.remaining==paused_time)
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://previewMap.png")
	button(game,JOY_BUTTON_LEFT_SHOULDER)
	assert(not game.mapping)
	game.connection(0,false)
	game.state = "play"
	game.hero.p = game.vault.center(game.dungeon.door_world(initial,d))
	before_transition = game.hero.p
	game.transition(Vector2(-d))
	assert(game.room==initial and game.hero.p==before_transition)
	assert(game.dungeon.seen.has_all(first_view.keys()))
	assert(game.sight.visible.size()==game.dungeon.WORLD_SIZE.x*game.dungeon.WORLD_SIZE.y)
	print("Continuous corridors, full-world visibility and map pause verified")
	game.hero.p = game.vault.center(game.dungeon.room_center(game.room))
	var foe = game.unit(1,game.hero.p+Vector2(120,0))
	game.enemies.clear()
	game.enemies.append(foe)
	game.sight.revision = -1
	game.sight.update(game)
	game.mouse = foe.p-Vector2(0,15)
	game.hero.face = Vector2.RIGHT
	for i in 3:
		game.shoot()
	assert(game.kills==1)
	game.hero.p.x -= 100
	game.loot(.5)
	assert(game.career.xp==0)
	game.hero.p.x += 100
	game.loot(.5)
	assert(game.career.xp==2)
	game.immunity = 0
	game.hurt(100)
	assert(game.state=="dead")
	game.press(KEY_ENTER)
	assert(game.selecting and game.depth==0 and game.career.xp==2)
	game.press(KEY_1)
	game.press(KEY_ENTER)
	assert(not game.selecting and game.state=="play")
	game.press(KEY_ESCAPE)
	game._physics_process(1.0/60)
	assert(game.remaining==300)
	game.press(KEY_ESCAPE)
	var delay = game.wave_delay()
	for i in 17999:
		game.clock_step(1.0/60)
	assert(game.state=="play" and game.remaining>0 and game.wave_delay()<delay)
	assert(game.wave>60 and game.enemies.size()>=8)
	game._physics_process(1.0/60)
	assert(game.state=="rescue")
	game._physics_process(2.1)
	assert(game.state=="rescued")
	game.career.xp += 100
	button(game,JOY_BUTTON_DPAD_DOWN)
	assert(game.choice==0)
	button(game,JOY_BUTTON_A)
	var saved = game.Career.new(game.profile)
	assert(saved.xp==62 and saved.ranks[0]==1)
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://previewSkills.png")
	button(game,JOY_BUTTON_DPAD_UP)
	button(game,JOY_BUTTON_A)
	assert(game.depth==1 and game.hero.hp==120 and game.remaining==300 and game.wave_delay()<delay)
	print("16 connected sectors, rescue, XP, upgrade save and harder stage verified")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile))
	for player in game.audio_players:
		player.stop()
	await create_timer(.32).timeout
	print("PASS")
	quit()

func check_stride(game):
	var stage = game.stage
	stage.sync(game)
	var marine = stage.pool[0][0]
	var foot = marine.get_node("Rig/Hips/LegL/LegRest/Thigh/Shin/Foot")
	var before = marine.to_local(foot.global_position)
	var first = game.frame(game.hero).lower
	for i in 9:
		game._physics_process(1.0/60)
	stage.sync(game)
	assert(marine.get_node("AnimationPlayer").current_animation=="walk")
	assert(before.distance_to(marine.to_local(foot.global_position))>.01)
	assert(game.legs.x>.99 and game.hero.face.y<-.99)
	var second = game.frame(game.hero).lower
	assert(first.region!=second.region)
	if DisplayServer.get_name()!="headless":
		var pixels = first.texture.get_image()
		assert(pixels.get_region(first.region).get_data()!=pixels.get_region(second.region).get_data())
	print("Walk while firing verified")
	return true

func check_facing(game):
	for live in [false,true]:
		game.change_mode(live)
		for i in 8:
			var heading = Vector2.RIGHT.rotated(i*PI/4)
			axis(game,JOY_AXIS_LEFT_X,heading.x)
			axis(game,JOY_AXIS_LEFT_Y,heading.y)
			game._physics_process(1.0/60)
			assert(game.hero.face.dot(heading)>.999)
			assert(game.legs.dot(heading)>.999)
			if live:
				game.stage.sync(game)
				var model = game.stage.pool[0][0]
				var forward = model.basis.z
				assert(Vector2(forward.x,forward.z*sin(game.stage.pitch)).normalized().dot(heading)>.999)
			else:
				var expected = game.sets[0].sample("move",heading,game.stride,"upper")
				assert(game.frame(game.hero).region==expected.region)
		axis(game,JOY_AXIS_LEFT_X,-1)
		axis(game,JOY_AXIS_LEFT_Y,0)
		axis(game,JOY_AXIS_RIGHT_Y,-1)
		game._physics_process(1.0/60)
		assert(game.hero.face==Vector2.UP)
		axis(game,JOY_AXIS_RIGHT_Y,0)
		game._physics_process(1.0/60)
		assert(game.hero.face==Vector2.LEFT)
		axis(game,JOY_AXIS_LEFT_X,0)
		game._physics_process(1.0/60)
		assert(game.hero.face==Vector2.LEFT)
	game.using_pad = false
	game.pointer_time = 0
	game.update_facing(Vector2.DOWN,false,.016)
	assert(game.hero.face==Vector2.DOWN)
	game.set_pointer_world(game.hero.p-Vector2(250,20))
	game.update_facing(Vector2.DOWN,true,.016)
	assert(game.hero.face==Vector2.LEFT)
	print("Eight-way facing and aim override verified")
	return true

func check_auto(game):
	assert(game.auto_fire)
	for live in [false,true]:
		game.change_mode(live)
		game.start(0)
		game.auto_fire = true
		var p = game.hero.p
		var far = game.unit(1,p+Vector2(125,0))
		var near = game.unit(1,p+Vector2(-86,0))
		game.enemies.clear()
		game.enemies.append_array([far,near])
		game.axes.clear()
		game.pad_fire = false
		game.hero.cool = 0
		game._physics_process(.016)
		# Idle enemies must not cause an automatic shot.
		assert(near.hp==3 and far.hp==3 and game.hero.cool<=0)
		# Deliberate right-stick aim is the automatic-fire trigger.
		axis(game,JOY_AXIS_RIGHT_Y,-1)
		game.hero.cool = 0
		game.beams.clear()
		game._physics_process(.016)
		assert(game.hero.face.y<-.9 and game.hero.cool>0 and game.beams.size()==1)
		# The trigger remains an explicit fire control with the stick centered.
		axis(game,JOY_AXIS_RIGHT_Y,0)
		axis(game,JOY_AXIS_TRIGGER_RIGHT,.8)
		game.hero.cool = 0
		game.beams.clear()
		game._physics_process(.016)
		assert(game.hero.cool>0 and game.beams.size()==1)
		# Disabling AUTO disables right-stick fire, not the explicit trigger.
		axis(game,JOY_AXIS_TRIGGER_RIGHT,0)
		button(game,JOY_BUTTON_RIGHT_STICK)
		axis(game,JOY_AXIS_RIGHT_Y,-1)
		game.hero.cool = 0
		game.beams.clear()
		game._physics_process(.016)
		assert(not game.auto_fire and game.hero.cool<=0 and game.beams.is_empty())
		axis(game,JOY_AXIS_TRIGGER_RIGHT,.8)
		game.hero.cool = 0
		game._physics_process(.016)
		assert(game.hero.cool>0)
		axis(game,JOY_AXIS_TRIGGER_RIGHT,0)
		axis(game,JOY_AXIS_RIGHT_Y,0)
		button(game,JOY_BUTTON_RIGHT_STICK)
		assert(game.auto_fire)
	game.press(KEY_F)
	assert(not game.auto_fire)
	print("Right-stick-only auto-fire and explicit manual fire verified")
	return true

