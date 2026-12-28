extends CanvasLayer
## Também pode ser executada sozinha (F6). A cena que chamou decide quando
## retomar a partida. Toda a animação usa um relógio e coordenadas de 640x360.
signal finished

const PAGE_TIME := 9.0
const PAGES := [
	{
		"art": preload("res://assets/intro/reinos.png"), "tint": Color("ffe3ac"),
		"text": "Antes da magia, os reinos viviam da terra\ne guerreavam por água e alimento."
	},
	{
		"art": preload("res://assets/intro/oito.png"), "tint": Color("ffcd78"),
		"text": "A fé nos Oito deuses guiava a vida dos povos,\ndas colheitas aos juramentos dos reis."
	},
	{
		"art": preload("res://assets/intro/pedrabrasa.png"), "tint": Color("ffdba2"),
		"text": "Na boca do vulcão adormecido de Magmord,\nPedrabrasa prosperava havia mil anos."
	},
	{
		"art": preload("res://assets/intro/cratera.png"), "tint": Color("ff9c48"), "embers": true,
		"text": "Um meteoro reduziu a cidade a uma cratera.\nFoi o Cataclismo."
	},
	{
		"art": preload("res://assets/intro/mata.png"), "tint": Color("94ffdf"),
		"text": "Com o Cataclismo, surgiu a magia. Alguns dominavam\nos elementos. Outros ganharam força sobre-humana."
	},
	{
		"art": preload("res://assets/intro/sepulturas.png"), "tint": Color("9cdfff"),
		"text": "Criaturas estranhas tomaram as matas.\nAté os mortos voltaram a caminhar."
	},
	{
		"art": preload("res://assets/intro/redes.png"), "tint": Color("ffdfb6"),
		"text": "Séculos depois, numa terra distante,\ncresci entre as redes de meu pai, um pescador."
	},
	{
		"art": preload("res://assets/intro/costa.png"), "tint": Color("ffecbe"),
		"text": "Vim aos Reinos Partidos em busca de trabalho.\nMesmo de longe, esta terra já me chamava."
	},
	{
		"art": preload("res://assets/intro/lenhafria.png"), "tint": Color("ffe073"),
		"text": "Meu destino era o Bastião do Carvalho.\nMinha história começa em Lenhafria."
	},
]
const GLOW := preload("res://assets/vfx/glow.png")
const FONT := preload("res://assets/ui/fonts/Jersey10-Regular.ttf")
const DISPLAY := preload("res://assets/ui/fonts/Jacquard24-Regular.ttf")
const SCORE := preload("res://assets/intro/travessia.ogg")
const ENDING := PAGE_TIME * len(PAGES)
const LENGTH := ENDING + 6.0

var _scene := -1
var _camera := Transform2D.IDENTITY
var elapsed := 0.0
var _skip := -1.0
var _hint := 3.4
var _stage := Node2D.new()
var _back := Node2D.new()
var _front := Node2D.new()
var _titles := Node2D.new()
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
	_back.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_stage.add_child(_back)
	_back.draw.connect(_paint)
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
	_scene = mini(int(elapsed/PAGE_TIME),len(PAGES)-1)
	_back.queue_redraw()
	_front.queue_redraw()
	_titles.queue_redraw()

# Enquadramentos em coordenadas da ilustração. Cada par mantém a tela coberta.
const CAMERA := [
	[Vector3(293,178,1.11), Vector3(342,176,1.09)],
	[Vector3(320,180,1.01), Vector3(320,158,1.15)],
	[Vector3(320,180,1.02), Vector3(310,193,1.13)],
	[Vector3(310,193,1.13), Vector3(320,179,1.02)],
	[Vector3(303,180,1.07), Vector3(331,196,1.14)],
	[Vector3(320,180,1.01), Vector3(351,171,1.14)],
	[Vector3(290,193,1.14), Vector3(338,180,1.07)],
	[Vector3(300,183,1.08), Vector3(344,190,1.10)],
	[Vector3(332,190,1.11), Vector3(305,185,1.06)]
]
const SHIP := preload("res://assets/intro/caravela.png")
const CLOAK := preload("res://assets/intro/viajante.png")
const IMPACT := PAGE_TIME*3

func _paint() -> void:
	if elapsed >= ENDING:
		return
	var t := elapsed - _scene*PAGE_TIME
	var shot: Vector3 = CAMERA[_scene][0].lerp(CAMERA[_scene][1],t/PAGE_TIME)
	var offset := Vector2(320,180)-Vector2(shot.x,shot.y)*shot.z
	_camera = Transform2D(0,Vector2.ONE*shot.z,0,offset)
	_back.draw_set_transform_matrix(_camera)
	_back.draw_texture_rect(PAGES[_scene].art,Rect2(0,0,640,360),false)
	match _scene:
		2: _meteor(t)
		5: _spirits(t)
		7: _sail(t)
		8: _walk(t)

