class_name Hud
extends CanvasLayer
## Textos na tela: contador, objetivo, estado, dica "[E] ...", mensagens, painéis e fade.

var _prompt: Label
var _msg: Label
var _fade: ColorRect
var _msg_id := 0

var _cont_titulo: Label
var _cont_valor: Label
var _objetivo: Label
var _estado: Label

var _painel: Panel
var _painel_titulo: Label
var _painel_corpo: Label
var _painel_cb := Callable()
var _painel_ativo := false
var _painel_dica: Label
var _painel_ops: Label
var _ops: Array = []   # opções do painel: [{"texto": String, "cb": Callable}]
var _sel := 0
var _painel_tok := 0          # evita que um painel antigo reative depois de fechado
var _pausado := false
var _trocando := false        # true durante a troca de cena (fade)
var pausavel := true          # false = ESC não abre o menu de pausa
var pausa_extra: Array = []   # opções extras do menu de pausa (ex.: "Abandonar casa")


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS  # o HUD continua funcionando com o jogo pausado

	# --- contador (canto superior esquerdo) ---
	_cont_titulo = _novo_label(12, HORIZONTAL_ALIGNMENT_LEFT)
	_cont_titulo.position = Vector2(14, 8)
	_cont_titulo.size = Vector2(300, 18)
	_cont_titulo.add_theme_color_override("font_color", Color(0.85, 0.8, 0.6))
	add_child(_cont_titulo)
	_cont_valor = _novo_label(24, HORIZONTAL_ALIGNMENT_LEFT)
	_cont_valor.position = Vector2(14, 24)
	_cont_valor.size = Vector2(300, 32)
	add_child(_cont_valor)

	# --- objetivo (topo, centro) e estado (topo, direita) ---
	_objetivo = _novo_label(14, HORIZONTAL_ALIGNMENT_CENTER)
	_objetivo.position = Vector2(260, 10)
	_objetivo.size = Vector2(440, 22)
	add_child(_objetivo)
	_estado = _novo_label(16, HORIZONTAL_ALIGNMENT_RIGHT)
	_estado.position = Vector2(700, 10)
	_estado.size = Vector2(246, 24)
	add_child(_estado)

	# --- dica e mensagens ---
	_prompt = _novo_label(16)
	_prompt.position = Vector2(0, 476)
	_prompt.size = Vector2(960, 28)
	add_child(_prompt)

	_msg = _novo_label(14)
	_msg.position = Vector2(50, 396)
	_msg.size = Vector2(860, 76)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_msg.add_theme_stylebox_override("normal", _caixa())
	_msg.visible = false
	add_child(_msg)

	# --- painel central (casa concluída etc.) ---
	_painel = Panel.new()
	_painel.position = Vector2(230, 125)
	_painel.size = Vector2(500, 280)
	_painel.add_theme_stylebox_override("panel", _caixa())
	_painel.visible = false
	add_child(_painel)
	_painel_titulo = _novo_label(24)
	_painel_titulo.position = Vector2(0, 26)
	_painel_titulo.size = Vector2(500, 34)
	_painel.add_child(_painel_titulo)
	_painel_corpo = _novo_label(16)
	_painel_corpo.position = Vector2(24, 80)
	_painel_corpo.size = Vector2(452, 90)
	_painel_corpo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_painel.add_child(_painel_corpo)
	_painel_dica = _novo_label(14)
	_painel_dica.text = "[E] Continuar"
	_painel_dica.position = Vector2(0, 236)
	_painel_dica.size = Vector2(500, 24)
	_painel_dica.add_theme_color_override("font_color", Color(0.85, 0.8, 0.6))
	_painel.add_child(_painel_dica)
	_painel_ops = _novo_label(18)
	_painel_ops.position = Vector2(0, 170)
	_painel_ops.size = Vector2(500, 100)
	_painel_ops.visible = false
	_painel.add_child(_painel_ops)

	# --- fade ---
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.size = Vector2(960, 540)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	add_child(_fade)
	if Jogo.fade_pendente:
		Jogo.fade_pendente = false
		_fade.modulate.a = 1.0
		create_tween().tween_property(_fade, "modulate:a", 0.0, 0.35)


func _caixa() -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = Color(0.04, 0.06, 0.15, 0.93)
	f.border_color = Color(0.85, 0.7, 0.35)
	f.set_border_width_all(2)
	f.set_content_margin_all(10)
	return f


