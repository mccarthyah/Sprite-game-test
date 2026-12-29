extends RefCounted

const DIRECTIONS = [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]
const SIZE = Vector2i(52,36)
const MID = Vector2i(25,17)
const STEP = 4
var walls = {}
var seen = {}
var meds = {}
var drops = []

func _init(seed_value):
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	for y in SIZE.y:
		for x in SIZE.x:
			walls[Vector2i(x,y)] = true
	# Every new junction joins the existing network by a two-tile-wide path.
	var pending = [MID]
	var visited = {MID:true}
	var bounds = Rect2i(Vector2i.ONE,SIZE-Vector2i(2,2))
	while not pending.is_empty():
		var c = pending.back()
		var choices = []
		for d in DIRECTIONS:
			var next = c+d*STEP
			if bounds.has_point(next) and not visited.has(next):
				choices.append(d)
		if choices.is_empty():
			pending.pop_back()
			continue
		var direction = choices[rng.randi_range(0,choices.size()-1)]
		carve(c,direction)
		var junction = c+direction*STEP
		visited[junction] = true
		pending.append(junction)
	# Add escape loops and a clear starting crossing.
	var supplies = []
	for c in visited:
		if (c-MID).length_squared()>=64:
			supplies.append(c)
		for d in [Vector2i.RIGHT,Vector2i.DOWN]:
			if visited.has(c+d*STEP) and rng.randf()<.34:
				carve(c,d)
	for d in DIRECTIONS:
		carve(MID,d)
	for i in 6:
		meds[supplies.pop_at(rng.randi_range(0,supplies.size()-1))] = true

func carve(c,d):
	for i in STEP+1:
		var p = c+d*i
		for offset in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE]:
			walls.erase(p+offset)
