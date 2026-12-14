class_name NetSession
extends Node

# Camada de rede do VERSUS. Fica pendurada em /root/NetSession (criada sob
# demanda por NetSession.get_inst(), sem precisar de autoload) e sobrevive às
# trocas de cena. Hoje usa ENet (IP + porta); para trocar por Steam/relay basta
# criar outro MultiplayerPeer em host()/join() — o resto do jogo só fala com
# send() / wait_message().
#
# Sincronia (lockstep): os dois PCs rodam a mesma simulação e trocam só AÇÕES.
#   - Antes de cada ação (dos dois lados, no mesmo ponto lógico) o aleatório
#     global é reiniciado com seed(semente da partida + nº da ação): moedas,
#     sorteios e embaralhamentos saem iguais nos dois PCs.
#   - Cada ação leva o retrato do tabuleiro de quem a fez (antes de agir) e o
#     hash dele. Quem recebe compara com o próprio; se divergiu, adota o retrato
#     (quem age é a autoridade da própria jogada).
#   - Coordenadas: cada PC vê as próprias peças embaixo, então o tabuleiro de um
#     é o do outro girado 180°. Na rede tudo vai no referencial do HOST.

signal connected()                 # os dois lados conectados e apresentados
signal disconnected(reason: String)
signal message_received(msg: Dictionary)

const NODE_NAME := "NetSession"
const DEFAULT_PORT: int = 24642
const PROTOCOL: int = 4          # 4: mouse do adversário (OppCursor)
const DISCOVERY_PORT: int = 24643     # anúncio de salas na rede local (UDP broadcast)
const ROOM_TIMEOUT_SEC: float = 3.5

var is_host: bool = false
var is_online: bool = false        # conectado e apresentado
var match_seed: int = 0
var action_count: int = 0
var coin_count: int = 0
var remote_name: String = ""
var rows: int = 8
var cols: int = 8

var _queue: Array = []
var _peer: MultiplayerPeer = null
var _closing: bool = false

# Salas na rede local: o host anuncia por broadcast; quem procura escuta.
var rooms: Dictionary = {}           # "ip:porta" -> {name, ip, port, ver, seen}
var _adv: PacketPeerUDP = null
var _adv_name: String = ""
var _adv_extra: Dictionary = {}     # modo, arena... (aparece na lista de salas)
var _adv_port: int = DEFAULT_PORT
var _adv_next_ms: int = 0
var _browse: PacketPeerUDP = null

static func get_inst() -> NetSession:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var n := tree.root.get_node_or_null(NODE_NAME)
	if n == null:
		n = NetSession.new()
		n.name = NODE_NAME
		tree.root.add_child(n)
	return n as NetSession

static func active() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return false
	var n = tree.root.get_node_or_null(NODE_NAME)
	return n != null and n.is_online

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

# ---------------------------------------------------------------- conexão

func host(port: int = DEFAULT_PORT) -> Error:
	close()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(port, 1)
	if err != OK:
		return err
	_peer = p
	multiplayer.multiplayer_peer = p
	is_host = true
	return OK

func join(address: String, port: int = DEFAULT_PORT) -> Error:
	close()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(address, port)
	if err != OK:
		return err
	_peer = p
	multiplayer.multiplayer_peer = p
	is_host = false
	return OK

func close(reason: String = "") -> void:
	stop_advertising()
	if _cursor_node != null and is_instance_valid(_cursor_node):
		_cursor_node.queue_free()
	_cursor_node = null
	var was_online := is_online
	is_online = false
	_queue.clear()
	action_count = 0
	if _peer != null:
		_closing = true
		_peer.close()
		multiplayer.multiplayer_peer = null
		_peer = null
		_closing = false
	if was_online and reason != "":
		disconnected.emit(reason)

func _on_peer_connected(_id: int) -> void:
	stop_advertising()   # sala cheia: some da lista
	if is_host:
		match_seed = randi()
		_send_raw({"t": "hello", "proto": PROTOCOL, "seed": match_seed, "ver": str(ProjectSettings.get_setting("application/config/version", ""))})

func _on_connected_to_server() -> void:
	pass   # espera o "hello" do host

# Os avisos abaixo chegam DE DENTRO do poll do ENet: fechar o peer ali derruba
# o jogo (segfault). Fecha no fim do quadro.
func _on_connection_failed() -> void:
	_deferred_close("Não foi possível conectar.", true)

func _on_peer_disconnected(_id: int) -> void:
	if not _closing:
		_deferred_close("O outro jogador saiu.")

func _on_server_disconnected() -> void:
	if not _closing:
		_deferred_close("O host encerrou a partida.")

func _deferred_close(reason: String, always_emit: bool = false) -> void:
	_closing = true
	var was_online := is_online
	is_online = false   # wait_message() já para de esperar
	(func():
		_closing = false
		is_online = was_online
		close()
		if was_online or always_emit:
			disconnected.emit(reason)).call_deferred()

# ---------------------------------------------------------------- mensagens

func send(msg: Dictionary) -> void:
	if not is_online:
		return
	_send_raw(msg)

func _send_raw(msg: Dictionary) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	_recv.rpc(var_to_bytes(msg))

@rpc("any_peer", "call_remote", "reliable")
func _recv(data: PackedByteArray) -> void:
	var v = bytes_to_var(data)
	if typeof(v) != TYPE_DICTIONARY:
		return
	var msg: Dictionary = v
	match String(msg.get("t", "")):
		"hello":
			if int(msg.get("proto", 0)) != PROTOCOL:
				_deferred_close("Versões diferentes do jogo.", true)
				return
			match_seed = int(msg["seed"])
			is_online = true
			_send_raw({"t": "hello_ok"})
			_ensure_cursor()
			connected.emit()
			return
		"hello_ok":
			is_online = true
			_ensure_cursor()
			connected.emit()
			return
		"bye":
			_deferred_close("O outro jogador saiu.")
			return
	_queue.append(msg)
	message_received.emit(msg)

