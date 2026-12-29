extends RefCounted

const RANGE = 6
const DARK = Color("080d18")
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
	var bounds = Rect2i(Vector2i.ZERO,game.Dungeon.SIZE)
	for y in range(cell.y-RANGE,cell.y+RANGE+1):
		for x in range(cell.x-RANGE,cell.x+RANGE+1):
			var c = Vector2i(x,y)
			if bounds.has_point(c) and (c-cell).length_squared()<=RANGE*RANGE and reaches(cell,c,game.vault.walls):
				visible[c] = true
				game.dungeon.seen[c] = true
	game.vault.queue_redraw()

func chart(game,base,tile):
	for c in game.dungeon.seen:
		var p = base+Vector2(c)*tile
		var color = Color("525e78") if game.vault.walls.has(c) else Color("adbdd4")
		game.draw_rect(Rect2(p,Vector2.ONE*tile),color)
		if game.dungeon.meds.has(c) and tile>1:
			var mid = p+Vector2.ONE*tile*.5
			for v in [Vector2.RIGHT,Vector2.DOWN]:
				game.draw_line(mid-v*tile*.5,mid+v*tile*.5,Color("00ff98"),tile*.28)
	var pos = base+(Vector2(origin)+Vector2.ONE*.5)*tile
	game.draw_circle(pos,maxf(3,tile*.65),game.CYAN)
	game.ring(pos,maxf(4,tile*.8),game.WHITE)

func atlas(game):
	game.draw_rect(Rect2(0,0,1280,840),DARK)
	game.label(Vector2(0,58),"DUNGEON MAP     /     STAGE %02d"%(game.depth+1),26,game.WHITE,1280,1)
	chart(game,Vector2(640,410)-Vector2(game.Dungeon.SIZE)*8,16)
	game.label(Vector2(0,752),"Cyan ring   You          Green   Health",18,game.DIM,1280,1)
	if not (game.touch and game.touch.touch_mode):
		game.label(Vector2(0,799),"LB   Return to play" if game.using_pad else "M   Return to play",19,game.CYAN,1280,1)
