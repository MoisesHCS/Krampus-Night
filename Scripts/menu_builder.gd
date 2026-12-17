extends Node2D
## Menu inicial do Krampus' Night. Anexe ao nó raiz (Node2D) da cena menu.tscn.

@export var krampus_scene: PackedScene = preload("res://Scenes/krampus.tscn")

const AJUDA := """WASD / SETAS ....... mover
E / ESPAÇO .......... interagir
SHIFT ............... andar devagar
ESC ................. pausar
M ................... ligar / desligar o som

COMO JOGAR
- Invada as 3 casas da vila pelas entradas
  (janela, porta dos fundos ou chaminé).
- Roube os presentes sem entrar no cone de
  visão de moradores e animais.
- Tábuas e enfeites fazem barulho: use SHIFT.
- Esconda-se atrás de sofás, armários e da árvore.
- Volte a uma saída com os presentes e fuja!
- Depois, siga a estrada até o castelo..."""

var _botoes: Array[Button] = []
var _sel := 0
var _ajuda: Panel
var _fade: ColorRect
var _titulo: Label
var _saindo := false


func _ready() -> void:
	Jogo.garantir_acoes()
	get_tree().paused = false
	_cenario()
	_interface()
	Som.musica(self, "vila")
	_pintar()
	if Jogo.fade_pendente:
		Jogo.fade_pendente = false
		_fade.modulate.a = 1.0
		create_tween().tween_property(_fade, "modulate:a", 0.0, 0.4)


# ---------- cenário ----------
func _cenario() -> void:
	var fundo := Jogo.sprite("menu_bg", Vector2.ZERO, 0.0, 0.0)
	fundo.z_index = -10
	add_child(fundo)

	var casa := Jogo.sprite("house2", Vector2(760, 470))
	casa.scale = Vector2(1.05, 1.05)
	casa.modulate = Color(0.5, 0.56, 0.75)
	casa.z_index = 5
	add_child(casa)
	for p in [[560, 478, "pine_l"], [640, 492, "pine_m"], [905, 485, "pine_l"], [40, 486, "pine_l"],
			[330, 500, "pine_m"], [420, 480, "pine_s"], [235, 495, "pine_s"]]:
		var a := Jogo.sprite(p[2], Vector2(p[0], p[1]))
		a.modulate = Color(0.25, 0.31, 0.44)
		a.z_index = 4
		add_child(a)

	# Krampus parado, grande, olhando para a casa
	var k := krampus_scene.instantiate()
	k.travado = true
	k.ultima_direcao = "south"
	var cam := k.get_node_or_null("Camera2D")
	if cam:
		k.remove_child(cam)
		cam.queue_free()
	k.position = Vector2(120, 495)
	k.scale = Vector2(3.2, 3.2)
	k.z_index = 6
	add_child(k)
	k.get_node("AnimatedSprite2D").play("idle_south")

	# neve
	var neve := CPUParticles2D.new()
	neve.texture = Jogo.textura("snow1")
	neve.position = Vector2(480, -10)
	neve.amount = 140
	neve.lifetime = 9.0
	neve.preprocess = 9.0
	neve.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	neve.emission_rect_extents = Vector2(500, 2)
	neve.direction = Vector2(-0.2, 1.0)
	neve.spread = 8.0
	neve.gravity = Vector2.ZERO
	neve.initial_velocity_min = 30.0
	neve.initial_velocity_max = 70.0
	neve.scale_amount_min = 0.7
	neve.scale_amount_max = 1.6
	neve.z_index = 20
	add_child(neve)


