class_name Jogo
extends RefCounted
## Estado global do jogo + funções de ajuda. Não precisa ser autoload:
## as variáveis "static" valem para o jogo todo (de qualquer cena: Jogo.casa_id).

# Se a sua pasta tiver outro nome/caminho, mude só esta linha:
const BASE := "res://Assets/krampus_night_arte/"
const PASTAS := ["exterior", "interior", "itens_efeitos", "personagens"]

static var casa_id := "h1"          # casa que está sendo invadida
static var casa_entrada := "back"   # por onde o Krampus entrou
static var spawn := Vector2.ZERO    # onde nasce na vila ao voltar
static var tem_spawn := false
static var concluidas := {}         # {"h1": true}
static var presentes := {}          # {"h1": 5}
static var fade_pendente := false
static var intro_vista := false
static var final_visto := false

static var _cache := {}
static var _tex_luz: GradientTexture2D


## Zera tudo para começar uma partida nova.
static func novo_jogo() -> void:
	casa_id = "h1"
	casa_entrada = "back"
	spawn = Vector2.ZERO
	tem_spawn = false
	concluidas = {}
	presentes = {}
	fade_pendente = false
	intro_vista = false
	final_visto = false


static func total_presentes() -> int:
	var t := 0
	for k in presentes:
		t += int(presentes[k])
	return t


static func garantir_acoes() -> void:
	_acao("interagir", [KEY_E, KEY_SPACE])
	_acao("furtivo", [KEY_SHIFT])


static func _acao(nome: String, teclas: Array) -> void:
	if InputMap.has_action(nome):
		return
	InputMap.add_action(nome)
	for t in teclas:
		var ev := InputEventKey.new()
		ev.physical_keycode = t
		InputMap.action_add_event(nome, ev)


static func carregar_json(rel: String) -> Dictionary:
	var arq = load(BASE + rel)
	if arq == null or not (arq is JSON):
		push_error("Não achei " + BASE + rel + " - confira a constante BASE em jogo.gd")
		return {}
	return arq.data


static func textura(nome: String) -> Texture2D:
	if _cache.has(nome):
		return _cache[nome]
	var tex: Texture2D = null
	for pasta in PASTAS:
		var caminho := "%s%s/%s.png" % [BASE, pasta, nome]
		if ResourceLoader.exists(caminho):
			tex = load(caminho)
			break
	if tex == null:
		push_warning("Textura não encontrada: " + nome)
	_cache[nome] = tex
	return tex


## Sprite com a origem do jogo HTML (ox, oy de 0 a 1; 0.5/1 = embaixo no centro).
static func sprite(nome: String, pos: Vector2, ox := 0.5, oy := 1.0) -> Sprite2D:
	var tex := textura(nome)
	if tex == null:
		return null
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-ox * tex.get_width(), -oy * tex.get_height()).round()
	s.position = pos
	return s


static func nova_luz(pos: Vector2, raio: float, cor: Color, energia: float) -> PointLight2D:
	if _tex_luz == null:
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 1))
		grad.set_color(1, Color(1, 1, 1, 0))
		_tex_luz = GradientTexture2D.new()
		_tex_luz.gradient = grad
		_tex_luz.fill = GradientTexture2D.FILL_RADIAL
		_tex_luz.fill_from = Vector2(0.5, 0.5)
		_tex_luz.fill_to = Vector2(0.5, 0.0)
		_tex_luz.width = 256
		_tex_luz.height = 256
	var luz := PointLight2D.new()
	luz.texture = _tex_luz
	luz.texture_scale = raio * 2.0 / 256.0
	luz.position = pos
	luz.color = cor
	luz.energy = energia
	return luz
