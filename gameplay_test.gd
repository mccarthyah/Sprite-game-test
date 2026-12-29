extends SceneTree

func _initialize():
	run.call_deferred()

func path_to(game, goal: Vector2i) -> Array:
	var start = game.vault.cell(game.hero.p)
	var came_from = {start:start}
	var queue = [start]
	while queue.size():
		var cell = queue.pop_front()
		if cell==goal:
			break
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var next = cell+d
			if game.dungeon.floors.has(next) and not came_from.has(next):
				came_from[next] = cell
				queue.append(next)
	assert(came_from.has(goal))
	var path = [goal]
	while path[-1]!=start:
		path.append(came_from[path[-1]])
	path.reverse()
	return path

func walk_path(game, path: Array):
	for cell in path:
		var target = game.vault.center(cell)
		while game.hero.p.distance_to(target)>1.0:
			var previous = game.hero.p
			game.hero.p = previous.move_toward(target,8.0)
			assert(game.hero.p.distance_to(previous)<=8.01)
			game.transition(game.hero.p-previous)
			assert(game.hero.p==previous.move_toward(target,8.0))

func check_camera_projection(game):
	game.update_camera()
	game.stage.sync(game)
	var points = [game.hero.p,game.vault.center(game.dungeon.room_center(Vector2i(3,3))),Vector2(180,200)]
	for p in points:
		var projected = game.stage.camera.unproject_position(game.stage.ground(p))
		assert(projected.distance_to(game.world_to_screen(p))<1.0)


func check_full_world_3d(game):
	game.change_mode(true)
	game.start(0)
	game.selecting = false
	game.state = "play"
	game.sight.revision = -1
	game.sight.update(game)
	game.update_camera()
	game.stage.sync(game)
	var remembered_cell = Vector2i(-1,-1)
	for c in game.vault.wall_cells:
		if game.vault.view_rect.grow(256).has_point(game.vault.center(c)):
			remembered_cell = c
			break
	assert(remembered_cell!=Vector2i(-1,-1))
	assert(game.stage.sections.has(remembered_cell))
	assert(game.stage.sections[remembered_cell].visible)
	var remembered_position = game.hero.p
	game.hero.p = game.vault.center(game.dungeon.room_center(Vector2i(3,3)))
	game.sight.revision = -1
	game.sight.update(game)
	game.update_camera()
	game.stage.sync(game)
	assert(game.dungeon.seen.has(remembered_cell))
	assert(game.sight.visible.has(remembered_cell))
	assert(game.vault.lit_cells.has(remembered_cell))
	# Return to the original view and verify that even an emptied compatibility
	# visibility map cannot hide walls: fog and line-of-sight gating are gone.
	game.hero.p = remembered_position
	game.sight.revision = -1
	game.sight.update(game)
	game.sight.visible.clear()
	game.update_camera()
	game.stage.sync(game)
	assert(game.stage.sections[remembered_cell].visible)
	check_camera_projection(game)
	print("Scrolling 3D camera and full-world walls verified")


func clear_foe_position(game, desired_distance: float) -> Vector2:
	var best = game.hero.p+Vector2(desired_distance,0)
	var best_score = INF
	for cell in game.dungeon.floors:
		var p = game.vault.center(cell)
		var distance = p.distance_to(game.hero.p)
		if distance<100.0 or not game.clear_path(game.hero.p,p,14):
			continue
		var score = absf(distance-desired_distance)
		if score<best_score:
			best_score = score
			best = p
	return best

func check_monster_walk(game, kind: int):
	game.enemies.clear()
	game.hero.p = game.vault.center(game.dungeon.room_center(game.room))
	var desired = 400.0 if kind==2 else 170.0
	var foe = game.unit(kind,clear_foe_position(game,desired))
	foe.cool = 999.0
	foe.attack = 0.0
	game.enemies.append(foe)
	game.sight.revision = -1
	game.sight.update(game)
	game.auto_fire = false
	game.using_pad = false
	game.axes.clear()
	game.touch.reset()
	game.immunity = 999.0
	var first_time = foe.anim
	var first_walk = foe.walk
	var first = game.frame(foe)
	for i in 9:
		game._physics_process(1.0/60.0)
	assert(foe.moving)
	assert(foe.anim>first_time+.1)
	assert(foe.walk!=first_walk)
	var second = game.frame(foe)
	assert(first.region!=second.region)
	if game.use_models:
		game.stage.sync(game)
		assert(kind<game.stage.pool.size() and game.stage.pool[kind].size()>0)
		var player = game.stage.pool[kind][0].get_node("AnimationPlayer")
		assert(player.current_animation==game.stage.pool[kind][0].get_meta("actions")["move"])
		assert(player.current_animation_length>0.0)
		assert(absf(player.current_animation_position-fmod(foe.walk,player.current_animation_length))<.001)

func run():
	var game = load("res://dungeon.tscn").instantiate()
	game.profile = "res://gameplay-test-%d.log"%Time.get_ticks_usec()
	root.add_child(game)
	await process_frame
	game.selecting = false
	game.state = "play"
	game.change_mode(false)
	assert(game.CAMERA_ZOOM==1.25)
	assert(is_equal_approx(game.vault.scale.x,1.25))
	var screen = game.world_to_screen(game.hero.p)
	assert(game.screen_to_world(screen).distance_to(game.hero.p)<.01)
	var initial = game.room
	var destination = initial+game.dungeon.rooms[initial].exits[0]
	var path = path_to(game,game.dungeon.room_center(destination))
	assert(path.size()>2)
	var remembered = game.dungeon.seen.duplicate()
	var world_revision = game.revision
	walk_path(game,path)
	assert(game.room==destination)
	assert(game.revision==world_revision)
	assert(game.dungeon.seen.has_all(remembered.keys()))
	assert(game.vault.lit_cells.has_all(remembered.keys()))
	assert(game.sight.visible.size()==game.dungeon.WORLD_SIZE.x*game.dungeon.WORLD_SIZE.y)
	print("Continuous corridor walk and full-world visibility verified")
	check_full_world_3d(game)
	game.start(0)
	game.selecting = false
	game.state = "play"
	for live in [false,true]:
		game.change_mode(live)
		for kind in [1,2,3]:
			check_monster_walk(game,kind)
	print("Monster walk frames and 3D travel clips verified")
	for player in game.audio_players:
		player.stop()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile))
	game.queue_free()
	await process_frame
	await create_timer(.4).timeout
	print("PASS gameplay regressions")
	quit()
