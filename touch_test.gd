extends SceneTree

func _initialize():
	run.call_deferred()

func touch(game,index: int,pressed: bool,p: Vector2):
	var event = InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = p
	game._input(event)

func drag(game,index: int,p: Vector2):
	var event = InputEventScreenDrag.new()
	event.index = index
	event.position = p
	game._input(event)

func tap(game,index: int,p: Vector2):
	touch(game,index,true,p)
	touch(game,index,false,p)

func run():
	var game = load("res://dungeon.tscn").instantiate()
	game.profile = "res://touch-test-%d.log"%Time.get_ticks_usec()
	root.add_child(game)
	await process_frame
	assert(game.touch != null)
	# Every weapon card is touch-accessible; finish on laser for the combat checks.
	for i in [3,2,1,0]:
		tap(game,20+i,game.WEAPON_RECTS[i].get_center())
		assert(game.weapon==i)
	# Renderer selection and Play are touch-accessible too.
	tap(game,1,Vector2(800,410))
	assert(game.use_models)
	tap(game,1,Vector2(480,410))
	assert(not game.use_models)
	tap(game,1,game.touch.PLAY_RECT.get_center())
	assert(not game.selecting and game.state=="play")
	game.enemies.clear()
	game.hero.hp = game.hero.max
	game.immunity = 999
	# Left stick moves, and releasing it stops movement without affecting aim.
	var origin = game.hero.p
	touch(game,2,true,game.touch.MOVE_HOME)
	drag(game,2,game.touch.MOVE_HOME+Vector2(90,0))
	assert(game.touch.move_vector.x>.9)
	game._physics_process(.016)
	assert(game.hero.p.x>origin.x)
	# Right stick aims and fires with a second finger.
	touch(game,3,true,game.touch.AIM_HOME)
	drag(game,3,game.touch.AIM_HOME+Vector2(0,-90))
	assert(game.touch.aim_vector.y<-.9)
	game.hero.cool = 0
	game._physics_process(.016)
	assert(game.hero.face.y<-.9)
	assert(game.beams.size()>0)
	touch(game,2,false,game.touch.MOVE_HOME+Vector2(90,0))
	assert(not game.touch.move_active() and game.touch.aim_active())
	touch(game,3,false,game.touch.AIM_HOME+Vector2(0,-90))
	assert(not game.touch.aim_active())
	# The dedicated fire button is independent and releases cleanly.
	touch(game,4,true,game.touch.FIRE_RECT.get_center())
	assert(game.touch.fire_held)
	touch(game,4,false,game.touch.FIRE_RECT.get_center())
	assert(not game.touch.fire_held)
	# A quick tap fires even when press and release happen between frames.
	game.beams.clear()
	game.hero.cool = 0
	tap(game,11,Vector2(640,200))
	assert(game.touch.fire_pulse)
	game._physics_process(.016)
	assert(game.beams.size()>0)
	# Dash, auto/manual, map, pause and inspection all have touch actions.
	game.recharge = 0
	tap(game,5,game.touch.DASH_RECT.get_center())
	assert(game.dash>0)
	var automatic = game.auto_fire
	tap(game,6,game.touch.AUTO_RECT.get_center())
	assert(game.auto_fire!=automatic)
	tap(game,6,game.touch.AUTO_RECT.get_center())
	assert(game.auto_fire==automatic)
	# With AUTO off, the right stick aims but does not fire automatically.
	game.auto_fire = false
	game.beams.clear()
	game.hero.cool = 0
	touch(game,12,true,game.touch.AIM_HOME)
	drag(game,12,game.touch.AIM_HOME+Vector2(0,-90))
	game._physics_process(.016)
	assert(game.beams.is_empty())
	touch(game,12,false,game.touch.AIM_HOME+Vector2(0,-90))
	game.auto_fire = automatic
	tap(game,10,game.touch.MODE_RECT.get_center())
	assert(game.use_models)
	var angle = game.stage.angle_index
	tap(game,10,game.touch.CAM_UP_RECT.get_center())
	assert(game.stage.angle_index!=angle)
	tap(game,10,game.touch.CAM_DOWN_RECT.get_center())
	assert(game.stage.angle_index==angle)
	tap(game,10,game.touch.MODE_RECT.get_center())
	assert(not game.use_models)
	tap(game,7,game.touch.MAP_RECT.get_center())
	assert(game.mapping)
	tap(game,7,game.touch.CLOSE_MAP_RECT.get_center())
	assert(not game.mapping)
	tap(game,8,game.touch.PAUSE_RECT.get_center())
	assert(game.state=="paused")
	tap(game,8,game.touch.RESUME_RECT.get_center())
	assert(game.state=="play")
	tap(game,9,game.touch.INSPECT_RECT.get_center())
	assert(game.inspecting)
	tap(game,9,game.touch.INSPECT_RETURN_RECT.get_center())
	assert(not game.inspecting)
	game.touch.reset()
	for player in game.audio_players:
		player.stop()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile))
	game.queue_free()
	await process_frame
	await create_timer(.4).timeout
	print("PASS touch: weapon choice, multi-touch movement, aim/fire, dash and menus")
	quit()
