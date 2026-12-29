extends SceneTree
# Run from the generator project, passing this project's absolute path.
func _initialize():
	run.call_deferred()

func run():
	var parent = Node3D.new()
	root.add_child(parent)
	var forge = load("res://addons/character_forge/api.gd")
	var dest = OS.get_cmdline_user_args()[0]
	var roster = JSON.parse_string(FileAccess.get_file_as_string(dest+"/roster.json"))
	for spec in roster:
		var actor = forge.spawn(parent,spec)
		var model = actor.model
		if spec.kind=="alien":
			animate_alien(model)
			model.set_meta("socket",model.get_path_to(model.head))
		else:
			model.set_meta("socket",NodePath("Rig/Hips/Chest/ArmL/ArmRest/UpperArm/Forearm/Hand"))
		model.set_meta("actions",forge.Actor.actions(spec.kind,actor.appearance))
		for node in model.find_children("*","",true,false):
			node.owner = model
			node.set_script(null)
		model.set_script(null)
		var scene = PackedScene.new()
		if scene.pack(model)!=OK or ResourceSaver.save(scene,dest+"/models/"+spec.id+".scn",ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
		print(spec.id," ",model.get_node("AnimationPlayer").get_animation_list())
		actor.free()
	quit()

func animate_alien(model):
	var player = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	model.add_child(player)
	var library = AnimationLibrary.new()
	player.add_animation_library("",library)
	for clip in model.CLIPS:
		var anim = Animation.new()
		anim.length = model.CLIPS[clip]
		anim.loop_mode = Animation.LOOP_LINEAR
		var frames = ceili(anim.length*24)
		for joint in model.joints:
			for kind in [Animation.TYPE_POSITION_3D,Animation.TYPE_ROTATION_3D]:
				anim.track_set_path(anim.add_track(kind),model.get_path_to(joint))
		for i in frames+1:
			var t = anim.length*i/frames
			model.pose(clip,t)
			for j in model.joints.size():
				anim.position_track_insert_key(j*2,t,model.joints[j].position)
				anim.rotation_track_insert_key(j*2+1,t,model.joints[j].quaternion)
		library.add_animation(clip,anim)
	model.pose("Idle",0)


