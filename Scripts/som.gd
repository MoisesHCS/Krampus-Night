class_name Som
extends RefCounted
## Sons e música. Tudo é "static": use de qualquer script, passando um nó (self):
##   Som.sfx(self, "pickup")     Som.musica(self, "casa")

const PASTA := "res://Assets/audio/"

static var ligado := true
static var _raiz: Node
static var _musica: AudioStreamPlayer
static var _musica_atual := ""
static var _cache := {}


static func _garantir(no: Node) -> bool:
	if is_instance_valid(_raiz):
		return true
	_raiz = Node.new()
	_raiz.name = "SomGlobal"
	_raiz.process_mode = Node.PROCESS_MODE_ALWAYS  # continua tocando com o jogo pausado
	no.get_tree().root.add_child.call_deferred(_raiz)
	_musica = null
	_musica_atual = ""
	return true


static func _carregar(nome: String) -> AudioStream:
	if not _cache.has(nome):
		var caminho := PASTA + nome + ".wav"
		_cache[nome] = load(caminho) if ResourceLoader.exists(caminho) else null
	return _cache[nome]


## Toca um efeito curto. "db" ajusta o volume (negativo = mais baixo).
static func sfx(no: Node, nome: String, db := 0.0) -> void:
	if not ligado:
		return
	_garantir(no)
	var fluxo := _carregar(nome)
	if fluxo == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = fluxo
	p.volume_db = db
	p.finished.connect(p.queue_free)
	_raiz.add_child.call_deferred(p)
	p.play.call_deferred()


## Troca a música ("vila" ou "casa"). Se já estiver tocando a mesma, não reinicia.
static func musica(no: Node, nome: String) -> void:
	_garantir(no)
	if _musica_atual == nome and is_instance_valid(_musica):
		return
	_musica_atual = nome
	var fluxo := _carregar("musica_" + ("village" if nome == "vila" else "house"))
	if fluxo == null:
		return
	if is_instance_valid(_musica):
		_musica.queue_free()
	_musica = AudioStreamPlayer.new()
	_musica.stream = fluxo
	_musica.volume_db = -9.0
	_musica.finished.connect(_musica.play)  # recomeça ao terminar (loop)
	_musica.autoplay = ligado
	_raiz.add_child.call_deferred(_musica)


static func parar_musica() -> void:
	_musica_atual = ""
	if is_instance_valid(_musica):
		_musica.queue_free()


## Baixa a música (menu de pausa, painéis).
static func abafar(ligar: bool) -> void:
	if is_instance_valid(_musica):
		create_tween_seguro(_musica, -22.0 if ligar else -9.0)


static func create_tween_seguro(p: AudioStreamPlayer, db: float) -> void:
	var tw := p.create_tween()
	tw.tween_property(p, "volume_db", db, 0.25)


static func alternar(no: Node) -> bool:
	ligado = not ligado
	_garantir(no)
	if is_instance_valid(_musica):
		if ligado:
			_musica.play()
		else:
			_musica.stop()
	return ligado
