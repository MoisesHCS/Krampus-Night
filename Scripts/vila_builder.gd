extends Node2D
## Monta a vila do Krampus' Night lendo o vila.json (exportado do jogo HTML).
## Anexe ao nó raiz (Node2D) da cena vila.tscn.

@export var krampus_scene: PackedScene = preload("res://Scenes/krampus.tscn")
@export var cor_noite := Color(0.20, 0.25, 0.48)  # maior = noite mais clara
@export var energia_luz := 1.2                     # menor = luzes mais fracas

const PLACA := "PLACA: \"CASTELO DO REI GELADO - Entrada proibida. O portão só se abrirá ao final da longa noite de Natal.\" (continua em breve...)"
const PORTAO := "O portão está trancado com correntes de gelo. Algo se move do outro lado... Aqui começa a CONTINUAÇÃO desta história. Em breve!"

var _dados: Dictionary
var _k: CharacterBody2D
var _hud: Hud
var _inter: Array = []
var _luzes_casa_h3: Array[PointLight2D] = []
var _dados_luzes_h3: Array = []


func _adicionar_casa_h3() -> void:
	var extra := Jogo.carregar_json("dados/casa_h3_vila.json")
	if extra.is_empty():
		return
	_dados["houses"]["h3"] = extra["house"]
	_dados["entries"]["h3"] = extra["entries"]
	_dados["props"].append_array(extra["props"])
	_dados["solids"].append_array(extra["solids"])
	_dados_luzes_h3 = extra["lights"]


func _ready() -> void:
	Jogo.garantir_acoes()
	y_sort_enabled = true  # quem está mais embaixo na tela é desenhado na frente

	_dados = Jogo.carregar_json("dados/vila.json")
	if _dados.is_empty():
		return
	_adicionar_casa_h3()

	_criar_chao()
	_criar_props()
	_criar_colisoes()
	_criar_jogador()
	_criar_luzes()
	_criar_interacoes()

	_hud = Hud.new()
	add_child(_hud)
	Som.musica(self, "vila")
	_atualizar_hud()
	_mensagem_inicial()


# ---------- mapa ----------
func _criar_chao() -> void:
	var chao := Sprite2D.new()
	chao.name = "Chao"
	chao.texture = load(Jogo.BASE + "mapas/vila_chao.png")
	chao.centered = false
	chao.z_index = -100  # sempre atrás de tudo
	add_child(chao)


func _criar_props() -> void:
	for p in _dados["props"]:
		var s := Jogo.sprite(p["tex"], Vector2(p["x"], p["y"]), p["ox"], p["oy"])
		if s:
			add_child(s)


func _criar_colisoes() -> void:
	var corpo := StaticBody2D.new()
	corpo.name = "Colisoes"
	add_child(corpo)
	for r in _dados["solids"]:
		_retangulo(corpo, r["x"], r["y"], r["w"], r["h"])
	# paredes invisíveis nas bordas do mapa
	var w: float = _dados["size"][0]
	var h: float = _dados["size"][1]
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


func _criar_jogador() -> void:
	_k = krampus_scene.instantiate()
	if Jogo.tem_spawn:
		_k.position = Jogo.spawn
		Jogo.tem_spawn = false
	else:
		_k.position = Vector2(_dados["playerStart"]["x"], _dados["playerStart"]["y"])
	add_child(_k)

	var cam := _k.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	cam.zoom = Vector2.ONE
	cam.offset = Vector2(0, -24)  # centraliza no corpo, não nos pés
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(_dados["size"][0])
	cam.limit_bottom = int(_dados["size"][1])

	# neve cobrindo a tela inteira com o zoom novo
	var neve := cam.get_node_or_null("NeveCaindo") as GPUParticles2D
	if neve:
		neve.amount = 500
		var mat := neve.process_material as ParticleProcessMaterial
		if mat:
			mat.emission_box_extents = Vector3(640, 360, 1)