func _light(p: Vector2, radius: float, c: Color, flat := 1.0) -> void:
	var v := Vector2(radius,radius*flat)
	_back.draw_texture_rect(GLOW,Rect2(p-v,v*2),false,c)

func _meteor(t: float) -> void:
	if t < 3:
		return
	var k := (t-3)/(PAGE_TIME-3)
	var a := Vector2(146,54)
	var b := Vector2(310,193)
	var head := a.lerp(b,k*k*k)
	var axis := a.direction_to(b)
	var power := smoothstep(0,.16,k)
	for i in 115:
		var f := fposmod(i*.739+t*1.4,1)
		var p := head-axis*f*(6+165*k*k)+axis.orthogonal()*sin(i*42.13)*f*17*k
		_back.draw_line(p,p-axis*(1+k*7),Color(1,.46,.12,power*(1-f)*k),1+2*k)
	_light(head,18+95*k*k,Color(1,.34,.06,power*.95))
	_light(head,6+42*k*k,Color(1,.81,.33,power))
	_back.draw_circle(head,1+6*k*k,Color(1,1,.88,power))
	_back.draw_line(head-Vector2(20,0),head+Vector2(20,0),Color(1,.96,.76,power*.66),1)

func _spirits(t: float) -> void:
	var pulse := .68+.22*sin(t*3)
	_light(Vector2(366,131),27,Color(.16,1,.86,pulse*.6))
	for eye in [Vector2(362,132),Vector2(370,130)]:
		_light(eye,6,Color(.25,1,1,pulse))
		_back.draw_circle(eye,1.05,Color(.78,1,1,pulse))
	# Fios de luz nascem junto à terra e se desfazem no ar.
	for i in 13:
		var base := Vector2(83+fposmod(i*139,475),191+fposmod(i*63,65))
		var f := fposmod(t*(.16+.02*(i%4))+i*.381,1)
		var c := Color(.18,1,.84) if i%3 else Color(.44,.57,1)
		c.a = sin(f*PI)
		_light(base,52,c*.54,.24)
		for j in 16:
			var u := f-.005*j
			var p := base+Vector2(sin(u*12+i)*11+sin(u*24)*4,-u*(72+i%4*23))
			var tint := c
			tint.a *= 1-j/16.0
			if j==0:
				_light(p,23,tint)
				_light(p,7,Color(.83,1,1,c.a))
			_back.draw_circle(p,1.65-j*.08,tint)

func _sail(t: float) -> void:
	var u := t/PAGE_TIME
	var p := Vector2(188+272*u,267-16*u+1.25*sin(t*2.1))
	var w := lerpf(205,156,u)
	var size := Vector2(w,w*2/3)
	var roll := .012*sin(2.1*t+.8)
	_light(p,100,Color(.02,.04,.09,.78),.13)
	# Reflexos fragmentados, espuma na proa e esteira abrindo na popa.
	for i in 88:
		var f := fposmod(i*.618+t*.28,1)
		var x := sin(i*13.3+t*.25)*w*.37
		var q := p+Vector2(x,2+f*35)
		var c := Color("fd9e50") if i%5==0 else Color("231b2f")
		c.a = (1-f)*.54
		_back.draw_line(q,q+Vector2(6+f*8,0),c,1.6)
	_back.draw_set_transform_matrix(_camera*Transform2D(roll,p))
	_back.draw_texture_rect(SHIP,Rect2(-size.x*.5,-size.y*.963,size.x,size.y),false,Color("ebc5a2"))
	for i in 140:
		var f := fposmod(t*.44+.618*i,1)
		var x := w*(.315-f*1.32)
		var spread := maxf(0,f-.48)
		var y := (sin(i*13)*1.8+spread*spread*(i%9)*7)+sin(f*22+t)*.8
		var q := Vector2(x,y)
		_back.draw_line(q,q+Vector2(3+f*8,0),Color(1,.91,.73,(1-f)*.78),1.2)

