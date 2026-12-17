extends Node2D
## Monta o interior de uma casa lendo casa_h1.json / casa_h2.json / casa_h3.json.
## A casa é escolhida em Jogo.casa_id (a vila define isso ao entrar).

@export var krampus_scene: PackedScene = preload("res://Scenes/krampus.tscn")
@export var cor_noite := Color(0.34, 0.37, 0.58)

const NOMES_ESCONDERIJO := {
	"treein": "a árvore", "sofa": "o sofá", "wardrobe": "o armário", "cabinet": "o armário",
}

var _dados: Dictionary
var _k: CharacterBody2D
var jogador: CharacterBody2D   # os moradores e o cão leem daqui
var congelado := false         # true = fim de jogo (descoberto / saiu da casa)
var _hud: Hud
var _saidas: Array = []
var _animados: Array = []
var _presentes: Array = []     # {"s": Sprite2D, "pos": Vector2, "pego": bool}
var _esconderijos: Array = []  # {"pos": Vector2, "nome": String}
var _marcadores: Array = []
var _tempo := 0.0
var _pegos := 0
var _cota := 0

# furtividade
var _astar := AStarGrid2D.new()
var _bloqueios: Array[Rect2] = []   # móveis (um pouco maiores) que os moradores evitam
var _visao: Array[Rect2] = []       # móveis altos que bloqueiam a visão
var _moradores: Array = []
var _cao: Cao
var _camada: CanvasLayer            # cones de visão e anéis de som (acima da escuridão)
var _ruido: EfeitoRuido
var _zonas: Array = []              # zonas de tábua que range / vidros
var _ultimo_ruido := -9.0


func _ready() -> void:
	Jogo.garantir_acoes()
	y_sort_enabled = true
	_dados = Jogo.carregar_json("dados/casa_%s.json" % Jogo.casa_id)
	if _dados.is_empty():
		return
	# A cota é o mínimo para concluir a casa: nunca exige mais presentes do que existem
	# (e quem quiser pode pegar todos os outros mesmo assim).
	_cota = mini(int(_dados["quota"]), _dados["presents"].size())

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
	_navegacao()
	_zonas_de_ruido()
	_camada = CanvasLayer.new()
	_camada.layer = 5
	add_child(_camada)
	_ruido = EfeitoRuido.new()
	_camada.add_child(_ruido)
	_criar_moradores()

	_hud = Hud.new()
	add_child(_hud)
	_hud.pausa_extra = [{"texto": "Abandonar a casa (voltar à vila)", "cb": func():
		_hud.sair_da_pausa()
		_spawn_vila(Jogo.casa_entrada)
		_hud.ir_para("res://Scenes/vila.tscn")}]
	Som.musica(self, "casa")
	Som.sfx(self, "door", -4.0)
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
	var janelas: Array
	if _dados.has("windows"):
		janelas = _dados["windows"]
	else:
		janelas = [[100, 52], [560, 52]] if Jogo.casa_id == "h1" else [[110, 52], [610, 52]]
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
		if e.get("visual", true):
			match e["kind"]:
				"door":
					_add(Jogo.sprite("door_in", Vector2(e["x"], e.get("sprite_y", 78))), -70)
				"window":
					_add(Jogo.sprite("win_open", Vector2(e["x"], e.get("sprite_y", 52)), 0.5, 0.5), -70)
		var fogo: bool = e["kind"] == "fire"
		_saidas.append({"id": chave, "pos": Vector2(e["x"], e["y"] + float(e.get("exit_offset", 22.0 if fogo else 24.0))), "label": e["label"]})
		var m := Jogo.sprite("marker", Vector2(e["x"], e["y"] + float(e.get("marker_offset", -10.0 if fogo else 8.0))))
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
	var entrada_id := Jogo.casa_entrada
	if not _dados["entries"].has(entrada_id):
		push_warning("Entrada '%s' não existe em %s; usando a entrada lateral." % [entrada_id, Jogo.casa_id])
		entrada_id = "side" if _dados["entries"].has("side") else _dados["entries"].keys()[0]
	var e: Dictionary = _dados["entries"][entrada_id]
	_k.position = Vector2(e["spawn"][0], e["spawn"][1])
	add_child(_k)
	jogador = _k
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


# ---------- navegação e visão ----------
func _navegacao() -> void:
	for f in _dados["furniture"]:
		var bw: float = f["body"][0]
		var bh: float = f["body"][1]
		_bloqueios.append(Rect2(f["x"] - bw / 2.0 - 6.0, f["y"] - bh - 6.0, bw + 12.0, bh + 12.0))
		if f.get("sight", false):
			_visao.append(Rect2(f["x"] - bw / 2.0, f["y"] - bh, bw, bh))
	for r in _dados.get("no_walk", []):
		_bloqueios.append(Rect2(r["x"], r["y"], r["w"], r["h"]))
	_astar.region = Rect2i(0, 0, 30, 16)
	_astar.cell_size = Vector2(32, 32)
	_astar.offset = Vector2(16, 14 + 16)  # posições = centro de cada célula
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	for r in 16:
		for c in 30:
			if _celula_bloqueada(c, r):
				_astar.set_point_solid(Vector2i(c, r), true)


