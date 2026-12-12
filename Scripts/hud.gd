class_name Hud
extends CanvasLayer
## Textos na tela: dica "[E] ...", mensagens e o fade preto entre cenas.

var _prompt: Label
var _msg: Label
var _fade: ColorRect
var _msg_id := 0


func _ready() -> void:
	layer = 10

	_prompt = _novo_label(16)
	_prompt.position = Vector2(0, 476)
	_prompt.size = Vector2(960, 28)
	add_child(_prompt)

	_msg = _novo_label(14)
	_msg.position = Vector2(50, 396)
	_msg.size = Vector2(860, 76)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0.04, 0.06, 0.15, 0.93)
	fundo.border_color = Color(0.85, 0.7, 0.35)
	fundo.set_border_width_all(2)
	fundo.set_content_margin_all(10)
	_msg.add_theme_stylebox_override("normal", fundo)
	_msg.visible = false
	add_child(_msg)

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


func _novo_label(tamanho: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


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


func ir_para(caminho: String) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.3)
	await tw.finished
	Jogo.fade_pendente = true
	get_tree().change_scene_to_file(caminho)