func _walk(t: float) -> void:
	# A profundidade reduz o passo projetado e a altura na mesma proporção.
	var z := 1.0/(1.0+t*.133)
	var u := (1-z)/(1-1.0/(1.0+PAGE_TIME*.133))
	var p := Vector2(344,283).lerp(Vector2(290,229),u)
	var phase := (t-.18)*PI/.52
	var stride := sin(phase)
	var bob := stride*stride
	_light(p,40*z,Color(.08,.045,.06,.93),.21)
	_back.draw_set_transform_matrix(_camera*Transform2D(0,Vector2.ONE*z,0,p))
	for side in [-1,1]:
		var lift := maxf(0,stride*side)
		var boot := Vector2(side*5.2,side*2.6*cos(phase)-5*lift)
		_back.draw_rect(Rect2(boot-Vector2(4,17),Vector2(8,18)),Color("251b1c"))
		_back.draw_rect(Rect2(boot-Vector2(3,8),Vector2(6,6)),Color("59382b"))
		_back.draw_line(boot-Vector2(3,1),boot+Vector2(3,-1),Color("98603b"),1.4)
	var shoulder := Vector2(-1.35*stride,-8-1.5*bob)
	_back.draw_set_transform_matrix(_camera*Transform2D(.018*stride,Vector2.ONE*z,0,p+shoulder*z))
	_back.draw_texture_rect(CLOAK,Rect2(-30,-83,60,85),false)

func _foreground() -> void:
	var t := elapsed
	var embers: bool = PAGES[_scene].get("embers",false)
	for i in (82 if embers else 44):
		var f := fposmod(i*.46481+t*(.075 if embers else .029),1)
		var p := Vector2(fposmod(93*i+sin(f*8+i)*13+t*4,640),360*(1-f))
		var c: Color = PAGES[_scene].tint
		c.a = sin(f*PI)*(.52+.28*sin(i+t*2))
		if i%3==0:
			_front.draw_texture_rect(GLOW,Rect2(p-Vector2(7,7),Vector2(14,14)),false,c)
		_front.draw_rect(Rect2(p,Vector2.ONE*(1+i%2)),c)
	for i in 56:
		_front.draw_rect(Rect2(0,232+i*2,640,2),Color(.012,.025,.056,.94*pow(i/56.0,1.25)))
	_front.draw_rect(Rect2(0,0,640,17),Color.BLACK)
	_front.draw_rect(Rect2(0,343,640,17),Color.BLACK)
	var flash := smoothstep(IMPACT-.09,IMPACT,t)*(1-smoothstep(IMPACT+.07,IMPACT+.84,t))
	if flash > 0:
		_front.draw_rect(Rect2(0,17,640,326),Color(1,.98,.91,flash))
	_front.draw_rect(Rect2(0,0,640,360),Color(.015,.024,.043,smoothstep(ENDING-1,ENDING,t)))
	# A câmera pode ultrapassar as bordas em janelas fora de 16:9.
	var pad := _stage.position/_stage.scale
	for side in [Rect2(-pad.x,-pad.y,pad.x,360+pad.y*2),Rect2(640,-pad.y,pad.x,360+pad.y*2),
			Rect2(0,-pad.y,640,pad.y),Rect2(0,360,640,pad.y)]:
		_front.draw_rect(side,Color.BLACK)

func _line(value: String, y: float, size: int, font: Font, color: Color) -> void:
	var pos := Vector2(0,y)
	_titles.draw_string_outline(font,pos,value,HORIZONTAL_ALIGNMENT_CENTER,1280,size,6,Color(.02,.02,.05,.85*color.a))
	_titles.draw_string(font,pos,value,HORIZONTAL_ALIGNMENT_CENTER,1280,size,color)

func caption(page: int) -> String:
	return Lang.t(PAGES[page].text)

func _lettering() -> void:
	var t := elapsed
	if t < ENDING:
		var local := fmod(t,PAGE_TIME)
		var alpha := smoothstep(.15,.45,minf(local,PAGE_TIME-local))
		var lines := caption(_scene).split("\n")
		var size := 40
		for line in lines:
			while FONT.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x > 1180:
				size -= 1
		for j in lines.size():
			_line(lines[j],644-(lines.size()-1-j)*43,size,FONT,Color(1,.965,.855,alpha))
	else:
		var a := smoothstep(ENDING,ENDING+1,t)*(1-smoothstep(LENGTH-2,LENGTH,t))
		var gold := Color(1,.79,.45,a)
		var w := 260.0*smoothstep(ENDING,ENDING+2.3,t)
		_line(Lang.game_title(),382+12*(1-a),117,DISPLAY,gold)
		for side in [-1,1]:
			_titles.draw_line(Vector2(640+side*12,422),Vector2(640+side*(12+w),422),gold,1)
		_titles.draw_rect(Rect2(636,418,8,8),gold)
	if t<_hint and not _standalone:
		var hint := Lang.t("Pular   B") if _pad else Lang.t("Pular   Esc")
		_titles.draw_string(FONT,Vector2(0,710),hint,HORIZONTAL_ALIGNMENT_RIGHT,1248,24,Color(.99,.87,.67,minf(1,_hint-t)))
	if _skip>=0:
		_titles.draw_rect(Rect2(0,0,1280,720),Color(0,0,0,smoothstep(0,.28,t-_skip)))
