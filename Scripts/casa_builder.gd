extends Node2D
## Monta o interior de uma casa lendo casa_h1.json / casa_h2.json.
## A casa é escolhida em Jogo.casa_id (a vila define isso ao entrar).

@export var krampus_scene: PackedScene = preload("res://Scenes/krampus.tscn")
@export var cor_noite := Color(0.34, 0.37, 0.58)

const NOMES_ESCONDERIJO := {
	"treein": "a árvore", "sofa": "o sofá", "wardrobe": "o armário", "cabinet": "o armário",
}

var _dados: Dictionary
var _k: CharacterBody2D
var _hud: Hud
var _saidas: Array = []
var _animados: Array = []
var _presentes: Array = []     # {"s": Sprite2D, "pos": Vector2, "pego": bool}
var _esconderijos: Array = []  # {"pos": Vector2, "nome": String}
var _marcadores: Array = []
var _tempo := 0.0
var _pegos := 0
var _cota := 0
var _terminou := false


func _ready() -> void:
	Jogo.garantir_acoes()
	y_sort_enabled = true
	_dados = Jogo.carregar_json("dados/casa_%s.json" % Jogo.casa_id)
	if _dados.is_empty():
		return
	_cota = int(_dados["quota"])

	var fundo := Sprite2D.new()
	fundo.texture = load(Jogo.BASE + "mapas/casa_%s_fundo.png" % Jogo.casa_id)
	fundo.centered = false
	fundo.z_index = -100
	add_child(fundo)

	_decoracao()
	_moveis()
	_presentes_criar()
	_entradas()
	_colisoes()
	_jogador()
	_luzes()

	_hud = Hud.new()
	add_child(_hud)
	_atualizar_hud()
	_hud.msg("%s - pegue presentes (E) e esconda-se nos móveis. Segure SHIFT para andar devagar." % _dados["name"], 5.0)


func _add(s: Sprite2D, z := 0) -> Sprite2D:
	if s:
		s.z_index = z
		add_child(s)
	return s


# ---------- construção ----------
func _decoracao() -> void:
	for r in _dados["rugs"]:
		_add(Jogo.sprite(r[0], Vector2(r[1], r[2]), 0.5, 0.5), -90)
	for d in _dados["decor"]:
		_add(Jogo.sprite(d[0], Vector2(d[1], d[2]), 0.5, 0.5), -80)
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
		if f.has("hide"):
			_esconderijos.append({
				"pos": Vector2(f["hide"][0], f["hide"][1]),
				"nome": NOMES_ESCONDERIJO.get(nome, "o móvel"),
			})


func _presentes_criar() -> void:
	for p in _dados["presents"]:  # [x, y, cor]
		var pos := Vector2(p[0], p[1])
		var s := Jogo.sprite("present_%d" % int(p[2]), pos, 0.5, 0.5)
		if s:
			add_child(s)
			_presentes.append({"s": s, "pos": pos, "pego": false})


func _entradas() -> void:
	for chave in _dados["entries"]:
		var e: Dictionary = _dados["entries"][chave]
		match e["kind"]:
			"door":
				_add(Jogo.sprite("door_in", Vector2(e["x"], 78)), -70)
			"window":
				_add(Jogo.sprite("win_open", Vector2(e["x"], 52), 0.5, 0.5), -70)
		var fogo: bool = e["kind"] == "fire"
		_saidas.append({"id": chave, "pos": Vector2(e["x"], e["y"] + (22.0 if fogo else 24.0)), "label": e["label"]})
		var m := Jogo.sprite("marker", Vector2(e["x"], e["y"] + (-10.0 if fogo else 8.0)))
		if m:
			m.z_index = 50
			add_child(m)
			_marcadores.append(m)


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


# ---------- HUD ----------
func _atualizar_hud() -> void:
	_hud.set_contador("PRESENTES", "%d / %d" % [_pegos, _cota])
	var falta := _cota - _pegos
	if falta > 0:
		_hud.set_objetivo("Pegue mais %d presente%s" % [falta, "s" if falta > 1 else ""])
	else:
		_hud.set_objetivo("Fuja por uma saída!")