# ---------- noite e luzes ----------
func _criar_luzes() -> void:
	var noite := CanvasModulate.new()
	noite.color = cor_noite
	add_child(noite)
	for l in _dados["lights"]:
		var c: Array = l["color"]
		var cor := Color8(int(c[0]), int(c[1]), int(c[2]))
		add_child(Jogo.nova_luz(Vector2(l["x"], l["y"]), l["r"], cor, l["a"] * energia_luz))
	for l in _dados_luzes_h3:
		var c: Array = l["color"]
		var luz := Jogo.nova_luz(Vector2(l["x"], l["y"]), l["r"], Color8(int(c[0]), int(c[1]), int(c[2])), 0.0)
		luz.energy = 0.0
		_luzes_casa_h3.append(luz)
		add_child(luz)
	# luz fria que acompanha o Krampus
	_k.add_child(Jogo.nova_luz(Vector2(0, -24), 120.0, Color(0.8, 0.8, 1.0), 0.6))


# ---------- interações (tecla E) ----------
func _criar_interacoes() -> void:
	for casa_id in _dados["entries"]:
		for e in _dados["entries"][casa_id]:
			var pos := Vector2(e["x"], e["y"])
			_inter.append({"pos": pos, "r": 46.0, "casa": casa_id, "entrada": e})
			if not e.get("locked", false) and not Jogo.concluidas.get(casa_id, false):
				_marcador(pos)
	_inter.append({"pos": Vector2(2090, 720), "r": 46.0, "rotulo": "Ler a placa", "msg": PLACA})
	_inter.append({"pos": Vector2(2220, 640), "r": 80.0, "rotulo": "Examinar o portão", "msg": PORTAO})


func _marcador(pos: Vector2) -> void:
	var m := Jogo.sprite("marker", pos + Vector2(0, -22))
	if m == null:
		return
	m.z_index = 50
	add_child(m)
	var tw := create_tween().set_loops()
	tw.tween_property(m, "position:y", m.position.y - 4, 0.5)
	tw.tween_property(m, "position:y", m.position.y, 0.5)


func _rotulo(it: Dictionary) -> String:
	if it.has("casa"):
		var nome: String = _dados["houses"][it["casa"]]["name"]
		if not it["entrada"].get("locked", false) and Jogo.concluidas.get(it["casa"], false):
			return nome + ": já saqueada"
		return it["entrada"]["label"]
	return it["rotulo"]


func _process(_delta: float) -> void:
	if _k == null:
		return
	var perto_da_casa_h3 := _k.global_position.distance_to(Vector2(1600, 500)) < 250.0
	for i in _luzes_casa_h3.size():
		var alvo := float(_dados_luzes_h3[i]["a"]) * energia_luz if perto_da_casa_h3 else 0.0
		_luzes_casa_h3[i].energy = move_toward(_luzes_casa_h3[i].energy, alvo, _delta * 2.5)
	if _k.travado:
		_hud.prompt("")
		return
	var melhor := {}
	var dmin := 1e9
	for it in _inter:
		var d := _k.global_position.distance_to(it["pos"])
		if d < it["r"] and d < dmin:
			dmin = d
			melhor = it
	_hud.prompt("" if melhor.is_empty() else "[E] " + _rotulo(melhor))
	if not melhor.is_empty() and Input.is_action_just_pressed("interagir"):
		_agir(melhor)


func _agir(it: Dictionary) -> void:
	if not it.has("casa"):
		if it.get("rotulo", "") == "Examinar o portÃ£o":
			Som.sfx(self, "locked")
		_hud.msg(it["msg"], 7.0)
		return
	var casa: String = it["casa"]
	var e: Dictionary = it["entrada"]
	if e.get("locked", false):
		Som.sfx(self, "locked")
		_hud.msg("A porta principal esta trancada. Tente a porta lateral, a janela, a chamine ou o alcapao.", 3.5)
	elif Jogo.concluidas.get(casa, false):
		Som.sfx(self, "locked")
		_hud.msg("Esta casa ja foi saqueada. Siga para a outra!", 3.0)
	else:
		Jogo.casa_id = casa
		Jogo.casa_entrada = e["id"]
		Som.sfx(self, e.get("sfx", "door"))
		_k.travado = true
		_hud.ir_para("res://Scenes/casa.tscn")


