extends CharacterBody2D

@export var velocidade: float = 120.0
@onready var animacao: AnimatedSprite2D = $AnimatedSprite2D

func _physics_process(_delta: float) -> void:
	# Lê as 4 direções e já normaliza a velocidade na diagonal
	var direcao := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	
	velocity = direcao * velocidade
	move_and_slide()
	
	atualizar_animacao(direcao)

func atualizar_animacao(direcao: Vector2) -> void:
	# Se não estiver apertando nenhuma tecla, para no primeiro quadro
	if direcao == Vector2.ZERO:
		animacao.stop()
		return
	
	# Prioriza esquerda/direita quando andar na diagonal, ou cima/baixo
	if abs(direcao.x) > abs(direcao.y):
		if direcao.x > 0:
			animacao.play("walk_right")
		else:
			animacao.play("walk_left")
	else:
		if direcao.y > 0:
			animacao.play("walk_down")
		else:
			animacao.play("walk_up")
