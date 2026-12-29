extends Node2D

const BASE = Vector2(32,82)
const TILE = 64
# walls contains every solid cell for collision/raycasts. wall_cells is the
# smaller set of solid cells that actually need masonry or 3D geometry.
var walls := {}
var wall_cells := {}
var floor_cells := {}
var lit_cells := {}
var show_masonry = true
var floor_seed = 177
var lamps := []
var room_centers := []
var world_size := Vector2i.ZERO
var view_rect := Rect2(BASE,Vector2(1216,704))
var rng := RandomNumberGenerator.new()

func center(c: Vector2i) -> Vector2:
	return BASE + Vector2(c)*TILE + Vector2(32,32)

func cell(p: Vector2) -> Vector2i:
	return Vector2i(((p-BASE)/TILE).floor())

func build_world(dungeon, depth: int):
	walls.clear()
	wall_cells.clear()
	floor_cells.clear()
	lamps.clear()
	room_centers.clear()
	world_size = dungeon.WORLD_SIZE
	# Keep a shared reference to permanent exploration memory. The vault draws
	# revealed masonry even when it is no longer in the current sight cone.
	lit_cells = dungeon.seen
	for y in world_size.y:
		for x in world_size.x:
			var c = Vector2i(x,y)
			if dungeon.floors.has(c):
				floor_cells[c] = true
			else:
				walls[c] = true
	for c in dungeon.walls:
		wall_cells[c] = true
	for coord in dungeon.rooms:
		var o = dungeon.origin(coord)
		room_centers.append(dungeon.room_center(coord))
		for x in [2,6,12,16]:
			lamps.append(center(o+Vector2i(x,0)))
		for x in [0,18]:
			for y in [3,7]:
				lamps.append(center(o+Vector2i(x,y)))
		var rows = dungeon.rooms[coord].rows
		for y in 11:
			for x in 19:
				var local = Vector2i(x,y)
				if rows[y][x]=="#" and y in [4,8] and x in [4,14,5,13]:
					var c = o+local
					if not dungeon.floors.has(c+Vector2i.DOWN):
						lamps.append(center(c))
	floor_seed = 177+depth
	queue_redraw()

func box(p: Vector2, size: Vector2, color: Color):
	draw_rect(Rect2(p,size),color)

func slab(p: Vector2, size: Vector2, tint: Color):
	var c = tint.lightened(rng.randf_range(0,.055))
	box(p,size,Color("101420"))
	box(p+Vector2(1,1),size-Vector2(2,3),c.darkened(.36))
	box(p+Vector2(2,1),size-Vector2(4,6),c)
	box(p+Vector2(3,1),Vector2(size.x-6,2),c.lightened(.16))
	box(p+Vector2(2,3),Vector2(2,size.y-8),c.lightened(.06))
	for i in 6:
		box(p+Vector2(rng.randf_range(4,size.x-10),rng.randf_range(4,size.y-8)),Vector2(rng.randi_range(2,7),2),Color(0,0,0,.12))

func draw_floor(c: Vector2i):
	var p = BASE+Vector2(c)*TILE
	rng.seed = floor_seed+c.x*7919+c.y*104729
	var color = Color("283345").lightened(rng.randf_range(0,.04))
	box(p+Vector2.ONE,Vector2(62,62),color)
	box(p+Vector2.ONE,Vector2(62,1),color.lightened(.07))
	for i in 20:
		var q = p+Vector2(rng.randi_range(2,58),rng.randi_range(2,60))
		box(q,Vector2(rng.randi_range(1,5),2),Color(0,0,0,rng.randf_range(.025,.13)))
	if rng.randf()<.24:
		var q = p+Vector2(rng.randi_range(12,50),0)
		draw_polyline([q,q+Vector2(-6,11),q+Vector2(2,16),q+Vector2(-4,31)],Color("192334"),1.4)
	if c.x%24 in [1,17] or c.y%16 in [1,9]:
		box(p,Vector2(64,64),Color(0,0,0,.14))

func visible_cell_range() -> Array:
	var first = cell(view_rect.position)-Vector2i.ONE
	var last = cell(view_rect.end)+Vector2i.ONE
	first.x = clampi(first.x,0,world_size.x-1)
	first.y = clampi(first.y,0,world_size.y-1)
	last.x = clampi(last.x,0,world_size.x-1)
	last.y = clampi(last.y,0,world_size.y-1)
	return [first,last]

func _draw():
	if world_size==Vector2i.ZERO:
		return
	box(BASE-Vector2(64,64),(Vector2(world_size)+Vector2(2,2))*TILE,Color("121825"))
	var bounds = visible_cell_range()
	var first: Vector2i = bounds[0]
	var last: Vector2i = bounds[1]
	for y in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var c = Vector2i(x,y)
			if floor_cells.has(c):
				draw_floor(c)
	# The central sigils remain part of the world, not a screen-space overlay.
	var ink = Color("aa946350")
	for mid in room_centers:
		var p = center(mid)
		if not view_rect.grow(160).has_point(p):
			continue
		for r in [85,90,127,134]:
			draw_arc(p,r,0,TAU,96,ink,2,true)
		for i in 48:
			var v = Vector2.RIGHT.rotated(i*TAU/48)
			draw_line(p+v*96,p+v*(120 if i%3==0 else 103),ink,3)
			if i%6 == 0:
				draw_polyline([p+v*83,p+v.rotated(.78)*48,p+v.rotated(1.57)*83],ink,2,true)
	for c in wall_cells:
		if not lit_cells.has(c) or not view_rect.grow(128).has_point(center(c)):
			continue
		var p = center(c)-Vector2(32,32)
		for i in 5:
			var spread = 4*i
			box(p+Vector2(-spread,8-spread),Vector2(64,64)+Vector2.ONE*spread*2,Color(.01,.02,.06,.16))
	if not show_masonry:
		return
	for c in wall_cells:
		if not lit_cells.has(c) or not view_rect.grow(128).has_point(center(c)):
			continue
		var p = center(c)-Vector2(32,32)
		rng.seed = floor_seed + c.x + 91*c.y
		slab(p+Vector2(0,32),Vector2(64,32),Color("262539"))
		for x in [0,32]:
			slab(p+Vector2(x,15),Vector2(32,31),Color("35334a"))
		slab(p-Vector2(0,9),Vector2(64,41),Color("52546a"))
		if c.x%24 in [0,18] and c.y%16%2==0 or c.y%16 in [0,10] and c.x%4==0:
			slab(p-Vector2(3,14),Vector2(70,50),Color("606177"))
			box(p+Vector2(9,-5),Vector2(46,30),Color("424359"))
			draw_rect(Rect2(p+Vector2(12,-2),Vector2(40,24)),Color("858095"),false,2)
	for p in lamps:
		if not lit_cells.has(cell(p)) or not view_rect.grow(64).has_point(p):
			continue
		box(p-Vector2(8,3),Vector2(16,29),Color("151222"))
		box(p-Vector2(5,1),Vector2(10,23),Color("8c5036"))
		box(p-Vector2(12,1),Vector2(24,7),Color("e59753"))
