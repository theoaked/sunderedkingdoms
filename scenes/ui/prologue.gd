extends CanvasLayer
## Também pode ser executada sozinha (F6). A cena que chamou decide quando
## retomar a partida. Toda a animação usa um relógio e coordenadas de 640x360.
signal finished

const LENGTH := 54.0
const IMPACT := 9.4
const CRATER := preload("res://assets/intro/cratera.png")
const ART := [
	preload("res://assets/intro/pedrabrasa.png"),
	preload("res://assets/intro/mata.png"),
	preload("res://assets/intro/costa.png"),
	preload("res://assets/intro/lenhafria.png")
]
const BONES := preload("res://assets/chars/pl_mob_skeleton.png")
const GLOW := preload("res://assets/vfx/glow.png")
const FONT := preload("res://assets/ui/fonts/Jersey10-Regular.ttf")
const DISPLAY := preload("res://assets/ui/fonts/Jacquard24-Regular.ttf")
const SCORE := preload("res://assets/intro/travessia.ogg")
const TEXT := [
	[.6, 4.55, "Antes da magia, tudo o que erguíamos\ndependia da força das nossas mãos."],
	[4.85, 9.18, "Em Pedrabrasa, no coração de Magmord,\no sino tocou pela última vez."],
	[10.65, 14.15, "O Cataclismo levou uma cidade inteira."],
	[14.65, 19.1, "E trouxe ao mundo a magia."],
	[19.45, 24.55, "O fogo obedeceu a mãos vazias.\nOs mortos se ergueram da terra."],
	[25.25, 30.25, "Séculos depois, do outro lado do mar,\nmeu pai me ensinou a lançar a rede."],
	[30.65, 35.65, "Quando me prometeram trabalho no Bastião do Carvalho,\ndeixei a pesca e embarquei."],
	[36.05, 41.6, "Nunca tinha visto aquela costa.\nPor que eu sentia que estava voltando?"],
	[42.55, 47.35, "Três dias de carroça até Lenhafria.\nFoi ali que o eixo partiu."],
]

var elapsed := 0.0
var _skip := -1.0
var _hint := 3.4
var _stage := Node2D.new()
var _back := Node2D.new()
var _front := Node2D.new()
var _titles := Node2D.new()
var _hero := CharacterVisual.new()
var _score := AudioStreamPlayer.new()
var _standalone := false
var _pad := false

func _ready() -> void:
	name = "Prologue"
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 115
	_standalone = get_tree().current_scene == self
	_pad = not Input.get_connected_joypads().is_empty()
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	add_child(_stage)
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage.add_child(_back)
	_back.draw.connect(_paint)
	_hero.auto_motion = false
	_stage.add_child(_hero)
	_hero.face(Vector2.RIGHT)
	_stage.add_child(_front)
	_front.draw.connect(_foreground)
	_stage.add_child(_titles)
	_titles.scale = Vector2.ONE * .5
	_titles.draw.connect(_lettering)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_score.stream = SCORE
	_score.bus = GameAudio.BUSES.ambience
	add_child(_score)
	if GameAudio.playback_enabled:
		_score.play()
	_frame()

func _fit() -> void:
	var viewport := get_viewport().get_visible_rect().size
	_stage.scale = Vector2.ONE * minf(viewport.x/640, viewport.y/360)
	_stage.position = (viewport - Vector2(640,360)*_stage.scale)*.5

func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion:
		return
	if not event.is_pressed() or event.is_echo():
		return
	_pad = event is InputEventJoypadButton
	_hint = elapsed + 3.0
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept") \
			or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START) \
			or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		if _skip < 0:
			_skip = elapsed

func _process(delta: float) -> void:
	elapsed += delta
	if _skip >= 0:
		_score.volume_db = linear_to_db(maxf(.0001, 1.0-(elapsed-_skip)/.28))
	if elapsed >= LENGTH or (_skip >= 0 and elapsed-_skip >= .3):
		_score.stop()
		set_process(false)
		hide()
		finished.emit()
		if _standalone:
			get_tree().quit()
		else:
			queue_free()
		return
	_frame()