func _atualizar_estado() -> void:
	if _k.escondido:
		_hud.set_estado("OCULTO", Color(0.4, 0.85, 1.0))
	else:
		_hud.set_estado("FURTIVO", Color(0.6, 1.0, 0.6))


# ---------- loop ----------
func _process(delta: float) -> void:
	if _k == null or _terminou:
		return
	_tempo += delta
	for a in _animados:
		var i := int(_tempo / a["periodo"]) % 2
		a["s"].texture = Jogo.textura(a["prefixo"] + str(i))
	var pronto := _pegos >= _cota
	for m in _marcadores:
		m.modulate.a = (0.7 + 0.3 * sin(_tempo * 8.0)) if pronto else 0.2
	_atualizar_estado()

	if _k.travado and not _k.escondido:
		_hud.prompt("")
		return

	# escondido: só dá para sair
	if _k.escondido:
		_hud.prompt("[E] Sair do esconderijo")
		if Input.is_action_just_pressed("interagir"):
			_k.global_position += Vector2(0, 16)
			_k.esconder(false)
		return

	# escolhe a ação mais próxima: presente, esconderijo ou saída
	var pos := _k.global_position
	var melhor := {}
	var dmin := 1e9
	for p in _presentes:
		if p["pego"]:
			continue
		var d := (pos + Vector2(0, -8)).distance_to(p["pos"])
		if d < 34.0 and d < dmin:
			dmin = d
			melhor = {"tipo": "presente", "dado": p, "label": "Pegar presente"}
	for h in _esconderijos:
		var d := pos.distance_to(h["pos"]) + 8.0  # presente/saída têm prioridade em empate
		if d < 38.0 + 8.0 and d < dmin:
			dmin = d
			melhor = {"tipo": "esconder", "dado": h, "label": "Esconder-se em " + h["nome"]}
	for sd in _saidas:
		var d := pos.distance_to(sd["pos"])
		if d < 52.0 and d < dmin:
			dmin = d
			var falta := _cota - _pegos
			melhor = {"tipo": "saida", "dado": sd,
				"label": sd["label"] if falta <= 0 else "Saída (faltam %d presentes)" % falta}

	_hud.prompt("" if melhor.is_empty() else "[E] " + melhor["label"])
	if melhor.is_empty() or not Input.is_action_just_pressed("interagir"):
		return
	match melhor["tipo"]:
		"presente":
			_pegar(melhor["dado"])
		"esconder":
			_k.esconder(true, melhor["dado"]["pos"])
		"saida":
			_tentar_sair(melhor["dado"])


func _pegar(p: Dictionary) -> void:
	p["pego"] = true
	_pegos += 1
	var s: Sprite2D = p["s"]
	var tw := create_tween().set_parallel(true)
	tw.tween_property(s, "position:y", s.position.y - 26.0, 0.3)
	tw.tween_property(s, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(s.queue_free)
	_atualizar_hud()
	if _pegos == _cota:
		_hud.msg("Saco cheio! Fuja por uma saída (porta, janela ou chaminé) - ou pegue mais presentes.", 4.5)


func _tentar_sair(saida: Dictionary) -> void:
	var falta := _cota - _pegos
	if falta > 0:
		_hud.msg("Ainda faltam %d presentes para a cota desta casa!" % falta, 3.0)
		return
	_terminou = true
	_k.travado = true
	_hud.prompt("")
	Jogo.concluidas[Jogo.casa_id] = true
	Jogo.presentes[Jogo.casa_id] = _pegos
	# volta para a vila, na porta/janela/chaminé por onde saiu
	var vila := Jogo.carregar_json("dados/vila.json")
	for e in vila["entries"][Jogo.casa_id]:
		if e["id"] == saida["id"]:
			Jogo.spawn = Vector2(e["ret"][0], e["ret"][1])
			Jogo.tem_spawn = true
	var corpo := "Presentes roubados nesta casa: %d\nTotal roubado: %d" % [_pegos, Jogo.total_presentes()]
	_hud.painel("%s saqueada!" % _dados["name"], corpo, func(): _hud.ir_para("res://Scenes/vila.tscn"))