# ---------------------------------------------------------------- mouse do outro
# Fora da fila de mensagens (o jogo nunca espera por isso) e sem garantia de
# entrega: se um pacote se perde, o próximo já traz a posição nova.

var _cursor_node: OppCursor = null

func _ensure_cursor() -> void:
	if _cursor_node == null or not is_instance_valid(_cursor_node):
		_cursor_node = OppCursor.new()
		add_child(_cursor_node)

func send_cursor(ctx: String, pos: Vector2, down: bool) -> void:
	if not is_online or multiplayer.multiplayer_peer == null:
		return
	_recv_cursor.rpc(ctx, pos, down)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _recv_cursor(ctx: String, pos: Vector2, down: bool) -> void:
	if _cursor_node != null and is_instance_valid(_cursor_node):
		_cursor_node.receive(ctx, pos, down)

func has_message() -> bool:
	return not _queue.is_empty()

func peek_message() -> Dictionary:
	return _queue[0] if not _queue.is_empty() else {}

func pop_message() -> Dictionary:
	return _queue.pop_front() if not _queue.is_empty() else {}

# Espera a próxima mensagem (devolve {} se a conexão cair no meio).
func wait_message() -> Dictionary:
	while _queue.is_empty():
		if not is_online:
			return {}
		await get_tree().process_frame
	return _queue.pop_front()

func leave() -> void:
	if is_online:
		_send_raw({"t": "bye"})
		await get_tree().create_timer(0.15).timeout
	close()

# ---------------------------------------------------------------- lockstep

func reset_actions() -> void:
	action_count = 0
	coin_count = 0

# Moedas do duelo: sequência própria (não depende de quantos randf() os
# efeitos visuais gastaram entre uma ação e outra). As moedas caem na mesma
# ordem lógica nos dois PCs.
func coin_flip() -> bool:
	var v: int = posmod(hash([match_seed, "coin", coin_count]), 2)
	coin_count += 1
	return v == 0

# Reinicia o aleatório global para a próxima ação. Os dois lados chamam no
# mesmo ponto lógico (quem age ao enviar, quem recebe antes de aplicar).
func seed_action() -> void:
	seed(hash([match_seed, action_count]))
	action_count += 1

# Semente para algo que não é uma ação (draft, baralhos), com uma chave.
func seed_key(key: String) -> void:
	seed(hash([match_seed, key]))

# Referencial da rede (o do host) <-> o meu. O giro de 180° é uma involução:
# a mesma conta vale nos dois sentidos.
func flip(p: Vector2i) -> Vector2i:
	if is_host or p.x < 0 or p.y < 0:
		return p
	return Vector2i(cols - 1 - p.x, rows - 1 - p.y)

func flip_col(c: int) -> int:
	if is_host or c < 0:
		return c
	return cols - 1 - c


# ---------------------------------------------------------------- salas (LAN)

static func default_room_name() -> String:
	return "Sala de " + VersusMatch.local_name()

func start_advertising(room_name: String, port: int = DEFAULT_PORT, extra: Dictionary = {}) -> void:
	stop_advertising()
	_adv_extra = extra
	_adv = PacketPeerUDP.new()
	_adv.set_broadcast_enabled(true)
	_adv.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	_adv_name = room_name
	_adv_port = port
	_adv_next_ms = 0

func stop_advertising() -> void:
	if _adv != null:
		_adv.close()
		_adv = null

func start_browsing() -> Error:
	stop_browsing()
	rooms.clear()
	_browse = PacketPeerUDP.new()
	var err := _browse.bind(DISCOVERY_PORT, "*")
	if err != OK:
		_browse = null
	return err

func stop_browsing() -> void:
	if _browse != null:
		_browse.close()
		_browse = null
	rooms.clear()

func room_list() -> Array:
	var out: Array = rooms.values()
	out.sort_custom(func(a, b): return String(a["name"]) < String(b["name"]))
	return out

func _process(_delta: float) -> void:
	if _adv != null:
		if Time.get_ticks_msec() >= _adv_next_ms:
			_adv_next_ms = Time.get_ticks_msec() + 800
			var pkt := {"domina": PROTOCOL, "name": _adv_name, "port": _adv_port,
				"ver": str(ProjectSettings.get_setting("application/config/version", ""))}
			_adv.put_packet(JSON.stringify(pkt).to_utf8_buffer())
	if _browse != null:
		while _browse.get_available_packet_count() > 0:
			var data := _browse.get_packet()
			var ip := _browse.get_packet_ip()
			var v = JSON.parse_string(data.get_string_from_utf8())
			if typeof(v) != TYPE_DICTIONARY or int(v.get("domina", 0)) != PROTOCOL:
				continue
			var port: int = int(v.get("port", DEFAULT_PORT))
			rooms["%s:%d" % [ip, port]] = {"name": String(v.get("name", "Sala")), "ip": ip, "port": port,
				"ver": String(v.get("ver", "")), "seen": Time.get_ticks_msec()}
		var now := Time.get_ticks_msec()
		for k in rooms.keys():
			if now - int(rooms[k]["seen"]) > ROOM_TIMEOUT_SEC * 1000.0:
				rooms.erase(k)
