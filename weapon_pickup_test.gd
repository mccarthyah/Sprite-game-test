extends SceneTree

func _initialize():
	run.call_deferred()

func room_with(game, key: String):
	for coord in game.dungeon.rooms:
		if game.dungeon.rooms[coord].get(key,false):
			return coord
	return Vector2i(-1,-1)

func run():
	var game = load("res://dungeon.tscn").instantiate()
	game.profile = "res://weapon-pickup-test-%d.log"%Time.get_ticks_usec()
	root.add_child(game)
	await process_frame
	assert(game.selecting)
	var click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = game.WEAPON_RECTS[2].get_center()
	game._input(click)
	assert(game.weapon==2)
	click.pressed = false
	game._input(click)
	for i in 4:
		game.press(KEY_1+i)
		assert(game.weapon==i)
	game.press(KEY_ENTER)
	assert(not game.selecting and game.state=="play")
	game.change_mode(false)
	game.enemies.clear()
	game.hero.p = game.vault.center(game.dungeon.room_center(game.room))
	var foe = game.unit(1,game.hero.p+Vector2(120,0))
	game.enemies.append(foe)
	game.mouse = foe.p-Vector2(0,15)
	game.hero.face = Vector2.RIGHT
	game.weapon = 0
	game.hero.cool = 0
	game.beams.clear()
	game.shoot()
	assert(is_equal_approx(foe.hp,2.0))
	assert(game.beams.size()==1)
	game.weapon = 1
	game.hero.cool = 0
	game.shoot()
	assert(foe.hp<2.0 and foe.hp>1.0)
	assert(game.hero.cool>0)
	# Rocket impact and grenade fuse both use the projectile explosion path.
	game.enemies.clear()
	foe = game.unit(1,game.hero.p+Vector2(120,0))
	game.enemies.append(foe)
	game.weapon = 2
	game.projectiles.clear()
	explosions_clear(game)
	game.hero.cool = 0
	game.shoot()
	assert(game.projectiles.size()==1 and game.projectiles[0].kind=="rocket")
	var rocket = game.projectiles[0]
	rocket.p = foe.p
	rocket.v = Vector2.ZERO
	rocket.life = .01
	game.update_projectiles(.02)
	assert(not game.enemies.has(foe))
	assert(game.explosions.size()==1)
	game.enemies.clear()
	foe = game.unit(1,game.hero.p+Vector2(120,0))
	game.enemies.append(foe)
	game.weapon = 3
	game.projectiles.clear()
	explosions_clear(game)
	game.hero.cool = 0
	game.shoot()
	assert(game.projectiles.size()==1 and game.projectiles[0].kind=="grenade")
	var grenade = game.projectiles[0]
	grenade.p = foe.p
	grenade.v = Vector2.ZERO
	grenade.life = .01
	game.update_projectiles(.02)
	assert(not game.enemies.has(foe))
	assert(game.explosions.size()==1)
	print("Laser, machine gun, rocket and grenade verified")
	# Shield collection starts exactly 30 seconds and blocks damage until then.
	game.enemies.clear()
	game.projectiles.clear()
	explosions_clear(game)
	var shield_room = room_with(game,"shield")
	assert(shield_room!=Vector2i(-1,-1))
	game.hero.p = game.pickup_position(shield_room,"shield")
	game.loot(0)
	assert(game.shield_time==30.0)
	assert(not game.dungeon.rooms[shield_room].shield)
	game.hero.hp = game.hero.max
	game.immunity = 0
	game.hurt(20)
	assert(game.hero.hp==game.hero.max)
	game.update_shield(29.999)
	assert(game.shield_time>0)
	game.update_shield(.002)
	assert(game.shield_time==0)
	game.hurt(20)
	assert(game.hero.hp==game.hero.max-20)
	print("Shield pickup and exact 30-second expiry verified")
	# The magnet is a run-long attraction boost, distinct from permanent XP.
	var base_magnet = game.magnet()
	var magnet_room = room_with(game,"magnet")
	assert(magnet_room!=Vector2i(-1,-1))
	game.hero.p = game.pickup_position(magnet_room,"magnet")
	game.loot(0)
	assert(game.magnet_boost)
	assert(not game.dungeon.rooms[magnet_room].magnet)
	assert(is_equal_approx(game.magnet(),base_magnet+game.MAGNET_BOOST))
	game.start(1)
	assert(game.magnet_boost)
	game.start(0)
	assert(not game.magnet_boost)
	print("Run-long magnet pickup verified")
	# Keep the original health cross behavior: collect and restore 30 HP.
	var health_room = room_with(game,"med")
	if health_room==Vector2i(-1,-1):
		health_room = Vector2i(0,0)
		game.dungeon.rooms[health_room].med = true
	game.hero.hp = game.hero.max-50
	game.hero.p = game.vault.center(game.dungeon.room_center(health_room))
	game.loot(0)
	assert(game.hero.hp==game.hero.max-20)
	assert(not game.dungeon.rooms[health_room].med)
	assert(game.sight.visible.size()==game.dungeon.WORLD_SIZE.x*game.dungeon.WORLD_SIZE.y)
	print("Health pickup and full-world visibility verified")
	for player in game.audio_players:
		player.stop()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile))
	game.queue_free()
	await process_frame
	await create_timer(.2).timeout
	print("PASS weapons and pickups")
	quit()

func explosions_clear(game):
	game.explosions.clear()
