extends RefCounted

const DIRECTIONS = [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]
const START = Vector2i(1,1)
const MID = Vector2i(9,5)
const ROOM_SIZE = Vector2i(19,11)
# Five empty cells between room bounds leave room for a three-cell-wide
# corridor. All gameplay uses global cells; room coordinates are only a map
# organization and a way to keep each room's loot and guards together.
const ROOM_STRIDE = Vector2i(24,16)
const WORLD_SIZE = Vector2i(91,59)
var rooms = {}
var floors = {}
var walls = {}
var seen = {}
var rng = RandomNumberGenerator.new()

func _init(seed_value):
	rng.seed = seed_value
	for y in 4:
		for x in 4:
			rooms[Vector2i(x,y)] = {"exits":[],"seen":{},"known":{},"visited":false,"rows":layout(),
				"seed":rng.randi(),"drops":[],"med":rng.randf()<.38,"magnet":false,"shield":false,
				"guards":[],"activated":false}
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
	build_world()
	# Add new pickups after the original generation sequence so existing seeded
	# layouts and health-cross placement remain unchanged. Use separate rooms
	# whenever possible; health crosses retain their original loot mix.
	var pickup_rooms = []
	for c in rooms:
		if c!=START and not rooms[c].med:
			pickup_rooms.append(c)
	if pickup_rooms.size()<2:
		pickup_rooms.clear()
		for c in rooms:
			if c!=START:
				pickup_rooms.append(c)
	for i in 2:
		var index = rng.randi_range(0,pickup_rooms.size()-1)
		var c = pickup_rooms.pop_at(index)
		if i==0:
			rooms[c].magnet = true
		else:
			rooms[c].shield = true

func origin(coord: Vector2i) -> Vector2i:
	return Vector2i(coord.x*ROOM_STRIDE.x,coord.y*ROOM_STRIDE.y)

func global_cell(coord: Vector2i, local: Vector2i) -> Vector2i:
	return origin(coord)+local

func local_cell(coord: Vector2i, global: Vector2i) -> Vector2i:
	return global-origin(coord)

func room_center(coord: Vector2i) -> Vector2i:
	return global_cell(coord,MID)

func door(d):
	return MID + Vector2i(d.x*8,d.y*4)

func door_world(coord: Vector2i, d: Vector2i) -> Vector2i:
	return global_cell(coord,door(d))

func in_world(cell: Vector2i) -> bool:
	return cell.x>=0 and cell.y>=0 and cell.x<WORLD_SIZE.x and cell.y<WORLD_SIZE.y

## Return the room containing a cell, or the nearest room while the player is
## in a corridor. This never moves the player; it only updates the current map
## label and activates guards when a new room is first reached.
func room_at(cell: Vector2i) -> Vector2i:
	var coord = Vector2i(clampi(floori(float(cell.x)/ROOM_STRIDE.x),0,3),
		clampi(floori(float(cell.y)/ROOM_STRIDE.y),0,3))
	var local = cell-origin(coord)
	if local.x>=0 and local.x<ROOM_SIZE.x and local.y>=0 and local.y<ROOM_SIZE.y:
		return coord
	var best = coord
	var best_distance = INF
	for c in rooms:
		var delta = room_center(c)-cell
		var distance = delta.length_squared()
		if distance<best_distance:
			best_distance = distance
			best = c
	return best

func connect_rooms(c,d):
	rooms[c].exits.append(d)
	rooms[c+d].exits.append(-d)

func carve_cell(cell: Vector2i):
	if not in_world(cell):
		return
	floors[cell] = true
	walls.erase(cell)

## Carve a real, walkable corridor, including the doorway openings in both
## room boundaries. The extra cell at each end keeps the corridor wide enough
## for the player's collision radius.
func carve_corridor(c: Vector2i, d: Vector2i):
	var a = door_world(c,d)
	var b = door_world(c+d,-d)
	if d.x!=0:
		for x in range(mini(a.x,b.x)-1,maxi(a.x,b.x)+2):
			for y in range(a.y-1,a.y+2):
				carve_cell(Vector2i(x,y))
	else:
		for y in range(mini(a.y,b.y)-1,maxi(a.y,b.y)+2):
			for x in range(a.x-1,a.x+2):
				carve_cell(Vector2i(x,y))

func build_world():
	floors.clear()
	walls.clear()
	seen.clear()
	for c in rooms:
		var o = origin(c)
		var rows = rooms[c].rows
		for y in ROOM_SIZE.y:
			for x in ROOM_SIZE.x:
				var cell = o+Vector2i(x,y)
				if rows[y][x]=="#":
					walls[cell] = true
				else:
					floors[cell] = true
	# Carve each connection once. Removing walls only adds routes, so the
	# original per-room connectivity guarantee remains intact.
	for c in rooms:
		for d in rooms[c].exits:
			if d in [Vector2i.RIGHT,Vector2i.DOWN]:
				carve_corridor(c,d)
	# Give corridor edges and doorway jambs a visible wall as well as collision.
	for cell in floors.keys():
		for offset in [Vector2i.ZERO]+DIRECTIONS:
			var neighbor = cell+offset
			if in_world(neighbor) and not floors.has(neighbor):
				walls[neighbor] = true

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
			# Keep the central cross and every doorway approach walkable. Random
			# wall segments may decorate the rooms, but must never seal an exit.
			if (x==9 and y>=1 and y<=9) or (y==5 and x>=1 and x<=17):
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
	var seen_local = {MID:true}
	while queue.size():
		var c = queue.pop_back()
		for d in DIRECTIONS:
			var n = c+d
			if rows[n.y][n.x]=="." and not seen_local.has(n):
				queue.append(n)
				seen_local[n] = true
	for y in rows.size():
		for x in 19:
			if rows[y][x]=="." and not seen_local.has(Vector2i(x,y)):
				return false
	return true
