extends RefCounted

const DIRECTIONS = [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]
const START = Vector2i(1,1)
const MID = Vector2i(9,5)
var rooms = {}
var rng = RandomNumberGenerator.new()

func _init(seed_value):
	rng.seed = seed_value
	for y in 4:
		for x in 4:
			rooms[Vector2i(x,y)] = {"exits":[],"seen":{},"known":{},"visited":false,"rows":layout(),
				"seed":rng.randi(),"drops":[],"med":rng.randf()<.38,"guards":[]}
	rooms[START].med = false
	# Grow one connected graph, then add shortcuts for circling the swarm.
	var frontier = [START]
	var visited = {START:true}
	while frontier.size():
		var c = frontier[rng.randi_range(0,frontier.size()-1)]
		var choices = []
		for d in DIRECTIONS:
			if rooms.has(c+d) and not visited.has(c+d):
				choices.append(d)
		if choices.is_empty():
			frontier.erase(c)
		else:
			var d = choices[rng.randi_range(0,choices.size()-1)]
			connect_rooms(c,d)
			frontier.append(c+d)
			visited[c+d] = true
	for c in rooms:
		for d in [Vector2i.RIGHT,Vector2i.DOWN]:
			if rooms.has(c+d) and not d in rooms[c].exits and rng.randf()<.48:
				connect_rooms(c,d)

func connect_rooms(c,d):
	rooms[c].exits.append(d)
	rooms[c+d].exits.append(-d)

func door(d):
	return MID + Vector2i(d.x*8,d.y*4)

func layout():
	var rows = []
	for y in 11:
		rows.append("###################" if y in [0,10] else "#.................#")
	# The outer walkway links all doors. Grow random wall segments while
	# reserving the entrances, spawn cells and central movement area.
	var budget = rng.randi_range(12,31)
	for attempt in 48:
		if budget<=0:
			break
		var x = rng.randi_range(2,16)
		var y = rng.randi_range(2,8)
		var d = DIRECTIONS[rng.randi_range(0,3)]
		var candidate = rows.duplicate()
		var added = 0
		for step in rng.randi_range(1,5):
			if x<2 or x>16 or y<2 or y>8:
				break
			if (abs(x-9)<=2 and abs(y-5)<=1) or (x==9 and y in [2,8]) or (y==5 and x in [2,16]):
				break
			if candidate[y][x]==".":
				candidate[y][x] = "#"
				added += 1
			x += d.x
			y += d.y
		if added and connected(candidate):
			rows = candidate
			budget -= added
	return rows

func connected(rows):
	var queue = [MID]
	var seen = {MID:true}
	while queue.size():
		var c = queue.pop_back()
		for d in DIRECTIONS:
			var n = c+d
			if rows[n.y][n.x]=="." and not seen.has(n):
				queue.append(n)
				seen[n] = true
	for y in rows.size():
		for x in 19:
			if rows[y][x]=="." and not seen.has(Vector2i(x,y)):
				return false
	return true