func _celula_bloqueada(c: int, r: int) -> bool:
	if _dados["grid"][r][c] == "#":
		return true
	var cel := Rect2(c * 32 + 3, 14 + r * 32 + 3, 26, 26)
	for b in _bloqueios:
		if cel.intersects(b):
			return true
	return false


func _celula_livre(p: Vector2) -> Vector2i:
	var c := Vector2i(clampi(int(floor(p.x / 32.0)), 0, 29), clampi(int(floor((p.y - 14.0) / 32.0)), 0, 15))
	if not _astar.is_point_solid(c):
		return c
	var melhor := c
	var dmin := 1e9
	for r in 16:
		for cc in 30:
			if not _astar.is_point_solid(Vector2i(cc, r)):
				var d := float((cc - c.x) * (cc - c.x) + (r - c.y) * (r - c.y))
				if d < dmin:
					dmin = d
					melhor = Vector2i(cc, r)
	return melhor


func centro_livre(p: Vector2) -> Vector2:
	var c := _celula_livre(p)
	return Vector2(c.x * 32 + 16, 14 + c.y * 32 + 16)


func achar_caminho(de: Vector2, para: Vector2) -> PackedVector2Array:
	var pts := _astar.get_point_path(_celula_livre(de), _celula_livre(para))
	if pts.size() > 0:
		pts.remove_at(0)
	return pts


func bloqueia_visao(p: Vector2) -> bool:
	var c := int(floor(p.x / 32.0))
	var r := int(floor((p.y - 14.0) / 32.0))
	if r < 0 or r >= 16 or c < 0 or c >= 30:
		return true
	if _dados["grid"][r][c] == "#":
		return true
	for b in _visao:
		if b.has_point(p):
			return true
	return false


func comprimento_raio(origem: Vector2, ang: float, alcance: float) -> float:
	var dir := Vector2.from_angle(ang)
	var d := 0.0
	while d < alcance:
		if bloqueia_visao(origem + dir * d):
			return d
		d += 6.0
	return alcance


func linha_livre(a: Vector2, b: Vector2) -> bool:
	var dist := a.distance_to(b)
	if dist < 1.0:
		return true
	var dir := (b - a) / dist
	var d := 8.0
	while d < dist:
		if bloqueia_visao(a + dir * d):
			return false
		d += 8.0
	return true


# ---------- moradores, cão e barulho ----------
func _criar_moradores() -> void:
	for r in _dados["residents"]:
		var m := Morador.new()
		add_child(m)
		m.iniciar(self, r, _camada)
		_moradores.append(m)
	if _dados.has("dog"):
		_cao = Cao.new()
		add_child(_cao)
		_cao.iniciar(self, Vector2(_dados["dog"]["x"], _dados["dog"]["y"]))


func _zonas_de_ruido() -> void:
	for n in _dados["noise"]:
		var z := {"rect": Rect2(n["x"], n["y"], n["w"], n["h"]), "tipo": n["kind"], "usado": false, "vaso": null}
		if n["kind"] == "creak":
			var s := Jogo.sprite("creak", Vector2(n["x"] + n["w"] / 2.0, n["y"] + n["h"] / 2.0), 0.5, 0.5)
			if s:
				s.scale = Vector2(n["w"] / float(s.texture.get_width()), n["h"] / float(s.texture.get_height()))
				s.modulate.a = 0.5
				s.z_index = -85
				add_child(s)
		elif n.has("dec"):
			var v := Jogo.sprite("vase", Vector2(n["dec"][0], n["dec"][1]))
			if v:
				v.modulate = Color(0.91, 0.94, 1.0)
				add_child(v)
				z["vaso"] = v
		_zonas.append(z)


func _checar_ruido() -> void:
	if not _k.barulhento or _k.escondido:
		return
	var pos := _k.global_position
	for z in _zonas:
		if z["usado"] or not z["rect"].has_point(pos):
			continue
		if z["tipo"] == "creak":
			if _tempo - _ultimo_ruido > 0.8:
				_ultimo_ruido = _tempo
				Som.sfx(self, "creak")
				ouvir_ruido(pos, 220.0)
		else:
			z["usado"] = true
			_ultimo_ruido = _tempo
			Som.sfx(self, "glass")
			ouvir_ruido(pos, 330.0)
			if z["vaso"]:
				_estilhacos(z["vaso"].position + Vector2(0, -10))
				z["vaso"].queue_free()