func _frame() -> void:
	var t := elapsed
	_hero.visible = t >= 25 and t < 52.8
	if t >= 25 and t < 42:
		_hero.position = _ship(t) + Vector2(49,-21)
		_hero.scale = Vector2.ONE * .9
		_hero.modulate = Color("ffd6ac")
	elif t >= 42:
		var u := smoothstep(42,49,t)
		_hero.position = Vector2(376,302).lerp(Vector2(303,238),u)
		_hero.scale = Vector2.ONE * lerpf(2.8,1.54,u)
		_hero.modulate = Color("f6d19f")
		_hero.set_motion(Vector2.UP*100 if t<48.4 else Vector2.ZERO)
		_hero.face(Vector2.UP)
	_back.queue_redraw()
	_front.queue_redraw()
	_titles.queue_redraw()

func _glow(on: Node2D, p: Vector2, r: float, c: Color, flat := 1.0) -> void:
	var s := Vector2(r,r*flat)
	on.draw_texture_rect(GLOW,Rect2(p-s,s*2),false,c)

func _paint() -> void:
	var t := elapsed
	var scene := 0 if t < 14.4 else (1 if t < 25 else (2 if t < 42 else 3))
	var zoom := 1.0
	var pivot := Vector2(320,180)
	var shake := Vector2.ZERO
	match scene:
		0:
			zoom = 1.04 + .11*smoothstep(0,IMPACT,t)
			if t>IMPACT and VFX.screen_shake_enabled:
				shake = Vector2(sin(t*88),cos(t*64))*6*exp(-(t-IMPACT)*2.7)
		1:
			zoom = 1.02 + .23*smoothstep(14.4,25,t)
			pivot = Vector2(323,225)
		2:
			zoom = 1.05
			pivot = Vector2(420*smoothstep(25,42,t),210)
		3:
			zoom = 1.17 - .16*smoothstep(42,53,t)
			pivot = Vector2(261,220)
	_back.draw_set_transform(pivot*(1-zoom)+shake,0,Vector2.ONE*zoom)
	_back.draw_texture_rect(ART[scene],Rect2(0,0,640,360),false)
	match scene:
		0: _city(t)
		1: _grove(t-14.4)
		2: _waves(t)
		3: _road(t)
	_back.draw_set_transform(Vector2.ZERO)
	if scene == 2:
		_boat(t)

func _birds(t: float, origin: Vector2, speed: float) -> void:
	for i in 7:
		var p := origin + Vector2(t*speed-absf(i-3)*13,sin(i*3.4+t)*3+i*5)
		var wing := sin(t*8+i*4)*3
		var c := Color("202034")
		_back.draw_line(p,p+Vector2(-4,wing-1),c,1.2)
		_back.draw_line(p,p+Vector2(4,wing-1),c,1.2)

func _city(t: float) -> void:
	_birds(t,Vector2(106,77),19)
	for i in 58:
		var p := Vector2(36+fposmod(i*83.7,555),25+fposmod(i*43.71,84))
		_back.draw_rect(Rect2(p,Vector2.ONE),Color(1,.9,.67,.35+.3*sin(i*8+t*2)))
	var k := clampf((t-4.5)/(IMPACT-4.5),0,1)
	var center := Vector2(310,193)
	var head := Vector2(136,28).lerp(center,pow(k,3.1))
	if t>=3.5 and t<IMPACT:
		var power := smoothstep(3.5,5,t)
		var axis := (center-Vector2(136,28)).normalized()
		for i in 90:
			var f := fposmod(i*.739+t*1.4,1)
			var p := head-axis*f*(6+163*k*k)+axis.orthogonal()*sin(i*42.13)*f*18*k
			_back.draw_line(p,p-axis*(1+k*7),Color(1,.51,.15,power*(1-f)*k),1+2*k)
		_glow(_back,head,18+95*k*k,Color(1,.34,.06,power*.96))
		_glow(_back,head,6+42*k*k,Color(1,.81,.33,power))
		_back.draw_circle(head,1+6*k*k,Color(1,1,.88,power))
		_back.draw_line(head-Vector2(26,0),head+Vector2(26,0),Color(1,.96,.76,power*.7),1)
	if t<IMPACT:
		return
	var u := t-IMPACT
	_back.draw_texture_rect(CRATER,Rect2(0,0,640,360),false,Color(1,1,1,smoothstep(0,.45,u)))
	_glow(_back,Vector2(310,238),89,Color(1,.22,.02,.34+.07*sin(11*u)))
	_glow(_back,center,175+260*u,Color(1,.34,.04,exp(-u*.94)))
	_back.draw_arc(center,8+455*u,0,TAU,90,Color(1,.9,.68,maxf(0,1-u*1.3)),6)
	for i in 96:
		var v := Vector2(sin(i*14.75)*152,-40-fposmod(71.5*i,190))
		var p := center+v*u+Vector2.DOWN*93*u*u
		_back.draw_line(p,p-(v+Vector2.DOWN*186*u)*.056,Color("ffb351"),1.6)
	_back.draw_rect(Rect2(0,0,640,360),Color(1,.91,.71,1-smoothstep(.04,.81,u)))

