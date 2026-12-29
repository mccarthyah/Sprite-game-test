extends RefCounted

const RANGE = 8
const DARK = Color("080d18")
# visible is transient line of sight. dungeon.seen is permanent exploration
# memory and is deliberately never cleared when the player changes rooms.
var visible = {}
var origin = Vector2i(-1,-1)
var revision = -1

# Traverse cells in the order a ray between tile centers crosses grid lines.
# A wall is visible itself, but blocks the next square. Two touching
# corners close the diagonal gap.
func reaches(a: Vector2i,b: Vector2i,walls: Dictionary) -> bool:
	var span = (b-a).abs()
	var step = (b-a).sign()
	var x = Vector2i(step.x,0)
	var y = Vector2i(0,step.y)
	var c = a
	while c!=b:
		var crossed = (c-a).abs()
		var diff = (2*crossed.x+1)*span.y-(2*crossed.y+1)*span.x
		if diff==0 and walls.has(c+x) and walls.has(c+y):
			return false
		if diff<=0:
			c += x
		if diff>=0:
			c += y
		if c!=b and walls.has(c):
			return false
	return true

func update(game):
	var cell = game.vault.cell(game.hero.p)
	if cell==origin and revision==game.revision:
		return
	revision = game.revision
	origin = cell
	visible.clear()
	for y in range(cell.y-RANGE,cell.y+RANGE+1):
		for x in range(cell.x-RANGE,cell.x+RANGE+1):
			var c = Vector2i(x,y)
			if not game.dungeon.in_world(c):
				continue
			if (c-cell).length_squared()<=RANGE*RANGE and reaches(cell,c,game.vault.walls):
				visible[c] = true
				game.dungeon.seen[c] = true
				var coord = game.dungeon.room_at(c)
				var local = game.dungeon.local_cell(coord,c)
				if local.x>=0 and local.x<game.dungeon.ROOM_SIZE.x and local.y>=0 and local.y<game.dungeon.ROOM_SIZE.y:
					game.dungeon.rooms[coord].seen[local] = true
	# Masonry and lamps use permanent memory; shade() separately applies the
	# transient line-of-sight darkening so revealed terrain never disappears.
	game.vault.lit_cells = game.dungeon.seen
	game.vault.queue_redraw()
	# Exits remain useful as map hints, but there is no room-transition teleport.
	for coord in game.dungeon.rooms:
		for d in game.dungeon.rooms[coord].exits:
			if visible.has(game.dungeon.door_world(coord,d)):
				game.dungeon.rooms[coord].known[d] = true

func shade(game):
	if game.vault.world_size==Vector2i.ZERO:
		return
	var bounds = game.vault.visible_cell_range()
	var first: Vector2i = bounds[0]
	var last: Vector2i = bounds[1]
	for y in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var c = Vector2i(x,y)
			var p = game.vault.center(c)-Vector2(32,32)
			var rect = Rect2(p,Vector2(64,64))
			if not visible.has(c):
				if game.dungeon.seen.has(c):
					# The vault has already drawn the revealed floor/masonry. A
					# translucent memory wash dims it without erasing its detail.
					game.draw_rect(rect,Color(DARK,.62))
				else:
					# Opaque fog prevents moving objects showing through unseen cells.
					game.draw_rect(rect,DARK)
			else:
				var distance = Vector2(c-origin).length()/RANGE
				game.draw_rect(rect,Color(DARK,.49*pow(distance,3)))

## Keep the HUD and touch controls outside the scrolling world.
func screen_frame(game):
	game.draw_rect(Rect2(0,0,1280,82),DARK)
	game.draw_rect(Rect2(0,786,1280,54),DARK)
	game.draw_rect(Rect2(0,82,32,704),DARK)
	game.draw_rect(Rect2(1248,82,32,704),DARK)

func atlas(game):
	game.draw_rect(Rect2(0,0,1280,840),DARK)
	game.label(Vector2(0,58),"DUNGEON MAP     /     STAGE %02d"%(game.depth+1),26,game.WHITE,1280,1)
	var rooms = game.dungeon.rooms
	var bounds = Rect2i(game.room,Vector2i.ONE)
	for c in rooms:
		if rooms[c].visited or not rooms[c].seen.is_empty():
			bounds = bounds.merge(Rect2i(c,Vector2i.ONE))
	var tile = minf(19,minf(1140.0/(bounds.size.x*21),600.0/(bounds.size.y*13)))
	var spacing = Vector2(21,13)*tile
	var base = Vector2(640,411)-Vector2(bounds.size-Vector2i.ONE)*spacing*.5
	for c in rooms:
		var data = rooms[c]
		if not data.visited and data.seen.is_empty():
			continue
		var middle = base+Vector2(c-bounds.position)*spacing
		for cell in data.seen:
			var global = game.dungeon.global_cell(c,cell)
			if not game.dungeon.seen.has(global):
				continue
			var p = middle+Vector2(cell-game.Dungeon.MID)*tile
			var color = Color("5d6981") if game.vault.wall_cells.has(global) else Color("293751")
			if c==game.dungeon.room_at(origin) and visible.has(global):
				color = color.lightened(.18)
			game.draw_rect(Rect2(p-Vector2.ONE*tile*.5,Vector2.ONE*tile),color)
		for d in data.known:
			var v = Vector2(d)
			var p = middle+Vector2(game.dungeon.door(d)-game.Dungeon.MID)*tile
			var linked = rooms[c+d].visited
			game.draw_line(p,p+v*tile*2.5,game.CYAN if linked else game.GOLD,tile*.7)
			if not linked:
				game.draw_circle(p+v*tile*2.5,tile*.68,game.GOLD)
		if data.med and game.dungeon.seen.has(game.dungeon.room_center(c)):
			for v in [Vector2.RIGHT,Vector2.DOWN]:
				game.draw_line(middle-v*tile,middle+v*tile,Color("56ffac"),tile*.55)
		if c==game.dungeon.room_at(origin):
			var local = game.dungeon.local_cell(c,origin)
			var pos = middle+Vector2(local-game.Dungeon.MID)*tile
			game.draw_circle(pos,tile*.84,game.CYAN)
			game.ring(pos,tile*1.32,game.WHITE)
	game.label(Vector2(0,752),"Cyan ring   You          Gold   Unexplored exit          Green   Health",18,game.DIM,1280,1)
	if not (game.touch and game.touch.touch_mode):
		game.label(Vector2(0,799),"LB   Return to play" if game.using_pad else "M   Return to play",19,game.CYAN,1280,1)