func _estilhacos(pos: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.texture = Jogo.textura("spark")
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 14
	p.lifetime = 0.5
	p.spread = 180.0
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 120.0
	p.gravity = Vector2.ZERO
	p.z_index = 80
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## Chamado quando algo faz barulho: o morador mais próximo vai investigar e o cão pode acordar.
func ouvir_ruido(pos: Vector2, raio: float) -> void:
	_ruido.adicionar(pos, raio)
	var melhor: Morador = null
	var dmin := 1e9
	for m in _moradores:
		if m.estado == "capturou":
			continue
		var d: float = m.position.distance_to(pos)
		if d < raio * 1.9 and d < dmin:
			dmin = d
			melhor = m
	if melhor:
		if melhor.estado != "investigar":
			Som.sfx(self, "alert", -6.0)
		melhor.investigar(pos)
	if _cao and _cao.estado == "dormindo" and _cao.position.distance_to(pos) < raio * 0.85 + 60.0:
		_cao.acordar()


## Chamado quando um morador ou o cão encontra o Krampus.
func pego_por(quem: Node) -> void:
	if congelado:
		return
	congelado = true
	_k.travado = true
	_hud.prompt("")
	Som.sfx(self, "caught")
	if quem is Morador:
		quem.capturar()
	_hud.set_estado("DESCOBERTO!", Color(1.0, 0.3, 0.3))
	_tremer()
	await get_tree().create_timer(0.85).timeout
	_hud.painel_opcoes("Descoberto!", "%s te viu!\nOs presentes que você pegou ficaram para trás." % str(quem.nome), [
		{"texto": "Tentar de novo", "cb": func(): _hud.ir_para("res://Scenes/casa.tscn")},
		{"texto": "Voltar para a vila", "cb": func(): _spawn_vila(Jogo.casa_entrada); _hud.ir_para("res://Scenes/vila.tscn")},
	])


func _tremer() -> void:
	var cam := _k.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	var tw := create_tween()
	for i in 6:
		tw.tween_property(cam, "offset", Vector2(randf_range(-5, 5), randf_range(-5, 5)), 0.04)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.04)


func _spawn_vila(id_entrada: String) -> void:
	var vila := Jogo.carregar_json("dados/vila.json")
	if Jogo.casa_id == "h3":
		var extra := Jogo.carregar_json("dados/casa_h3_vila.json")
		if not extra.is_empty():
			vila["entries"]["h3"] = extra["entries"]
	for e in vila["entries"][Jogo.casa_id]:
		if e["id"] == id_entrada:
			Jogo.spawn = Vector2(e["ret"][0], e["ret"][1])
			Jogo.tem_spawn = true


# ---------- HUD ----------
func _atualizar_hud() -> void:
	_hud.set_contador("PRESENTES", "%d / %d" % [_pegos, _cota])
	var falta := _cota - _pegos
	var total := _presentes.size()
	if falta > 0:
		_hud.set_objetivo("Pegue mais %d presente%s (a casa tem %d, não precisa de todos)" % [falta, "s" if falta > 1 else "", total])
	elif _pegos < total:
		_hud.set_objetivo("Cota cumprida! Fuja por uma saída (ou pegue mais)")
	else:
		_hud.set_objetivo("Casa limpa! Fuja por uma saída!")


func _atualizar_estado() -> void:
	var alerta := _cao != null and _cao.estado == "guarda"
	for m in _moradores:
		if m.em_alerta():
			alerta = true
	if _k.escondido:
		_hud.set_estado("OCULTO", Color(0.4, 0.85, 1.0))
	elif alerta:
		_hud.set_estado("ALERTA", Color(1.0, 0.6, 0.25))
	elif _tempo - _ultimo_ruido < 1.1:
		_hud.set_estado("BARULHO", Color(1.0, 0.9, 0.35))
	else:
		_hud.set_estado("FURTIVO", Color(0.6, 1.0, 0.6))


# ---------- loop ----------
func _process(delta: float) -> void:
	if _k == null or congelado:
		return
	_tempo += delta
	_checar_ruido()
	for m in _moradores:
		if m.ve_jogador(_k):
			pego_por(m)
			return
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
			Som.sfx(self, "hide", -4.0)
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
			Som.sfx(self, "hide")
		"saida":
			_tentar_sair(melhor["dado"])


func _pegar(p: Dictionary) -> void:
	p["pego"] = true
	_pegos += 1
	Som.sfx(self, "pickup")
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
		Som.sfx(self, "locked")
		_hud.msg("Ainda faltam %d presente%s para a cota (você não precisa pegar todos os presentes da casa)." % [falta, "s" if falta > 1 else ""], 3.5)
		return
	congelado = true
	_k.travado = true
	_hud.prompt("")
	Som.sfx(self, "climb" if saida["id"] == "chimney" else "door")
	get_tree().create_timer(0.3).timeout.connect(func(): Som.sfx(self, "win"))
	Jogo.concluidas[Jogo.casa_id] = true
	Jogo.presentes[Jogo.casa_id] = _pegos
	_spawn_vila(saida["id"])
	var corpo := "Presentes roubados nesta casa: %d\nTotal roubado: %d" % [_pegos, Jogo.total_presentes()]
	_hud.painel("%s saqueada!" % _dados["name"], corpo, func(): _hud.ir_para("res://Scenes/vila.tscn"))
