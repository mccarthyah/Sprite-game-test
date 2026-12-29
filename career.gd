extends RefCounted

const NAMES = ["Vitality","Laser power","Rapid fire","Thrusters","XP magnet"]
const BENEFITS = ["+20 max health","+20% damage","+15% fire rate","+7% speed","+48 px radius"]
const LIMIT = 5
var ranks = [0,0,0,0,0]
var xp = 0
var path = ""
var failed = false

func _init(file):
	path = file
	var data = ConfigFile.new()
	if path.is_empty() or data.load(path)!=OK:
		return
	xp = maxi(0,int(data.get_value("career","xp",0)))
	for i in ranks.size():
		ranks[i] = clampi(int(data.get_value("skills",NAMES[i].to_snake_case(),0)),0,LIMIT)

func save():
	if path.is_empty():
		return
	var data = ConfigFile.new()
	data.set_value("career","xp",xp)
	for i in ranks.size():
		data.set_value("skills",NAMES[i].to_snake_case(),ranks[i])
	failed = data.save(path)!=OK

func cost(i):
	return 40*(ranks[i]+1)

func buy(i):
	if ranks[i]==LIMIT or xp<cost(i):
		return false
	xp -= cost(i)
	ranks[i] += 1
	save()
	return true

