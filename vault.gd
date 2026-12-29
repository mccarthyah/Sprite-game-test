extends Node2D

const Dungeon = preload("dungeon.gd")
const BASE = Vector2(608,402)-Vector2(Dungeon.MID)*64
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

func build(dungeon, seed_value):
	walls = dungeon.walls
	lit_cells = dungeon.seen
	lamps.clear()
	for c in walls:
		if c.x%4==1 and c.y%4==0 and not walls.has(c+Vector2i.DOWN):
			lamps.append(center(c))
	floor_seed = seed_value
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
	# Include an extra tile for scrolling between redraws and wall overhang.
	var view = Rect2i(cell(center(Dungeon.MID)-position)-Vector2i(12,8),Vector2i(25,17))
	for cell_pos in lit_cells:
		if not view.has_point(cell_pos):
			continue
		var p = center(cell_pos)-Vector2(32,32)
		rng.seed = floor_seed + cell_pos.x + Dungeon.SIZE.x*cell_pos.y
		box(p,Vector2(64,64),Color("121825"))
		var c = Color("283345").lightened(rng.randf_range(0,.04))
		box(p+Vector2.ONE,Vector2(62,62),c)
		box(p+Vector2.ONE,Vector2(62,1),c.lightened(.07))
		for i in 28:
			var q = p+Vector2(rng.randi_range(2,58),rng.randi_range(2,60))
			box(q,Vector2(rng.randi_range(1,5),2),Color(0,0,0,rng.randf_range(.025,.13)))
		if rng.randf()<.24:
			var q = p+Vector2(rng.randi_range(12,50),0)
			draw_polyline([q,q+Vector2(-6,11),q+Vector2(2,16),q+Vector2(-4,31)],Color("192334"),1.4)
	for c in lit_cells:
		if not view.has_point(c) or not walls.has(c):
			continue
		var p = center(c)-Vector2(32,32)
		for i in 5:
			var spread = 4*i
			box(p+Vector2(-spread,8-spread),Vector2(64,64)+Vector2.ONE*spread*2,Color(.01,.02,.06,.16))
	if not show_masonry:
		return
	for c in lit_cells:
		if not view.has_point(c) or not walls.has(c):
			continue
		var p = center(c)-Vector2(32,32)
		rng.seed = floor_seed + c.x + Dungeon.SIZE.x*c.y
		slab(p+Vector2(0,32),Vector2(64,32),Color("262539"))
		for x in [0,32]:
			slab(p+Vector2(x,15),Vector2(32,31),Color("35334a"))
		slab(p-Vector2(0,9),Vector2(64,41),Color("52546a"))
		if c.x%4==0 and c.y%4==0:
			slab(p-Vector2(3,14),Vector2(70,50),Color("606177"))
			box(p+Vector2(9,-5),Vector2(46,30),Color("424359"))
			draw_rect(Rect2(p+Vector2(12,-2),Vector2(40,24)),Color("858095"),false,2)
	for p in lamps:
		if not lit_cells.has(cell(p)):
			continue
		box(p-Vector2(8,3),Vector2(16,29),Color("151222"))
		box(p-Vector2(5,1),Vector2(10,23),Color("8c5036"))
		box(p-Vector2(12,1),Vector2(24,7),Color("e59753"))
