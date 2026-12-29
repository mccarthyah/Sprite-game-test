extends Node2D
## Optional touch controls for the Web build. The game keeps its keyboard,
## mouse and joypad paths intact; touch input feeds the same gameplay actions.

const CYAN = Color("53f7ff")
const GOLD = Color("ffc878")
const WHITE = Color("e8f4ff")
const DIM = Color("9aaec9")

const MOVE_ZONE = Rect2(24,410,430,390)
const AIM_ZONE = Rect2(826,410,430,390)
const PLAYFIELD = Rect2(32,82,1216,704)
const MOVE_HOME = Vector2(170,650)
const AIM_HOME = Vector2(1110,650)
const STICK_RADIUS = 88.0
const DEADZONE = 12.0

const DASH_RECT = Rect2(470,690,120,76)
const AUTO_RECT = Rect2(600,690,120,76)
const MODE_RECT = Rect2(730,690,120,76)
const INSPECT_RECT = Rect2(860,690,120,76)
const FIRE_RECT = Rect2(1080,450,150,76)
const MAP_RECT = Rect2(1000,82,110,44)
const PAUSE_RECT = Rect2(1130,82,110,44)
const CAM_UP_RECT = Rect2(560,82,70,44)
const CAM_DOWN_RECT = Rect2(640,82,70,44)

const PLAY_RECT = Rect2(490,625,300,64)
const RESUME_RECT = Rect2(440,500,400,70)
const END_RECT = Rect2(440,590,400,70)
const DEPLOY_RECT = Rect2(288,610,704,65)
const CLOSE_MAP_RECT = Rect2(490,782,300,48)
const INSPECT_LEFT_RECT = Rect2(160,735,150,58)
const INSPECT_RIGHT_RECT = Rect2(330,735,150,58)
const INSPECT_POSE_RECT = Rect2(500,735,180,58)
const INSPECT_RETURN_RECT = Rect2(710,735,180,58)

var game
var touch_mode = false
var touch_guard = 0.0
var captures = {}
var move_finger = -1
var aim_finger = -1
var fire_finger = -1
var pointer_finger = -1
var move_origin = Vector2.ZERO
var aim_origin = Vector2.ZERO
var move_vector = Vector2.ZERO
var aim_vector = Vector2.ZERO
var fire_held = false
var fire_pulse = false

func _ready():
	z_index = 100
	# Some Web browsers expose a touchscreen only after the first event. The
	# event handlers below also enable the controls in that case.
	if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
		touch_mode = true

func _process(dt):
	touch_guard = maxf(0,touch_guard-dt)
	queue_redraw()

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		reset()

func activate():
	if not touch_mode:
		reset()
	touch_mode = true
	if game:
		game.using_pad = false
		game.pointer_time = 0

func reset():
	captures.clear()
	move_finger = -1
	aim_finger = -1
	fire_finger = -1
	pointer_finger = -1
	move_origin = Vector2.ZERO
	aim_origin = Vector2.ZERO
	move_vector = Vector2.ZERO
	aim_vector = Vector2.ZERO
	fire_held = false
	fire_pulse = false

func move_active() -> bool:
	return move_finger>=0

func aim_active() -> bool:
	return aim_finger>=0

func is_firing() -> bool:
	return fire_held or fire_pulse or (aim_finger>=0 and aim_vector.length()>.12 and (game==null or game.auto_fire))

func clear_fire_pulse():
	fire_pulse = false

func handle_event(event) -> bool:
	if event is InputEventScreenTouch:
		touch_guard = .35
		if event.pressed:
			activate()
			_press(event.index,event.position)
		else:
			_release(event.index)
		return true
	if event is InputEventScreenDrag:
		touch_guard = .35
		if not touch_mode:
			activate()
		_drag(event.index,event.position)
		return true
	# Do not let a browser's emulated mouse event undo an active touch. Native
	# mouse input remains available again after this short guard interval.
	if touch_guard>0 and (event is InputEventMouseButton or event is InputEventMouseMotion):
		return true
	return false

