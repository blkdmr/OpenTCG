class_name GDSyncProvider
extends MultiplayerProvider

const CREATE_COOLDOWN_MS: int = 3000

@onready var _sync: Node = get_node("/root/GDSync")

var _local_test: bool = false
var _started: bool = false
var _connecting: bool = false
var _endpoint: Node
var _create_timer: Timer
var _pending_code: String = ""
var _admission_code: String = ""
var _last_create_ms: int = -CREATE_COOLDOWN_MS

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_create_timer = Timer.new()
	_create_timer.one_shot = true
	_create_timer.timeout.connect(_create_pending_room)
	add_child(_create_timer)

func _exit_tree() -> void:
	close()

## Loads the supplied SDK only when online mode requests a connection.
func connect_service() -> void:
	var key_store = load("res://addons/GD-Sync/Scripts/KeyStore.gd")
	if not _local_test and not key_store.has_keys():
		interrupted.emit.call_deferred("Online play is not configured in this build. Add the project's GD-Sync keys before connecting.")
		return
	_connecting = true
	if _sync.get_script() != null:
		await get_tree().process_frame
		if not _connecting:
			return
	_connecting = false
	ProjectSettings.set_setting("GD-Sync/protectedMode", true)
	_sync.set_script(load("res://addons/GD-Sync/MultiplayerClient.gd"))
	_sync._ready()
	_started = true
	_endpoint = preload("res://game/multiplayer/providers/gdsync_endpoint.gd").new()
	_endpoint.name = "OpenTCGProtocol"
	_sync.add_child(_endpoint)
	_endpoint.received.connect(_on_message)
	_sync.expose_func(_endpoint.receive)
	_sync.connected.connect(_on_connected)
	_sync.connection_failed.connect(_on_connection_failed)
	_sync.disconnected.connect(_on_disconnected)
	_sync.lobby_created.connect(_on_room_created)
	_sync.lobby_creation_failed.connect(_on_creation_failed)
	_sync.lobby_joined.connect(_on_room_joined)
	_sync.lobby_join_failed.connect(_on_join_failed)
	_sync.client_joined.connect(_on_member_changed)
	_sync.client_left.connect(_on_member_changed)
	_sync.host_changed.connect(_on_host_changed)
	_sync.kicked.connect(_on_kicked)
	if _local_test:
		_sync.start_local_multiplayer()
	else:
		_sync.start_multiplayer()

func create_room(code: String) -> void:
	_pending_code = code
	var remaining := CREATE_COOLDOWN_MS - (Time.get_ticks_msec() - _last_create_ms)
	if remaining > 0:
		_create_timer.start(remaining / 1000.0)
	else:
		_create_pending_room()

func _create_pending_room() -> void:
	_last_create_ms = Time.get_ticks_msec()
	_sync.lobby_create(_pending_code, "", false, 2)

func join_room(code: String) -> void:
	_sync.lobby_join(code)

func close_admission() -> void:
	_sync.lobby_close()

func send_message(recipient_id: int, data: PackedByteArray) -> bool:
	if not _started or not members.has(recipient_id) or not _sync.is_active() or data.is_empty() or data.size() > MatchProtocol.MAX_MESSAGE_BYTES:
		return false
	_sync.call_func_on(recipient_id, _endpoint.receive, data)
	return true

## Stops the SDK and restores the inert autoload after current callbacks return.
func close() -> void:
	_connecting = false
	_create_timer.stop()
	if not _started:
		return
	_started = false
	_sync.connected.disconnect(_on_connected)
	_sync.connection_failed.disconnect(_on_connection_failed)
	_sync.disconnected.disconnect(_on_disconnected)
	_sync.lobby_created.disconnect(_on_room_created)
	_sync.lobby_creation_failed.disconnect(_on_creation_failed)
	_sync.lobby_joined.disconnect(_on_room_joined)
	_sync.lobby_join_failed.disconnect(_on_join_failed)
	_sync.client_joined.disconnect(_on_member_changed)
	_sync.client_left.disconnect(_on_member_changed)
	_sync.host_changed.disconnect(_on_host_changed)
	_sync.kicked.disconnect(_on_kicked)
	_sync.hide_func(_endpoint.receive)
	_endpoint.received.disconnect(_on_message)
	_sync.stop_multiplayer()
	for child in _sync.get_children():
		child.process_mode = Node.PROCESS_MODE_DISABLED
		child.queue_free()
	_sync.set_script.call_deferred(null)
	_endpoint = null
	members.clear()
	room_code = ""
	_admission_code = ""
	local_id = -1
	host_id = -1

func _on_connected() -> void:
	local_id = _sync.get_client_id()
	connected.emit()

func _on_connection_failed(error: int) -> void:
	var enums = load("res://addons/GD-Sync/Scripts/Enums/Enums.gd")
	var reason := "The connection timed out. Check your connection and try again."
	if error == enums.CONNECTION_FAILED.INVALID_PUBLIC_KEY:
		reason = "The GD-Sync project keys were rejected. Check the online configuration."
	elif error == enums.CONNECTION_FAILED.LOCAL_PORT_ERROR:
		reason = "GD-Sync could not open a local network port."
	interrupted.emit(reason)

func _on_disconnected() -> void:
	interrupted.emit("The connection to GD-Sync was lost.")

func _on_room_created(code: String) -> void:
	room_created.emit(code)

func _on_creation_failed(_code: String, error: int) -> void:
	var enums = load("res://addons/GD-Sync/Scripts/Enums/Enums.gd")
	room_creation_failed.emit(error == enums.LOBBY_CREATION_ERROR.LOBBY_ALREADY_EXISTS, "The room could not be created. Try again shortly.")

func _on_room_joined(code: String) -> void:
	_admission_code = code
	_refresh_members()

func _on_join_failed(_code: String, error: int) -> void:
	var enums = load("res://addons/GD-Sync/Scripts/Enums/Enums.gd")
	var reason := "The room could not be joined. Check the code and try again."
	if error == enums.LOBBY_JOIN_ERROR.LOBBY_IS_CLOSED:
		reason = "The match has already started."
	elif error == enums.LOBBY_JOIN_ERROR.LOBBY_IS_FULL:
		reason = "The room already has two players."
	interrupted.emit(reason)

func _on_member_changed(_member_id: int) -> void:
	if not room_code.is_empty() or not _admission_code.is_empty():
		var admitted := not room_code.is_empty()
		_refresh_members()
		if admitted:
			members_changed.emit()

func _on_host_changed(_is_host: bool, _new_host_id: int) -> void:
	_on_member_changed(-1)

func _on_kicked(reason: String) -> void:
	interrupted.emit(reason if not reason.is_empty() else "You were removed from the room.")

func _refresh_members() -> void:
	local_id = _sync.get_client_id()
	host_id = _sync.get_host()
	members.assign(_sync.lobby_get_all_clients())
	# GD-Sync announces joining before it delivers the host and participant list.
	if not _admission_code.is_empty() and host_id >= 0 and members.has(local_id) and members.has(host_id):
		room_code = _admission_code
		_admission_code = ""
		room_joined.emit(room_code)

func _on_message(sender_id: int, data: PackedByteArray) -> void:
	if _started and members.has(sender_id) and sender_id != local_id:
		message_received.emit(sender_id, data)
