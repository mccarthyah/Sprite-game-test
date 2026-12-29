extends RefCounted

const RANGE = 8
const DARK = Color("080d18")
# Fog of war is intentionally disabled. These dictionaries remain as a
# compatibility map for rendering and tests, but every world cell is visible.
var visible = {}
var origin = Vector2i(-1,-1)
var revision = -1

# Traverse cells in the order a ray between tile centers crosses grid lines.
# This remains useful for collision and line-of-sight queries, not fog rendering.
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
	# No fog of war: expose the complete world, including walls and corridors.
	for y in game.vault.world_size.y:
		for x in game.vault.world_size.x:
			var c = Vector2i(x,y)
			visible[c] = true
			game.dungeon.seen[c] = true
			var coord = game.dungeon.room_at(c)
			var local = game.dungeon.local_cell(coord,c)
			if local.x>=0 and local.x<game.dungeon.ROOM_SIZE.x and local.y>=0 and local.y<game.dungeon.ROOM_SIZE.y:
				game.dungeon.rooms[coord].seen[local] = true
	game.vault.lit_cells = game.dungeon.seen
	game.vault.queue_redraw()
	for coord in game.dungeon.rooms:
		for d in game.dungeon.rooms[coord].exits:
			game.dungeon.rooms[coord].known[d] = true

func shade(_game):
	# Deliberately no fog overlay, darkness, or distance dimming.
	pass

## Keep the HUD and touch controls outside the scrolling world.
func screen_frame(game):
	game.draw_rect(Rect2(0,0,1280,82),DARK)
	game.draw_rect(Rect2(0,786,1280,54),DARK)
	game.draw_rect(Rect2(0,82,32,704),DARK)
	game.draw_rect(Rect2(1248,82,32,704),DARK)

func atlas(game):
	game.draw_rect(Rect2(0,0,1280,840),DARK)
	game.label(Vector2(0,58),"FULL DUNGEON MAP     /     STAGE %02d"%(game.depth+1),26,game.WHITE,1280,1)
	var rooms = game.dungeon.rooms
	var bounds = Rect2i(Vector2i.ZERO,Vector2i(4,4))
	var tile = minf(19,minf(1140.0/(bounds.size.x*21),600.0/(bounds.size.y*13)))
	var spacing = Vector2(21,13)*tile
	var base = Vector2(640,411)-Vector2(bounds.size-Vector2i.ONE)*spacing*.5
	for c in rooms:
		var data = rooms[c]
		var middle = base+Vector2(c-bounds.position)*spacing
		for cell in data.seen:
			var global = game.dungeon.global_cell(c,cell)
			var p = middle+Vector2(cell-game.Dungeon.MID)*tile
			var color = Color("5d6981") if game.vault.wall_cells.has(global) else Color("293751")
			if c==game.dungeon.room_at(origin):
				color = color.lightened(.18)
			game.draw_rect(Rect2(p-Vector2.ONE*tile*.5,Vector2.ONE*tile),color)
		for d in data.exits:
			var v = Vector2(d)
			var p = middle+Vector2(game.dungeon.door(d)-game.Dungeon.MID)*tile
			var linked = rooms[c+d].visited
			game.draw_line(p,p+v*tile*2.5,game.CYAN if linked else game.DIM,tile*.7)
		if data.med:
			for v in [Vector2.RIGHT,Vector2.DOWN]:
				game.draw_line(middle-v*tile,middle+v*tile,Color("56ffac"),tile*.55)
		if data.get("magnet",false):
			game.draw_circle(middle+Vector2(tile*.72,0),maxf(2,tile*.3),game.GOLD)
		if data.get("shield",false):
			game.ring(middle-Vector2(tile*.72,0),maxf(2,tile*.34),game.CYAN)
		if c==game.dungeon.room_at(origin):
			var local = game.dungeon.local_cell(c,origin)
			var pos = middle+Vector2(local-game.Dungeon.MID)*tile
			game.draw_circle(pos,tile*.84,game.CYAN)
			game.ring(pos,tile*1.32,game.WHITE)
	game.label(Vector2(0,752),"Cyan ring You     Green Health     Gold Magnet     Cyan Shield",18,game.DIM,1280,1)
	if not (game.touch and game.touch.touch_mode):
		game.label(Vector2(0,799),"LB   Return to play" if game.using_pad else "M   Return to play",19,game.CYAN,1280,1)