func _press(index: int,p: Vector2):
	if captures.has(index):
		return
	if _menu_press(p):
		captures[index] = "menu"
		return
	if _gameplay_button(index,p):
		return
	if not _in_game():
		return
	if MOVE_ZONE.has_point(p) and move_finger<0:
		move_finger = index
		move_origin = p
		move_vector = Vector2.ZERO
		captures[index] = "move"
		return
	if AIM_ZONE.has_point(p) and aim_finger<0:
		aim_finger = index
		aim_origin = p
		aim_vector = Vector2.ZERO
		captures[index] = "aim"
		return
	# A tap in the playfield fires toward that point. This is useful when a
	# player does not want to use the right stick for a quick shot.
	if PLAYFIELD.has_point(p) and fire_finger<0:
		fire_finger = index
		pointer_finger = index
		fire_held = true
		fire_pulse = true
		game.set_pointer_screen(p)
		captures[index] = "fire"

func _drag(index: int,p: Vector2):
	if index==move_finger:
		move_vector = _stick_vector(p-move_origin)
	elif index==aim_finger:
		aim_vector = _stick_vector(p-aim_origin)
	elif index==pointer_finger:
		game.set_pointer_screen(p)

func _release(index: int):
	if index==move_finger:
		move_finger = -1
		move_vector = Vector2.ZERO
	if index==aim_finger:
		aim_finger = -1
		aim_vector = Vector2.ZERO
	if index==fire_finger:
		fire_finger = -1
		pointer_finger = -1
		fire_held = false
	captures.erase(index)

func _stick_vector(delta: Vector2) -> Vector2:
	var length = delta.length()
	if length<=DEADZONE:
		return Vector2.ZERO
	return delta.normalized()*clampf((length-DEADZONE)/(STICK_RADIUS-DEADZONE),0,1)

func _in_game() -> bool:
	return game != null and not game.selecting and not game.mapping and not game.inspecting and game.state in ["ready","play"]

func _menu_press(p: Vector2) -> bool:
	if not game:
		return false
	if game.selecting:
		reset()
		for i in game.WEAPON_RECTS.size():
			if game.WEAPON_RECTS[i].has_point(p):
				game.weapon = i
				return true
		if Rect2(326,365,304,92).has_point(p):
			game.change_mode(false)
		elif Rect2(650,365,304,92).has_point(p):
			game.change_mode(true)
		elif PLAY_RECT.has_point(p):
			game.press(KEY_ENTER)
		return true
	if game.state in ["dead","rescued","retired"]:
		reset()
		for i in game.career.NAMES.size():
			if Rect2(288,241+68*i,704,60).has_point(p):
				game.choice = i
				game.workshop_input(KEY_ENTER)
				return true
		if DEPLOY_RECT.has_point(p):
			game.choice = game.career.NAMES.size()
			game.workshop_input(KEY_ENTER)
		return true
	if game.state=="paused":
		reset()
		if RESUME_RECT.has_point(p):
			game.press(KEY_ESCAPE)
		elif END_RECT.has_point(p):
			game.press(KEY_R)
		return true
	if game.mapping:
		reset()
		if CLOSE_MAP_RECT.has_point(p):
			game.press(KEY_M)
		return true
	if game.inspecting:
		reset()
		if INSPECT_LEFT_RECT.has_point(p):
			game.press(KEY_LEFT)
		elif INSPECT_RIGHT_RECT.has_point(p):
			game.press(KEY_RIGHT)
		elif INSPECT_POSE_RECT.has_point(p):
			game.press(KEY_SPACE)
		elif INSPECT_RETURN_RECT.has_point(p):
			game.press(KEY_TAB)
		return true
	if game.state=="rescue":
		reset()
		return true
	return false