# ---------- interface ----------
func _interface() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 10
	add_child(cl)

	var sombra := _rotulo("KRAMPUS' NIGHT", 44, Color(0.23, 0.04, 0.06))
	sombra.position = Vector2(4, 68)
	cl.add_child(sombra)
	_titulo = _rotulo("KRAMPUS' NIGHT", 44, Color(0.94, 0.82, 0.48))
	_titulo.add_theme_color_override("font_outline_color", Color(0.54, 0.1, 0.13))
	_titulo.add_theme_constant_override("outline_size", 12)
	_titulo.position = Vector2(0, 64)
	cl.add_child(_titulo)

	var sub := _rotulo("uma noite de furtividade natalina", 14, Color(0.62, 0.71, 0.84))
	sub.position = Vector2(0, 126)
	cl.add_child(sub)

	var nomes := ["JOGAR", "CONTROLES / REGRAS", "", "SAIR"]
	for i in nomes.size():
		var b := Button.new()
		b.text = nomes[i]
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(315, 196 + i * 58)
		b.size = Vector2(330, 46)
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_acao.bind(i))
		b.mouse_entered.connect(func():
			if _sel != i:
				_sel = i
				Som.sfx(self, "click", -6.0)
				_pintar())
		cl.add_child(b)
		_botoes.append(b)

	var dica := _rotulo("W S / SETAS para escolher  -  ENTER para confirmar", 12, Color(0.42, 0.49, 0.66))
	dica.position = Vector2(0, 470)
	cl.add_child(dica)

	# créditos (canto inferior direito)
	var cred := _rotulo("Desenvolvido por:\nMoisés Henrique Campanholo da Silva\nBryan Juogiski Martini", 12, Color(0.78, 0.84, 0.94))
	cred.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cred.position = Vector2(-14, 432)
	cred.size = Vector2(960, 64)
	cred.add_theme_color_override("font_outline_color", Color.BLACK)
	cred.add_theme_constant_override("outline_size", 6)
	cl.add_child(cred)

	# janela de ajuda
	_ajuda = Panel.new()
	_ajuda.position = Vector2(120, 40)
	_ajuda.size = Vector2(720, 460)
	_ajuda.add_theme_stylebox_override("panel", _caixa(Color(0.055, 0.086, 0.19, 0.97), Color(0.94, 0.82, 0.48), 3))
	_ajuda.visible = false
	cl.add_child(_ajuda)
	var t := _rotulo("CONTROLES E REGRAS", 22, Color(0.94, 0.82, 0.48))
	t.position = Vector2(0, 14)
	t.size = Vector2(720, 30)
	_ajuda.add_child(t)
	var corpo := Label.new()
	corpo.text = AJUDA
	corpo.position = Vector2(40, 58)
	corpo.size = Vector2(640, 360)
	corpo.add_theme_font_size_override("font_size", 15)
	corpo.add_theme_color_override("font_color", Color(0.86, 0.9, 1.0))
	_ajuda.add_child(corpo)
	var v := _rotulo("ESC / ENTER para voltar", 13, Color(0.42, 0.49, 0.66))
	v.position = Vector2(0, 428)
	v.size = Vector2(720, 20)
	_ajuda.add_child(v)

	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.03, 0.06)
	_fade.size = Vector2(960, 540)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	cl.add_child(_fade)


func _rotulo(texto: String, tamanho: int, cor: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.size = Vector2(960, tamanho + 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _caixa(fundo: Color, borda: Color, largura: int) -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = fundo
	f.border_color = borda
	f.set_border_width_all(largura)
	return f


func _pintar() -> void:
	for i in _botoes.size():
		var on := i == _sel
		var normal := _caixa(Color(0.54, 0.1, 0.13, 0.92) if on else Color(0.055, 0.086, 0.19, 0.9),
				Color(0.94, 0.82, 0.48) if on else Color(0.23, 0.29, 0.47), 3)
		for estilo in ["normal", "hover", "pressed", "focus"]:
			_botoes[i].add_theme_stylebox_override(estilo, normal)
		_botoes[i].add_theme_color_override("font_color", Color(1, 0.95, 0.77) if on else Color(0.78, 0.84, 0.94))
		_botoes[i].add_theme_color_override("font_hover_color", Color(1, 0.95, 0.77))
	_botoes[2].text = "SOM: " + ("LIGADO" if Som.ligado else "DESLIGADO")


# ---------- ações ----------
func _unhandled_input(ev: InputEvent) -> void:
	if _saindo:
		return
	if _ajuda.visible:
		if ev.is_action_pressed("ui_cancel") or ev.is_action_pressed("ui_accept") or ev.is_action_pressed("interagir"):
			_ajuda.visible = false
			Som.sfx(self, "click")
			get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("move_up") or ev.is_action_pressed("ui_up"):
		_sel = (_sel + _botoes.size() - 1) % _botoes.size()
		Som.sfx(self, "click", -6.0)
		_pintar()
	elif ev.is_action_pressed("move_down") or ev.is_action_pressed("ui_down"):
		_sel = (_sel + 1) % _botoes.size()
		Som.sfx(self, "click", -6.0)
		_pintar()
	elif ev.is_action_pressed("ui_accept") or ev.is_action_pressed("interagir"):
		_acao(_sel)
	elif ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_M:
		_acao(2)


func _acao(i: int) -> void:
	if _saindo or _ajuda.visible:
		return
	match i:
		0:
			_saindo = true
			Jogo.novo_jogo()
			Som.sfx(self, "door")
			var tw := create_tween()
			tw.tween_property(_fade, "modulate:a", 1.0, 0.4)
			await tw.finished
			Jogo.fade_pendente = true
			get_tree().change_scene_to_file("res://Scenes/vila.tscn")
		1:
			Som.sfx(self, "click")
			_ajuda.visible = true
		2:
			Som.alternar(self)
			Som.sfx(self, "click")
			_pintar()
		3:
			get_tree().quit()