func _grove(t: float) -> void:
	var light := smoothstep(0,2.3,t)
	var gate := Vector2(329,228)
	_glow(_back,gate,68,Color(.04,.92,1,light*(.6+.14*sin(4*t))))
	for i in 72:
		var f := fposmod(i*.618+t*.27,1)
		var theta := t*2.3+i*3.1
		var p := gate+Vector2(cos(theta)*(45-25*f),6-69*f+sin(theta)*6)
		var c := Color(.47,1,.95,sin(PI*f)*light)
		_back.draw_rect(Rect2(p,Vector2.ONE*1.6),c)
		if i%4==0:
			_glow(_back,p,7,c)
	var rise := smoothstep(5.4,7.15,t)
	if rise>0:
		var motion := maxf(0,t-7.15)
		var frame := 1+int(motion*9)%8 if motion>0 else 0
		var height := 44*rise
		var foot := gate+Vector2(-motion*3,13+motion*9)
		var scale_factor := 1.15+motion*.19
		_back.draw_set_transform(foot,0,Vector2.ONE*scale_factor)
		_back.draw_texture_rect_region(BONES,Rect2(-22,7-height,44,height),Rect2(frame*44,88,44,height),Color("a6bfdd"))
		_back.draw_set_transform(Vector2.ZERO)
		_glow(_back,foot,27,Color(.06,.49,.59,.7),.23)

func _ship(t: float) -> Vector2:
	return Vector2(134+(t-25)*22,265+sin(t*2.3)*2.1+sin(t*4)*.5)

func _waves(t: float) -> void:
	_birds(t-25,Vector2(353,75),14)
	for i in 310:
		var f := fposmod(i*.71461,1)
		var p := Vector2(fposmod(i*131.41-t*(3+f*12),640),231+f*128+sin(i*3+t*2)*f*2)
		if p.x<222 and p.y<246:
			continue
		var color := Color("ffe29a") if absf(p.x-440)<15+f*70 else Color("81dcec")
		color.a = (.16+.25*f)*(.5+.5*sin(t*3+i*4))
		_back.draw_rect(Rect2(p,Vector2(2+f*13,1+f)),color)