func _agir_legado(it: Dictionary) -> void:
	if not it.has("casa"):
		if it.get("rotulo", "") == "Examinar o portão":
			Som.sfx(self, "locked")
		_hud.msg(it["msg"], 7.0)
		return
	var casa: String = it["casa"]
	var e: Dictionary = it["entrada"]
	if e.get("locked", false):
		Som.sfx(self, "locked")
		_hud.msg("A porta principal esta trancada. Tente a porta lateral, a janela, a chaminé ou o alçapão.", 3.5)
		return
	if e.get("locked", false):
		Som.sfx(self, "locked")
		_hud.msg("A porta da frente está trancada. Tente a janela lateral, a porta dos fundos ou a chaminé.", 3.5)
	elif Jogo.concluidas.get(casa, false):
		Som.sfx(self, "locked")
		_hud.msg("Esta casa já foi saqueada. Siga para a outra!", 3.0)
	else:
		Jogo.casa_id = casa
		Jogo.casa_entrada = e["id"]
		Som.sfx(self, e.get("sfx", "door"))
		_k.travado = true
		_hud.ir_para("res://Scenes/casa.tscn")


func _atualizar_hud() -> void:
	_hud.set_contador("TOTAL ROUBADO", str(Jogo.total_presentes()))
	_hud.set_estado("")
	var faltantes: Array = []
	for id in _dados["houses"]:
		if not Jogo.concluidas.get(id, false):
			faltantes.append(_dados["houses"][id]["name"])
	if faltantes.is_empty():
		_hud.set_objetivo("Siga a estrada até o castelo (leste)")
	elif faltantes.size() == 1:
		_hud.set_objetivo("Invada a %s" % faltantes[0])
	else:
		_hud.set_objetivo("Invada uma das %d casas restantes" % faltantes.size())


func _mensagem_inicial() -> void:
	var todas := true
	for id in _dados["houses"]:
		if not Jogo.concluidas.get(id, false):
			todas = false
			break
	if todas:
		if Jogo.final_visto:
			_hud.msg("As tres casas foram saqueadas! Siga a estrada ate o castelo (leste).", 6.0)
		else:
			Jogo.final_visto = true
			_tela_final()
	elif not Jogo.intro_vista:
		Jogo.intro_vista = true
		_hud.msg("Noite de Natal... Invada as tres casas da vila, roube os presentes e siga ate o castelo. Aproxime-se das entradas e aperte E.", 7.0)


func _mensagem_inicial_legado() -> void:
	var todas := true
	for id in _dados["houses"]:
		if not Jogo.concluidas.get(id, false):
			todas = false
			break
	if todas:
		if Jogo.final_visto:
			_hud.msg("As duas casas foram saqueadas! Siga a estrada até o castelo (leste).", 6.0)
		else:
			Jogo.final_visto = true
			_tela_final()
	elif not Jogo.intro_vista:
		Jogo.intro_vista = true
		_hud.msg("Noite de Natal... Invada as casas da vila, roube os presentes e siga a estrada até o castelo. Aproxime-se das entradas e aperte E.", 7.0)


func _tela_final() -> void:
	_k.travado = true
	await get_tree().create_timer(0.9).timeout
	Som.sfx(self, "win")
	var corpo := "As tres casas foram saqueadas!\nPresentes roubados: %d\nO castelo ainda guarda seus segredos..." % Jogo.total_presentes()
	_hud.painel_opcoes("PROTOTIPO CONCLUIDO!", corpo, [
		{"texto": "Continuar explorando a vila", "cb": func(): _k.travado = false},
		{"texto": "Menu principal", "cb": func(): _hud.ir_para("res://Scenes/menu.tscn")},
	])


func _tela_final_legado() -> void:
	_k.travado = true
	await get_tree().create_timer(0.9).timeout
	Som.sfx(self, "win")
	var corpo := "As duas casas foram saqueadas!\nPresentes roubados: %d\nO castelo ainda guarda seus segredos..." % Jogo.total_presentes()
	_hud.painel_opcoes("PROTÓTIPO CONCLUÍDO!", corpo, [
		{"texto": "Continuar explorando a vila", "cb": func(): _k.travado = false},
		{"texto": "Menu principal", "cb": func(): _hud.ir_para("res://Scenes/menu.tscn")},
	])
