extends Node2D
## Monta o interior de uma casa lendo casa_h1.json / casa_h2.json.
## A casa é escolhida em Jogo.casa_id (a vila define isso ao entrar).

@export var krampus_scene: PackedScene = preload("res://Scenes/krampus.tscn")
@export var cor_noite := Color(0.34, 0.37, 0.58)

var _dados: Dictionary
var _k: CharacterBody2D
var _hud: Hud
var _saidas: Array = []
var _animados: Array = []
var _tempo := 0.0


func _ready() -> void:
	Jogo.garantir_acoes()
	y_sort_enabled = true
	_dados = Jogo.carregar_json("dados/casa_%s.json" % Jogo.casa_id)
	if _dados.is_empty():
		return

	var fundo := Sprite2D.new()
	fundo.texture = load(Jogo.BASE + "mapas/casa_%s_fundo.png" % Jogo.casa_id)
	fundo.centered = false
	fundo.z_index = -100
	add_child(fundo)

	_decoracao()
	_moveis()
	_entradas()
	_colisoes()
	_jogador()
	_luzes()

	_hud = Hud.new()
	add_child(_hud)
	_hud.msg("%s - esgueire-se pela casa. Segure SHIFT para andar devagar." % _dados["name"], 4.5)


func _add(s: Sprite2D, z := 0) -> Sprite2D:
	if s:
		s.z_index = z
		add_child(s)
	return s


func _decoracao() -> void:
	for r in _dados["rugs"]:
		_add(Jogo.sprite(r[0], Vector2(r[1], r[2]), 0.5, 0.5), -90)
	for d in _dados["decor"]:
		_add(Jogo.sprite(d[0], Vector2(d[1], d[2]), 0.5, 0.5), -80)
	# janelas decorativas na parede norte
	var janelas := [[100, 52], [560, 52]] if Jogo.casa_id == "h1" else [[110, 52], [610, 52]]
	for j in janelas:
		_add(Jogo.sprite("win_in", Vector2(j[0], j[1]), 0.5, 0.5), -80)


func _moveis() -> void:
	for f in _dados["furniture"]:
		var nome: String = f["k"]
		var prefixo := ""
		var periodo := 0.15
		if f.get("anim", "") == "fire":
			prefixo = "fire_"
		elif f.get("anim", "") == "tree":
			prefixo = "treein_"
			periodo = 0.45
		var s := Jogo.sprite(prefixo + "0" if prefixo != "" else nome, Vector2(f["x"], f["y"]))
		if s:
			add_child(s)
			if prefixo != "":
				_animados.append({"s": s, "prefixo": prefixo, "periodo": periodo})


func _entradas() -> void:
	for chave in _dados["entries"]:
		var e: Dictionary = _dados["entries"][chave]
		match e["kind"]:
			"door":
				_add(Jogo.sprite("door_in", Vector2(e["x"], 78)), -70)
			"window":
				_add(Jogo.sprite("win_open", Vector2(e["x"], 52), 0.5, 0.5), -70)
		var desloc := 22.0 if e["kind"] == "fire" else 24.0
		_saidas.append({"id": chave, "pos": Vector2(e["x"], e["y"] + desloc), "label": e["label"]})


func _colisoes() -> void:
	var corpo := StaticBody2D.new()
	corpo.name = "Colisoes"
	add_child(corpo)
	for r in _dados["solids"]:
		var forma := CollisionShape2D.new()
		var ret := RectangleShape2D.new()
		ret.size = Vector2(r["w"], r["h"])
		forma.shape = ret
		forma.position = Vector2(r["x"] + r["w"] / 2.0, r["y"] + r["h"] / 2.0)
		corpo.add_child(forma)


func _jogador() -> void:
	_k = krampus_scene.instantiate()
	var e: Dictionary = _dados["entries"][Jogo.casa_entrada]
	_k.position = Vector2(e["spawn"][0], e["spawn"][1])
	add_child(_k)
	var cam := _k.get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.zoom = Vector2.ONE
		cam.offset = Vector2.ZERO
		cam.limit_left = 0
		cam.limit_top = 0
		cam.limit_right = 960
		cam.limit_bottom = 540
		cam.position_smoothing_enabled = false
		var neve := cam.get_node_or_null("NeveCaindo")
		if neve:
			neve.queue_free()  # sem neve dentro de casa


func _luzes() -> void:
	var noite := CanvasModulate.new()
	noite.color = cor_noite
	add_child(noite)
	for l in _dados["lights"]:  # [x, y, raio, [r,g,b], intensidade]
		var c: Array = l[3]
		add_child(Jogo.nova_luz(Vector2(l[0], l[1]), l[2], Color8(int(c[0]), int(c[1]), int(c[2])), l[4] * 1.3))
	for f in _dados["furniture"]:
		if f.has("light"):  # [x, y, raio, [r,g,b]]
			var c: Array = f["light"][3]
			add_child(Jogo.nova_luz(Vector2(f["light"][0], f["light"][1]), f["light"][2], Color8(int(c[0]), int(c[1]), int(c[2])), 1.0))
	_k.add_child(Jogo.nova_luz(Vector2(0, -24), 105.0, Color(0.82, 0.8, 1.0), 0.5))


func _process(delta: float) -> void:
	if _k == null:
		return
	_tempo += delta
	for a in _animados:
		var i := int(_tempo / a["periodo"]) % 2
		a["s"].texture = Jogo.textura(a["prefixo"] + str(i))

	if _k.travado:
		_hud.prompt("")
		return
	var melhor := {}
	var dmin := 1e9
	for sd in _saidas:
		var d := _k.global_position.distance_to(sd["pos"])
		if d < 52.0 and d < dmin:
			dmin = d
			melhor = sd
	_hud.prompt("" if melhor.is_empty() else "[E] " + melhor["label"])
	if not melhor.is_empty() and Input.is_action_just_pressed("interagir"):
		_sair(melhor)


func _sair(saida: Dictionary) -> void:
	# volta para a vila, na porta/janela/chaminé por onde saiu
	var vila := Jogo.carregar_json("dados/vila.json")
	for e in vila["entries"][Jogo.casa_id]:
		if e["id"] == saida["id"]:
			Jogo.spawn = Vector2(e["ret"][0], e["ret"][1])
			Jogo.tem_spawn = true
	_k.travado = true
	_hud.ir_para("res://Scenes/vila.tscn")
