extends Node2D
## Monta a vila do Krampus' Night lendo o vila.json exportado do jogo HTML.
## Anexe este script ao nó raiz (Node2D) da cena vila.tscn.

# Se a sua pasta tiver outro nome/caminho, mude só esta linha:
const BASE := "res://Assets/krampus_night_arte/"
const PASTAS := ["exterior", "interior", "itens_efeitos", "personagens"]

@export var krampus_scene: PackedScene = preload("res://Scenes/krampus.tscn")
@export var cor_noite := Color(0.20, 0.25, 0.48)  # maior = noite mais clara
@export var energia_luz := 0.8                     # menor = luzes mais fracas

var _cache := {}


func _ready() -> void:
	y_sort_enabled = true  # quem está mais embaixo na tela é desenhado na frente

	var arquivo = load(BASE + "dados/vila.json")
	if arquivo == null or not (arquivo is JSON):
		push_error("Não achei " + BASE + "dados/vila.json - confira a constante BASE no topo do script.")
		return
	var dados: Dictionary = arquivo.data

	_criar_chao()
	_criar_props(dados)
	_criar_colisoes(dados)
	_criar_jogador(dados)
	_criar_luzes(dados)


func _textura(nome: String) -> Texture2D:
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


func _criar_chao() -> void:
	var chao := Sprite2D.new()
	chao.name = "Chao"
	chao.texture = load(BASE + "mapas/vila_chao.png")
	chao.centered = false
	chao.z_index = -100  # sempre atrás de tudo
	add_child(chao)


func _criar_props(dados: Dictionary) -> void:
	for p in dados["props"]:
		var tex := _textura(p["tex"])
		if tex == null:
			continue
		var s := Sprite2D.new()
		s.texture = tex
		s.centered = false
		# ox/oy = ponto de origem do sprite (0.5, 1 = embaixo no centro)
		s.offset = Vector2(-p["ox"] * tex.get_width(), -p["oy"] * tex.get_height()).round()
		s.position = Vector2(p["x"], p["y"])
		add_child(s)


func _criar_colisoes(dados: Dictionary) -> void:
	var corpo := StaticBody2D.new()
	corpo.name = "Colisoes"
	add_child(corpo)
	for r in dados["solids"]:
		_retangulo(corpo, r["x"], r["y"], r["w"], r["h"])
	# paredes invisíveis nas bordas do mapa
	var w: float = dados["size"][0]
	var h: float = dados["size"][1]
	var t := 64.0
	_retangulo(corpo, -t, -t, w + 2 * t, t)
	_retangulo(corpo, -t, h, w + 2 * t, t)
	_retangulo(corpo, -t, 0, t, h)
	_retangulo(corpo, w, 0, t, h)


func _retangulo(corpo: StaticBody2D, x: float, y: float, w: float, h: float) -> void:
	var forma := CollisionShape2D.new()
	var ret := RectangleShape2D.new()
	ret.size = Vector2(w, h)
	forma.shape = ret
	forma.position = Vector2(x + w / 2.0, y + h / 2.0)
	corpo.add_child(forma)


func _criar_jogador(dados: Dictionary) -> void:
	var k: CharacterBody2D = krampus_scene.instantiate()
	k.position = Vector2(dados["playerStart"]["x"], dados["playerStart"]["y"])
	add_child(k)

	var cam := k.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	cam.zoom = Vector2.ONE
	cam.offset = Vector2(0, -24)  # centraliza no corpo, não nos pés
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(dados["size"][0])
	cam.limit_bottom = int(dados["size"][1])

	# neve cobrindo a tela inteira com o zoom novo
	var neve := cam.get_node_or_null("NeveCaindo") as GPUParticles2D
	if neve:
		neve.amount = 500
		var mat := neve.process_material as ParticleProcessMaterial
		if mat:
			mat.emission_box_extents = Vector3(640, 360, 1)


# ---------- noite e luzes ----------
func _textura_luz() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 256
	tex.height = 256
	return tex


func _nova_luz(pos: Vector2, raio: float, cor: Color, energia: float) -> PointLight2D:
	var luz := PointLight2D.new()
	luz.texture = _textura_luz_cache
	luz.texture_scale = raio * 2.0 / 256.0
	luz.position = pos
	luz.color = cor
	luz.energy = energia
	return luz


var _textura_luz_cache: GradientTexture2D


func _criar_luzes(dados: Dictionary) -> void:
	var noite := CanvasModulate.new()
	noite.color = cor_noite
	add_child(noite)

	_textura_luz_cache = _textura_luz()
	for l in dados["lights"]:
		var c: Array = l["color"]
		var cor := Color8(int(c[0]), int(c[1]), int(c[2]))
		add_child(_nova_luz(Vector2(l["x"], l["y"]), l["r"], cor, l["a"] * energia_luz))

	# luz fria que acompanha o Krampus
	var k := get_node_or_null("Krampus")
	if k == null:
		for filho in get_children():
			if filho is CharacterBody2D:
				k = filho
	if k:
		k.add_child(_nova_luz(Vector2(0, -24), 120.0, Color(0.8, 0.8, 1.0), 0.6))
