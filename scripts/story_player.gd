class_name StoryPlayer
extends Control
## Plays one story scene over the shop: letterbox bars slide in, the camera
## leans in on whoever is speaking, and lines type out in a storybook box.
## Tap to finish a line or go on; choices appear as candy buttons.

signal finished(result: Dictionary)

var story: Story
var steps: Array = []
var at = -1
var heart = 0
var picked: Array = []
var speaker_focus: Callable = Callable()   # func(who: String)
var sound: Callable = Callable()           # func(kind: String)
var bars = 0.0
var box_in = 0.0
var t = 0.0
var typing = 0.0
var full = 0
var current: Dictionary = {}
var text_label: Label
var choice_box: Control
var waiting_choice = false
var closing = false
const BOX = Rect2(230,612,1140,176)

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 60

func _ready() -> void:
	text_label = UIKit.label(self,"",Rect2(BOX.position+Vector2(46,58),Vector2(BOX.size.x-110,104)),27,UIKit.TEXT,HORIZONTAL_ALIGNMENT_LEFT,0,UIKit.COCOA,true)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	choice_box = Control.new()
	choice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(choice_box)
	var skip = CandyButton.new()
	skip.text = "略過 ▸▸"
	skip.palette = "paper"
	skip.font_px = 18
	skip.text_color = UIKit.TEXT
	skip.position = Vector2(1400,112)
	skip.size = Vector2(150,48)
	skip.pressed.connect(skip_all)
	add_child(skip)
	var tw = create_tween().set_parallel(true)
	tw.tween_property(self,"bars",1.0,0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self,"box_in",1.0,0.4).set_delay(0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(next)

func play(scene: Array) -> void:
	steps = scene.duplicate(true)

func _process(delta: float) -> void:
	t += delta
	if full > 0 and text_label.visible_characters < full:
		typing += delta*38.0
		var shown = mini(full,int(typing))
		if shown != text_label.visible_characters:
			text_label.visible_characters = shown
			if shown%3 == 0 and sound.is_valid(): sound.call("type")
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	var tap = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed)
	if not tap or waiting_choice or closing or at < 0: return
	accept_event()
	if text_label.visible_characters < full:
		text_label.visible_characters = full
		typing = full
	else: next()

func next() -> void:
	if waiting_choice or closing: return
	at += 1
	if at >= steps.size():
		close()
		return
	var step: Dictionary = steps[at]
	if step.has("choice"):
		show_choices(step.choice)
		return
	current = step
	var who = str(step.get("who","yuanyuan"))
	if speaker_focus.is_valid(): speaker_focus.call(who)
	text_label.text = str(step.get("text",""))
	full = text_label.get_total_character_count()
	typing = 0.0
	text_label.visible_characters = 0
	if sound.is_valid(): sound.call("line")

func show_choices(options: Array) -> void:
	waiting_choice = true
	for c in choice_box.get_children(): c.queue_free()
	var n = options.size()
	for i in range(n):
		var o: Dictionary = options[i]
		var b = CandyButton.new()
		b.text = str(o.text)
		b.palette = ["strawberry","mint","sky"][i%3]
		b.font_px = 23
		b.size = Vector2(560,64)
		b.position = Vector2(BOX.end.x-580,BOX.position.y-40-(n-i)*80)
		var index = i
		b.pressed.connect(func(): choose(options,index))
		choice_box.add_child(b)
		UIKit.pop_in(b,0.05*i,0.6)

func choose(options: Array, index: int) -> void:
	waiting_choice = false
	for c in choice_box.get_children(): c.queue_free()
	var o: Dictionary = options[index]
	heart += int(o.get("heart",0))
	picked.append(index)
	if sound.is_valid(): sound.call("choice")
	var then: Array = o.get("then",[])
	for i in range(then.size()): steps.insert(at+1+i,then[i])
	next()

func skip_all() -> void:
	# Choices still count: take the first answer of any unanswered choice.
	if waiting_choice and at >= 0 and at < steps.size() and steps[at].has("choice"):
		var o: Dictionary = steps[at].choice[0]
		heart += int(o.get("heart",0))
		picked.append(0)
		waiting_choice = false
	while at < steps.size()-1 and not closing:
		at += 1
		if steps[at].has("choice"):
			var o: Dictionary = steps[at].choice[0]
			heart += int(o.get("heart",0))
			picked.append(0)
	close()

func close() -> void:
	if closing: return
	closing = true
	for c in choice_box.get_children(): c.queue_free()
	var tw = create_tween().set_parallel(true)
	tw.tween_property(self,"box_in",0.0,0.22)
	tw.tween_property(self,"bars",0.0,0.35).set_delay(0.1)
	text_label.visible = false
	tw.chain().tween_callback(func():
		finished.emit({"heart":heart,"picked":picked})
		queue_free())

func _draw() -> void:
	var ink = Color("2a1710")
	var h = 92.0*bars
	draw_rect(Rect2(-600,-600,2800,600+h),ink)
	draw_rect(Rect2(-600,900-h,2800,600+h),ink)
	if box_in <= 0.01 or closing and box_in <= 0.02: return
	var s = box_in
	var r = BOX
	draw_set_transform(r.get_center(),0,Vector2(lerpf(0.9,1.0,s),s))
	var local = Rect2(-r.size*0.5,r.size)
	UIKit.paper(self,local,30,UIKit.PAPER,3.5,true,1.2)
	draw_set_transform(Vector2.ZERO)
	if current.is_empty() or s < 0.9: return
	var who = str(current.get("who","yuanyuan"))
	var sp = story.speaker(who)
	var f = UIKit.bold()
	var w = f.get_string_size(sp.name,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x+60
	var tag = Rect2(r.position+Vector2(36,-24),Vector2(w,50))
	UIKit.candy(self,tag,25,sp.color,sp.color.darkened(0.25),5,3,0.8)
	draw_string_outline(f,tag.position+Vector2(30,34),sp.name,HORIZONTAL_ALIGNMENT_LEFT,-1,24,4,sp.color.darkened(0.55))
	draw_string(f,tag.position+Vector2(30,34),sp.name,HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color.WHITE)
	if text_label.visible_characters >= full and not waiting_choice:
		var p = r.end-Vector2(52,40+absf(sin(t*4.0))*7)
		UIKit.inked_polygon(self,PackedVector2Array([p+Vector2(-12,-8),p+Vector2(12,-8),p+Vector2(0,8)]),Color("f590a0"),2.5)