func _boat(t: float) -> void:
	var p := _ship(t)
	var wood := Color("251a24")
	for i in 24:
		var drift := sin(t*3+i*1.1)*(1+i*.4)
		_back.draw_line(p+Vector2(-54+drift+i*1.7,i*2),p+Vector2(49+drift-i*2,i*2),Color(.09,.07,.14,.68-i*.026),1.7)
	_back.draw_set_transform(p,sin(t*2.3+.9)*.018)
	_back.draw_colored_polygon(PackedVector2Array([Vector2(-80,-22),Vector2(-48,-15),Vector2(52,-15),Vector2(82,-26),Vector2(58,-2),Vector2(42,3),Vector2(-53,3),Vector2(-68,-4)]),wood)
	for i in 5:
		_back.draw_line(Vector2(-68+i*3,-13+i*3),Vector2(64-i*2,-13+i*3),Color("533137"),1.4)
	for i in 8:
		_back.draw_rect(Rect2(-54+i*14,-10,5,4),Color("ffb25c") if i%3==1 else wood)
	_back.draw_line(Vector2(-80,-22),Vector2(-48,-15),Color("d7753e"),2)
	_back.draw_line(Vector2(52,-15),Vector2(100,-35),wood,2)
	_back.draw_line(Vector2(-12,-14),Vector2(-12,-128),wood,4)
	_back.draw_line(Vector2(-12,-116),Vector2(96,-34),wood,1)
	_back.draw_line(Vector2(-12,-119),Vector2(-76,-21),wood,1)
	_back.draw_line(Vector2(-12,-97),Vector2(22,-15),wood,1)
	for i in 30:
		var y := -128+sin(t*5-i*.29)*i*.09
		_back.draw_rect(Rect2(-12+i,y,1.3,8-i*.18),Color("b43222"))
	# Pano em ripas. O pé da vela cede mais que a verga.
	for j in 2:
		var offset := Vector2(-13,-111) if j==0 else Vector2(12,-92)
		var h := 81 if j==0 else 56
		for i in h:
			var u := float(i)/h
			var wind := sin(u*PI)*(9+sin(t*2.25+u*2)*2)
			var x := (-42-u*8 if j==0 else 0.0)+wind
			var w := 65+u*6 if j==0 else 1+u*58
			var shade := .18*sin(u*PI)+.035*sin(22*u+t)
			var cloth := Color("c37646").lightened(shade+.08*j)
			_back.draw_rect(Rect2(offset+Vector2(x,i),Vector2(w,1.3)),cloth)
			for seam in 4:
				var stripe := Color("8f372f") if j==0 and seam==1 else Color("f7b973")
				_back.draw_rect(Rect2(offset+Vector2(x+w*seam*.25,i),Vector2(w*.14 if seam==1 else 1,1.3)),stripe)
			_back.draw_rect(Rect2(offset+Vector2(x+w,i),Vector2(1.5,1.3)),Color("ffe09a"))
	_back.draw_line(Vector2(-60,-112),Vector2(16,-112),wood,2)
	_back.draw_line(Vector2(-69,-35),Vector2(-69,-16),wood,2)
	_back.draw_rect(Rect2(-71,-36,5,7),Color("ffc056"))
	_glow(_back,Vector2(-69,-33),14,Color("ff9227"))
	for i in 65:
		var f := fposmod(t*.64+.618*i,1)
		var x := 64-f*202
		var y := sin(f*PI)*f*10+sin(i*13)*2
		_back.draw_rect(Rect2(x,y,3+f*9,1.5),Color(1,.92,.73,1-f))
	_back.draw_set_transform(Vector2.ZERO)

func _road(t: float) -> void:
	var foot := _hero.position + Vector2.DOWN*12*_hero.scale.y
	# Sombra na coordenada da tela, independente do movimento de câmera.
	_back.draw_set_transform(Vector2.ZERO)
	_glow(_back,foot,28,Color(0,0,0,.76),.23)
	_birds(t-42,Vector2(270,40),13)
	# A roda solta perde velocidade e tomba na beira da estrada.
	var s := clampf((t-42)/2.65,0,1)
	var x := 684-195*s*(2-s)
	var tilt := 1-.74*smoothstep(.68,1,s)
	var ground := Vector2(x,317-12*s)
	var hub := ground+Vector2.UP*(24*tilt+14*absf(sin(s*PI*4))*(1-s))
	_glow(_back,ground,39,Color(0,0,0,.88),.19)
	_back.draw_set_transform(hub,0,Vector2(1,tilt))
	for i in 10:
		var end := Vector2.from_angle(i*TAU/10+x/24)*22
		_back.draw_line(Vector2.ZERO,end,Color("311e23"),4)
		_back.draw_line(Vector2.UP,end+Vector2.UP,Color("bf7844"),2)
	_back.draw_arc(Vector2.ZERO,22,0,TAU,36,Color("241d29"),8)
	_back.draw_arc(Vector2.ZERO,21,0,TAU,36,Color("945330"),4)
	_back.draw_arc(Vector2.ZERO,24,-PI,-.3,18,Color("f2bc73"),1.5)
	_back.draw_circle(Vector2.ZERO,7,Color("32222a"))
	_back.draw_circle(Vector2.UP,5,Color("b7683c"))
	_back.draw_circle(Vector2.UP,2,Color("f9cf8e"))

