extends Node2D

const BASE = Vector2(32,82)
const TILE = 64
var walls := {}
var lit_cells = {}
var show_masonry = true
var floor_seed = 177
var lamps := []
var rng := RandomNumberGenerator.new()

func center(c: Vector2i) -> Vector2:
	return BASE + Vector2(c)*TILE + Vector2(32,32)

func cell(p: Vector2) -> Vector2i:
	return Vector2i(((p-BASE)/TILE).floor())

func build(rows: Array, depth: int):
	walls.clear()
	lamps.clear()
	for y in rows.size():
		assert(rows[y].length() == 19)
		for x in 19:
			if rows[y][x] == "#":
				walls[Vector2i(x,y)] = true
	for x in [2,6,12,16]:
		lamps.append(center(Vector2i(x,0)))
	for x in [0,18]:
		for y in [3,7]:
			lamps.append(center(Vector2i(x,y)))
	for c in walls:
		if c.y in [4,8] and c.x in [4,14,5,13] and not walls.has(c+Vector2i.DOWN):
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

func _draw():
	rng.seed = floor_seed
	box(BASE,Vector2(1216,704),Color("121825"))
	for y in 11:
		for x in 19:
			var p = BASE+Vector2(x,y)*64
			var c = Color("283345").lightened(rng.randf_range(0,.04))
			box(p+Vector2.ONE,Vector2(62,62),c)
			box(p+Vector2.ONE,Vector2(62,1),c.lightened(.07))
			for i in 28:
				var q = p+Vector2(rng.randi_range(2,58),rng.randi_range(2,60))
				box(q,Vector2(rng.randi_range(1,5),2),Color(0,0,0,rng.randf_range(.025,.13)))
			if rng.randf()<.24:
				var q = p+Vector2(rng.randi_range(12,50),0)
				draw_polyline([q,q+Vector2(-6,11),q+Vector2(2,16),q+Vector2(-4,31)],Color("192334"),1.4)
			if x in [1,17] or y in [1,9]:
				box(p,Vector2(64,64),Color(0,0,0,.14))
	var mid = center(Vector2i(9,5))
	var ink = Color("aa946350")
	for r in [85,90,127,134]:
		draw_arc(mid,r,0,TAU,96,ink,2,true)
	for i in 48:
		var v = Vector2.RIGHT.rotated(i*TAU/48)
		draw_line(mid+v*96,mid+v*(120 if i%3==0 else 103),ink,3)
		if i%6 == 0:
			draw_polyline([mid+v*83,mid+v.rotated(.78)*48,mid+v.rotated(1.57)*83],ink,2,true)
	for c in walls:
		if not lit_cells.has(c):
			continue
		var p = center(c)-Vector2(32,32)
		for i in 5:
			var spread = 4*i
			box(p+Vector2(-spread,8-spread),Vector2(64,64)+Vector2.ONE*spread*2,Color(.01,.02,.06,.16))
	if not show_masonry:
		return
	for c in walls:
		if not lit_cells.has(c):
			continue
		var p = center(c)-Vector2(32,32)
		rng.seed = floor_seed + c.x + 19*c.y
		slab(p+Vector2(0,32),Vector2(64,32),Color("262539"))
		for x in [0,32]:
			slab(p+Vector2(x,15),Vector2(32,31),Color("35334a"))
		slab(p-Vector2(0,9),Vector2(64,41),Color("52546a"))
		if c.x in [0,18] and c.y%2==0 or c.y in [0,10] and c.x%4==0:
			slab(p-Vector2(3,14),Vector2(70,50),Color("606177"))
			box(p+Vector2(9,-5),Vector2(46,30),Color("424359"))
			draw_rect(Rect2(p+Vector2(12,-2),Vector2(40,24)),Color("858095"),false,2)
	for p in lamps:
		if not lit_cells.has(cell(p)):
			continue
		box(p-Vector2(8,3),Vector2(16,29),Color("151222"))
		box(p-Vector2(5,1),Vector2(10,23),Color("8c5036"))
		box(p-Vector2(12,1),Vector2(24,7),Color("e59753"))
