class_name Cao
extends Node2D
## Cão que dorme, acorda com barulho perto, late (chama os moradores) e vigia.

var casa: Node
var nome := "O cachorro"
var estado := "dormindo"   # dormindo | acordando | guarda

var _t := 0.0
var _latidos := 0
var _prox_latido := 0.0
var _caminho := PackedVector2Array()
var _origem := Vector2.ZERO

var _anim: AnimatedSprite2D
var _balao: Sprite2D


func iniciar(c: Node, pos: Vector2) -> void:
	casa = c
	position = pos
	_origem = pos

	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	for d in ["down", "up", "left", "right"]:
		frames.add_animation("walk_" + d)
		frames.set_animation_speed("walk_" + d, 6.0)
		frames.set_animation_loop("walk_" + d, true)
		for f in 2:
			frames.add_frame("walk_" + d, Jogo.textura("dog_%s_%d" % [d, f]))
	frames.add_animation("dormir")
	frames.add_frame("dormir", Jogo.textura("dog_sleep"))
	_anim = AnimatedSprite2D.new()
	_anim.sprite_frames = frames
	_anim.offset = Vector2(0, -0.4 * Jogo.textura("dog_sleep").get_height())
	add_child(_anim)
	_anim.play("dormir")

	_balao = Jogo.sprite("zzz", Vector2(0, -24))
	_balao.z_index = 60
	add_child(_balao)


func acordar() -> void:
	if estado != "dormindo":
		return
	estado = "acordando"
	_t = 0.0
	_balao.texture = Jogo.textura("exclaim")
	_balao.modulate.a = 1.0


func _process(dt: float) -> void:
	if casa.congelado:
		_anim.pause()
		return
	var k: CharacterBody2D = casa.jogador
	match estado:
		"dormindo":
			_balao.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.004)
			if k.barulhento and not k.escondido and position.distance_to(k.global_position) < 110.0:
				acordar()
		"acordando":
			_t += dt
			if _t > 0.7:
				estado = "guarda"
				_t = 0.0
				_latidos = 0
				_prox_latido = 0.2
		"guarda":
			_t += dt
			if _t > _prox_latido and _latidos < 3:
				_latidos += 1
				_prox_latido = _t + 1.4
				Som.sfx(self, "bark")
				casa.ouvir_ruido(position, 300.0)
			_vigiar(dt)
			if not k.escondido and position.distance_to(k.global_position) < 44.0 \
					and casa.linha_livre(position + Vector2(0, -8), k.global_position + Vector2(0, -8)):
				casa.pego_por(self)
			if _t > 11.0:  # cansou e voltou a dormir
				estado = "dormindo"
				_caminho = PackedVector2Array()
				_balao.texture = Jogo.textura("zzz")
				_anim.play("dormir")


func _vigiar(dt: float) -> void:
	if _caminho.is_empty():
		var a := randf() * TAU
		var r := 40.0 + randf() * 60.0
		var alvo := _origem + Vector2.from_angle(a) * r
		alvo.x = clampf(alvo.x, 50.0, 910.0)
		alvo.y = clampf(alvo.y, 100.0, 470.0)
		_caminho = casa.achar_caminho(position, alvo)
		return
	var d := _caminho[0] - position
	var dist := d.length()
	if dist < 3.0:
		_caminho.remove_at(0)
		return
	position += d / dist * minf(dist, 64.0 * dt)
	var dir := "down"
	if absf(d.x) > absf(d.y):
		dir = "right" if d.x > 0.0 else "left"
	else:
		dir = "down" if d.y > 0.0 else "up"
	_anim.play("walk_" + dir)