func _foreground() -> void:
	var t := elapsed
	if t>=IMPACT and t<25:
		for i in 85:
			var f := fposmod(i*.46481+t*.091,1)
			var p := Vector2(fposmod(93*i+sin(f*8+i)*18+t*6,640),360*(1-f))
			var c := Color("ffae57") if t<14.4 else Color("91fbd7")
			c.a = sin(f*PI)*(.55+.4*sin(i+t*4))
			if i%3==0:
				_glow(_front,p,9,c)
			_front.draw_rect(Rect2(p,Vector2.ONE*(1+i%3)),c)
	if t>=25 and t<42:
		var p := _ship(t)
		_front.draw_line(p+Vector2(26,-16),p+Vector2(60,-16),Color("33212a"),2)
	if t>=42:
		for i in 38:
			var f := fposmod(i*.623+(t-42)*(.09+i%4*.018),1)
			var p := Vector2(fposmod(i*71+f*213+sin(i+f*9)*30,640),f*370-8)
			var u := Vector2.from_angle(f*8+i)*Vector2(3,2)
			_front.draw_line(p-u,p+u,Color("e7b449") if i%2==0 else Color("aaca5f"),1.7)
	# O enquadramento reserva espaço para as legendas.
	for i in 48:
		_front.draw_rect(Rect2(0,250+i*2,640,2),Color(.012,.025,.056,.9*pow(i/48.0,1.5)))
	_front.draw_rect(Rect2(0,0,640,17),Color.BLACK)
	_front.draw_rect(Rect2(0,343,640,17),Color.BLACK)
	var fade := 1-smoothstep(0,1.1,t)
	for cut in [14.4,25.0,42.0]:
		fade = maxf(fade,1-smoothstep(.03,.7,absf(t-cut)))
	fade = maxf(fade,smoothstep(47.4,49.9,t))
	_front.draw_rect(Rect2(0,0,640,360),Color(.014,.022,.043,fade))

func _line(value: String, y: float, size: int, font: Font, color: Color) -> void:
	var pos := Vector2(0,y)
	_titles.draw_string_outline(font,pos,value,HORIZONTAL_ALIGNMENT_CENTER,1280,size,6,Color(.02,.02,.05,.85*color.a))
	_titles.draw_string(font,pos,value,HORIZONTAL_ALIGNMENT_CENTER,1280,size,color)

func _lettering() -> void:
	var t := elapsed
	for line in TEXT:
		if t<line[0] or t>line[1]:
			continue
		var alpha := smoothstep(0,.33,minf(t-line[0],line[1]-t))
		var lines := String(line[2]).split("\n")
		for j in lines.size():
			_line(lines[j],646-(lines.size()-1-j)*37,36,FONT,Color(1,.965,.855,alpha))
	if t>47.6:
		var a := smoothstep(47.6,49,t)*(1-smoothstep(52,53.9,t))
		var gold := Color(1,.79,.45,a)
		var w := 260*smoothstep(47.7,50,t)
		_line("Reinos Partidos",382+12*(1-a),117,DISPLAY,gold)
		for side in [-1,1]:
			_titles.draw_line(Vector2(640+side*12,422),Vector2(640+side*(12+w),422),gold,1)
		_titles.draw_rect(Rect2(636,418,8,8),gold)
	if t<_hint and not _standalone:
		var hint := "Pular   B" if _pad else "Pular   Esc"
		_titles.draw_string(FONT,Vector2(0,710),hint,HORIZONTAL_ALIGNMENT_RIGHT,1248,24,Color(.99,.87,.67,minf(1,_hint-t)))
	if _skip>=0:
		_titles.draw_rect(Rect2(0,0,1280,720),Color(0,0,0,smoothstep(0,.28,t-_skip)))