func _gameplay_button(index: int,p: Vector2) -> bool:
	if not _in_game():
		return false
	if game.use_models and CAM_UP_RECT.has_point(p):
		game.press(KEY_UP)
		captures[index] = "button"
		return true
	if game.use_models and CAM_DOWN_RECT.has_point(p):
		game.press(KEY_DOWN)
		captures[index] = "button"
		return true
	if PAUSE_RECT.has_point(p):
		game.press(KEY_ESCAPE)
		reset()
		captures[index] = "button"
		return true
	if MAP_RECT.has_point(p):
		game.press(KEY_M)
		reset()
		captures[index] = "button"
		return true
	if FIRE_RECT.has_point(p) and fire_finger<0:
		fire_finger = index
		fire_held = true
		fire_pulse = true
		game.set_pointer_world(game.hero.p-Vector2(0,20)+game.hero.face*235)
		captures[index] = "fire"
		return true
	if DASH_RECT.has_point(p):
		game.press(KEY_SPACE)
		captures[index] = "button"
		return true
	if AUTO_RECT.has_point(p):
		game.press(KEY_F)
		captures[index] = "button"
		return true
	if MODE_RECT.has_point(p):
		game.press(KEY_V)
		captures[index] = "button"
		return true
	if INSPECT_RECT.has_point(p):
		game.press(KEY_TAB)
		reset()
		captures[index] = "button"
		return true
	return false

func _draw():
	if not touch_mode or not game:
		return
	if game.mapping:
		_button(CLOSE_MAP_RECT,"CLOSE MAP")
		return
	if game.inspecting:
		draw_rect(Rect2(0,720,1280,120),Color(.025,.035,.065,.94))
		_button(INSPECT_LEFT_RECT,"<")
		_button(INSPECT_RIGHT_RECT,">")
		_button(INSPECT_POSE_RECT,"ANIMATION")
		_button(INSPECT_RETURN_RECT,"RETURN")
		return
	if game.selecting:
		_button(PLAY_RECT,"PLAY")
		_text(Vector2(640,715),"Tap weapon, renderer, Play",16,DIM)
		return
	if game.state in ["dead","rescued","retired"]:
		_button(DEPLOY_RECT,"DEPLOY",game.choice==game.career.NAMES.size())
		_text(Vector2(640,808),"Tap a skill to buy it",16,DIM)
		return
	if game.state=="paused":
		_button(RESUME_RECT,"RESUME")
		_button(END_RECT,"END RUN")
		return
	if game.state=="rescue":
		return
	_draw_gameplay()

func _draw_gameplay():
	var move_base = move_origin if move_finger>=0 else MOVE_HOME
	var aim_base = aim_origin if aim_finger>=0 else AIM_HOME
	_stick(move_base,move_vector,"MOVE",CYAN)
	_stick(aim_base,aim_vector,"AIM / FIRE",GOLD)
	if aim_vector.length()>.06:
		var start = game.world_to_screen(game.hero.p)
		var finish = start+aim_vector.normalized()*155
		draw_line(start,finish,Color(GOLD,.65),3,true)
		draw_circle(finish,5,GOLD)
	if game.use_models:
		_button(CAM_UP_RECT,"CAM +")
		_button(CAM_DOWN_RECT,"CAM -")
	_button(DASH_RECT,"DASH")
	_button(AUTO_RECT,"AUTO" if game.auto_fire else "MANUAL",not game.auto_fire)
	_button(MODE_RECT,"3D" if game.use_models else "2D")
	_button(INSPECT_RECT,"INSPECT")
	_button(FIRE_RECT,"FIRE",is_firing())
	_button(MAP_RECT,"MAP")
	_button(PAUSE_RECT,"II")

func _stick(base: Vector2,value: Vector2,title: String,color: Color):
	draw_circle(base,96,Color(.015,.025,.055,.58))
	draw_arc(base,94,0,TAU,64,Color(color,.48),2,true)
	draw_line(base-Vector2(62,0),base+Vector2(62,0),Color(color,.16),1)
	draw_line(base-Vector2(0,62),base+Vector2(0,62),Color(color,.16),1)
	var knob = base+value*68
	draw_circle(knob,35,Color(.04,.07,.12,.9))
	draw_arc(knob,34,0,TAU,40,Color(color,.85),2,true)
	_text(base+Vector2(0,116),title,15,color)

func _button(rect: Rect2,text: String,active := false):
	draw_rect(rect,Color(.035,.065,.11,.88))
	draw_rect(rect,CYAN if active else Color(.35,.48,.62,.8),false,2)
	_text(rect.get_center(),text,16,WHITE if active else DIM)

func _text(center: Vector2,text: String,size: int,color: Color):
	var width = 240.0
	draw_string(game.font,center-Vector2(width*.5,-size*.35),text,HORIZONTAL_ALIGNMENT_CENTER,width,size,color)
