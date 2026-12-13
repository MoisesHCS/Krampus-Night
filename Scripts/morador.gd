class_name Morador
extends Node2D
## Morador que patrulha a casa, tem cone de visão e investiga barulhos.

var casa: Node
var nome := "O morador"
var tipo := "adult"          # adult | child
var velocidade := 46.0
var fov := 1.05              # abertura do cone, em radianos
var alcance := 190.0
var wps: Array = []          # [[x, y, tempo_de_espera], ...]

var estado := "patrulha"     # patrulha | investigar | capturou
var face := PI / 2.0         # para onde olha (0 = direita, PI/2 = baixo)

var _caminho := PackedVector2Array()
var _wi := 0
var _espera := 0.0
var _espera_max := 1.0
var _inv_t := 0.0
var _andando := false

var _anim: AnimatedSprite2D
var _balao: Sprite2D
var _cone: Polygon2D
var _cone_borda: Line2D


func iniciar(c: Node, dados: Dictionary, camada_cones: Node) -> void:
	casa = c
	nome = dados["name"]
	tipo = dados["type"]
	velocidade = dados["speed"]
	fov = dados["fov"]
	alcance = dados["range"]
	wps = dados["wps"]

	# sprite com animações de andar (4 quadros) nas 4 direções
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	for d in ["down", "up", "left", "right"]:
		frames.add_animation("walk_" + d)
		frames.set_animation_speed("walk_" + d, 6.0)
		frames.set_animation_loop("walk_" + d, true)
		for f in 4:
			frames.add_frame("walk_" + d, Jogo.textura("%s_%s_%d" % [tipo, d, f]))
		frames.add_animation("idle_" + d)
		frames.set_animation_loop("idle_" + d, false)
		frames.add_frame("idle_" + d, Jogo.textura("%s_%s_0" % [tipo, d]))
	_anim = AnimatedSprite2D.new()
	_anim.sprite_frames = frames
	_anim.offset = Vector2(0, -0.45 * Jogo.textura(tipo + "_down_0").get_height())  # pés na origem
	add_child(_anim)

	# lanterna / vela
	add_child(Jogo.nova_luz(Vector2(0, -20), 120.0 if tipo == "adult" else 90.0, Color8(255, 190, 90), 0.85))

	_balao = Jogo.sprite("question", Vector2(0, -64))
	_balao.z_index = 60
	_balao.visible = false
	add_child(_balao)

	# cone de visão (fica numa camada acima da escuridão, em coordenadas do mundo)
	_cone = Polygon2D.new()
	camada_cones.add_child(_cone)
	_cone_borda = Line2D.new()
	_cone_borda.width = 1.0
	_cone_borda.closed = true
	camada_cones.add_child(_cone_borda)

	var ini: Vector2 = casa.centro_livre(Vector2(wps[0][0], wps[0][1]))
	position = ini + Vector2(0, 4)
	_proximo_wp()


func _proximo_wp() -> void:
	var wp: Array = wps[_wi % wps.size()]
	_wi += 1
	_caminho = casa.achar_caminho(position, Vector2(wp[0], wp[1]))
	_espera = 0.0
	_espera_max = float(wp[2])


func investigar(pos: Vector2) -> void:
	if estado == "capturou":
		return
	estado = "investigar"
	_inv_t = 0.0
	_caminho = casa.achar_caminho(position, pos)
	_balao.texture = Jogo.textura("question")
	_balao.visible = true


func capturar() -> void:
	estado = "capturou"
	_balao.texture = Jogo.textura("exclaim")
	_balao.visible = true
	_anim.stop()


func em_alerta() -> bool:
	return estado == "investigar"


func ve_jogador(k: CharacterBody2D) -> bool:
	if estado == "capturou":
		return false
	if k.escondido:
		return position.distance_to(k.global_position) < 26.0
	var olho := position + Vector2(0, -14)
	var alvo := k.global_position + Vector2(0, -14)
	var d := olho.distance_to(alvo)
	if d > alcance:
		return false
	if d < 24.0:
		return true
	if absf(angle_difference(face, (alvo - olho).angle())) > fov / 2.0:
		return false
	return casa.linha_livre(olho, alvo)


func _process(dt: float) -> void:
	if estado != "capturou" and not casa.congelado:
		_andando = false
		if estado == "patrulha":
			_balao.visible = false
			if _caminho.size() > 0:
				_mover(dt, velocidade)
			else:
				_espera += dt
				face += sin(_espera * 2.2) * dt  # olha de um lado para o outro
				if _espera > _espera_max:
					_proximo_wp()
		elif estado == "investigar":
			if _caminho.size() > 0:
				_mover(dt, velocidade * 1.45)
			else:
				_inv_t += dt
				face += dt * 2.4 * (1.0 if _inv_t < 1.2 else -1.0)
				if _inv_t > 2.6:
					estado = "patrulha"
					_balao.visible = false
					_wi = maxi(0, _wi - 1)
					_proximo_wp()
		_atualizar_anim()
	_atualizar_cone()


func _mover(dt: float, vel: float) -> void:
	var d := _caminho[0] - position
	var dist := d.length()
	if dist < 3.0:
		_caminho.remove_at(0)
		return
	position += d / dist * minf(dist, vel * dt)
	_andando = true
	face = lerp_angle(face, d.angle(), minf(1.0, dt * 9.0))


func _atualizar_anim() -> void:
	var a := fposmod(face, TAU)
	var dir := "right"
	if a >= PI * 0.25 and a < PI * 0.75:
		dir = "down"
	elif a >= PI * 0.75 and a < PI * 1.25:
		dir = "left"
	elif a >= PI * 1.25 and a < PI * 1.75:
		dir = "up"
	_anim.play(("walk_" if _andando else "idle_") + dir)


func _atualizar_cone() -> void:
	var olho := position + Vector2(0, -14)
	var pts := PackedVector2Array([olho])
	var n := 20
	for i in n + 1:
		var ang := face - fov / 2.0 + fov * i / n
		pts.append(olho + Vector2.from_angle(ang) * casa.comprimento_raio(olho, ang, alcance))
	_cone.polygon = pts
	_cone_borda.points = pts
	var cor := Color(1.0, 0.91, 0.63)
	var alfa := 0.16
	if estado == "investigar":
		cor = Color(1.0, 0.66, 0.38)
		alfa = 0.24
	elif estado == "capturou":
		cor = Color(1.0, 0.2, 0.2)
		alfa = 0.3
	_cone.color = Color(cor.r, cor.g, cor.b, alfa)
	_cone_borda.default_color = Color(cor.r, cor.g, cor.b, 0.5)