func _novo_label(tamanho: int, alinh := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.horizontal_alignment = alinh
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _process(_delta: float) -> void:
	if not _painel_ativo:
		return
	if not _ops.is_empty():
		if Input.is_action_just_pressed("move_up"):
			_sel = (_sel + _ops.size() - 1) % _ops.size()
			Som.sfx(self, "click", -6.0)
			_desenhar_ops()
		elif Input.is_action_just_pressed("move_down"):
			_sel = (_sel + 1) % _ops.size()
			Som.sfx(self, "click", -6.0)
			_desenhar_ops()
		elif Input.is_action_just_pressed("interagir"):
			_painel_ativo = false
			_painel.visible = false
			var cb: Callable = _ops[_sel]["cb"]
			Som.sfx(self, "click")
			_ops = []
			cb.call()
	elif Input.is_action_just_pressed("interagir"):
		_painel_ativo = false
		_painel.visible = false
		_painel_cb.call()


# ---------- API ----------
func set_contador(titulo: String, valor: String) -> void:
	_cont_titulo.text = titulo
	_cont_valor.text = valor


func set_objetivo(texto: String) -> void:
	_objetivo.text = texto


func set_estado(texto: String, cor := Color.WHITE) -> void:
	_estado.text = texto
	_estado.add_theme_color_override("font_color", cor)


func prompt(texto: String) -> void:
	_prompt.text = texto
	_prompt.visible = texto != ""


func msg(texto: String, segundos := 4.0) -> void:
	_msg.text = texto
	_msg.visible = true
	_msg_id += 1
	var meu_id := _msg_id
	await get_tree().create_timer(segundos).timeout
	if meu_id == _msg_id:
		_msg.visible = false


func _desenhar_ops() -> void:
	var linhas: Array[String] = []
	for i in _ops.size():
		linhas.append(("> " if i == _sel else "   ") + str(_ops[i]["texto"]))
	_painel_ops.text = "\n".join(linhas)


## Painel com opções (setas/W S para escolher, E para confirmar).
func painel_opcoes(titulo: String, corpo: String, ops: Array, sel0 := 0, atraso := 0.5) -> void:
	_painel_tok += 1
	var meu := _painel_tok
	_painel_ativo = false
	_painel_titulo.text = titulo
	_painel_corpo.text = corpo
	_ops = ops
	_sel = sel0
	_painel_dica.visible = false
	_painel_ops.visible = true
	_painel_ops.position.y = 170.0 if corpo != "" else 90.0
	_desenhar_ops()
	_painel.visible = true
	_msg.visible = false
	if atraso > 0.0:
		await get_tree().create_timer(atraso).timeout
	if meu == _painel_tok:
		_painel_ativo = true


func painel(titulo: String, corpo: String, ao_continuar: Callable) -> void:
	_painel_tok += 1
	var meu := _painel_tok
	_painel_ativo = false
	_ops = []
	_painel_dica.visible = true
	_painel_ops.visible = false
	_painel_titulo.text = titulo
	_painel_corpo.text = corpo
	_painel_cb = ao_continuar
	_painel.visible = true
	_msg.visible = false
	await get_tree().create_timer(0.5).timeout  # evita fechar com o mesmo toque do E
	if meu == _painel_tok:
		_painel_ativo = true


func ir_para(caminho: String) -> void:
	_trocando = true
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.3)
	await tw.finished
	Jogo.fade_pendente = true
	get_tree().change_scene_to_file(caminho)


# ---------- pausa (ESC) e som (M) ----------
func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_M:
		Som.alternar(self)
		msg("Som: " + ("LIGADO" if Som.ligado else "DESLIGADO"), 1.2)
		return
	if not ev.is_action_pressed("ui_cancel"):
		return
	if _pausado:
		_continuar()
		get_viewport().set_input_as_handled()
	elif pausavel and not _painel.visible and not _trocando:
		_pausar()
		get_viewport().set_input_as_handled()


func _pausar(sel0 := 0, atraso := 0.5) -> void:
	_pausado = true
	get_tree().paused = true
	Som.abafar(true)
	var ops: Array = [
		{"texto": "Continuar", "cb": _continuar},
		{"texto": "Som: " + ("LIGADO" if Som.ligado else "DESLIGADO"), "cb": func():
			Som.alternar(self)
			_pausar(1, 0.0)},
	]
	ops.append_array(pausa_extra)
	ops.append({"texto": "Menu principal", "cb": func():
		_pausado = false
		get_tree().paused = false
		Som.abafar(false)
		ir_para("res://Scenes/menu.tscn")})
	painel_opcoes("PAUSA", "", ops, sel0, atraso)


func _continuar() -> void:
	_pausado = false
	_painel_tok += 1
	_painel_ativo = false
	_painel.visible = false
	_ops = []
	get_tree().paused = false
	Som.abafar(false)


## Para usar nas opções extras da pausa: despausa antes de sair da cena.
func sair_da_pausa() -> void:
	_pausado = false
	get_tree().paused = false
	Som.abafar(false)
