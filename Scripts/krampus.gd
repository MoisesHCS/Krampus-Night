extends CharacterBody2D

@export var velocidade: float = 120.0
@export var velocidade_furtiva: float = 55.0   # segurando Shift
@onready var animacao: AnimatedSprite2D = $AnimatedSprite2D

var ultima_direcao: String = "south"
var travado := false       # true = não anda (transições, esconderijo)
var escondido := false
var andando := false
var barulhento := false    # andando sem Shift (faz barulho em tábuas/vidros)
var _passo_t := 0.0


func _ready() -> void:
	Jogo.garantir_acoes()
	animacao.self_modulate = Color(0.86, 0.87, 0.95)


func _physics_process(_delta: float) -> void:
	var direcao := Vector2.ZERO
	if not travado:
		direcao = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	var furtivo := Input.is_action_pressed("furtivo")
	velocity = direcao * (velocidade_furtiva if furtivo else velocidade)
	move_and_slide()

	andando = direcao != Vector2.ZERO
	barulhento = andando and not furtivo

	# som dos passos
	_passo_t -= _delta
	if andando and not escondido and _passo_t <= 0.0:
		Som.sfx(self, "step", -14.0 if furtivo else -5.0)
		_passo_t = 0.55 if furtivo else 0.3
	if not escondido:
		atualizar_animacao(direcao, furtivo)


func atualizar_animacao(direcao: Vector2, furtivo: bool) -> void:
	if direcao == Vector2.ZERO:
		animacao.speed_scale = 1.0
		animacao.play("idle_" + ultima_direcao)
		return

	animacao.speed_scale = 0.55 if furtivo else 1.0
	if abs(direcao.x) > abs(direcao.y):
		if direcao.x > 0:
			ultima_direcao = "east"
			animacao.play("walk_right")
		else:
			ultima_direcao = "west"
			animacao.play("walk_left")
	else:
		if direcao.y > 0:
			ultima_direcao = "south"
			animacao.play("walk_down")
		else:
			ultima_direcao = "north"
			animacao.play("walk_up")


func esconder(ligado: bool, pos: Vector2 = Vector2.ZERO) -> void:
	escondido = ligado
	travado = ligado
	animacao.modulate.a = 0.45 if ligado else 1.0
	$CollisionShape2D.set_deferred("disabled", ligado)
	if ligado:
		global_position = pos
		animacao.play("idle_" + ultima_direcao)
