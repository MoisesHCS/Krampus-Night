extends CharacterBody2D

@export var velocidade: float = 120.0
@onready var animacao: AnimatedSprite2D = $AnimatedSprite2D

# Guarda a última direção para saber qual idle tocar ao parar
var ultima_direcao: String = "south"

func _physics_process(_delta: float) -> void:
	var direcao := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	
	velocity = direcao * velocidade
	move_and_slide()
	
	atualizar_animacao(direcao)

func atualizar_animacao(direcao: Vector2) -> void:
	if direcao == Vector2.ZERO:
		animacao.play("idle_" + ultima_direcao)
		return
	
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
