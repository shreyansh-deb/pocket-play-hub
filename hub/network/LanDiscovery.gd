class_name LanDiscovery
extends Node
## Lightweight UDP LAN discovery broadcaster & listener on port 45678.

signal rooms_updated(rooms: Array[Dictionary])

const DISCOVERY_PORT := 45678
const APP_TAG := "pocket_play_hub"
const BROADCAST_INTERVAL_SEC := 1.0
const ROOM_EXPIRY_MSEC := 4000

var _is_broadcasting: bool = false
var _is_listening: bool = false
var _broadcast_timer: float = 0.0
var _broadcast_payload: Dictionary = {}
var _udp_sender: PacketPeerUDP = null
var _udp_listener: PacketPeerUDP = null
var _discovered_rooms: Dictionary = {}


func _exit_tree() -> void:
	stop_all()


func start_broadcasting(room_info: Dictionary) -> void:
	_broadcast_payload = room_info.duplicate(true)
	_broadcast_payload["app"] = APP_TAG
	if _udp_sender == null:
		_udp_sender = PacketPeerUDP.new()
		_udp_sender.set_broadcast_enabled(true)
	_is_broadcasting = true
	_broadcast_timer = 0.0
	_send_broadcast_beacon()


func update_broadcast_info(room_info: Dictionary) -> void:
	_broadcast_payload = room_info.duplicate(true)
	_broadcast_payload["app"] = APP_TAG


func stop_broadcasting() -> void:
	_is_broadcasting = false
	if _udp_sender != null:
		_udp_sender.close()
		_udp_sender = null


func start_listening() -> Error:
	stop_listening()
	_discovered_rooms.clear()
	_udp_listener = PacketPeerUDP.new()
	var err := _udp_listener.bind(DISCOVERY_PORT, "*")
	if err != OK:
		_udp_listener.close()
		_udp_listener = null
		return err
	_is_listening = true
	rooms_updated.emit(get_rooms())
	return OK


func stop_listening() -> void:
	_is_listening = false
	if _udp_listener != null:
		_udp_listener.close()
		_udp_listener = null
	_discovered_rooms.clear()


func stop_all() -> void:
	stop_broadcasting()
	stop_listening()


func get_rooms() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for key in _discovered_rooms.keys():
		list.append((_discovered_rooms[key] as Dictionary).duplicate(true))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("room_name", "")) < str(b.get("room_name", ""))
	)
	return list


func _process(delta: float) -> void:
	if _is_broadcasting:
		_broadcast_timer += delta
		if _broadcast_timer >= BROADCAST_INTERVAL_SEC:
			_broadcast_timer = 0.0
			_send_broadcast_beacon()

	if _is_listening and _udp_listener != null:
		var changed := false
		while _udp_listener.get_available_packet_count() > 0:
			var raw := _udp_listener.get_packet()
			var sender_ip := _udp_listener.get_packet_ip()
			if _ingest_packet(raw, sender_ip):
				changed = true
		if _prune_expired_rooms():
			changed = true
		if changed:
			rooms_updated.emit(get_rooms())


func _send_broadcast_beacon() -> void:
	if _udp_sender == null:
		return
	var json_str := JSON.stringify(_broadcast_payload)
	var bytes := json_str.to_utf8_buffer()
	var targets := get_broadcast_targets()
	for target_ip in targets:
		_udp_sender.set_dest_address(target_ip, DISCOVERY_PORT)
		_udp_sender.put_packet(bytes)


func _ingest_packet(raw: PackedByteArray, sender_ip: String) -> bool:
	var txt := raw.get_string_from_utf8()
	var parsed = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return false
	var data: Dictionary = parsed
	if str(data.get("app", "")) != APP_TAG:
		return false

	var game_port := int(data.get("port", 7777))
	var key := "%s:%d" % [sender_ip, game_port]
	var room_entry := {
		"key": key,
		"ip": sender_ip,
		"port": game_port,
		"room_name": str(data.get("room_name", "LAN Room")),
		"host_name": str(data.get("host_name", "Host")),
		"game_id": str(data.get("game_id", "bluff")),
		"players": int(data.get("players", 1)),
		"max_players": int(data.get("max_players", 4)),
		"last_seen_msec": Time.get_ticks_msec(),
	}
	_discovered_rooms[key] = room_entry
	return true


func _prune_expired_rooms() -> bool:
	var now := Time.get_ticks_msec()
	var removed := false
	for key in _discovered_rooms.keys():
		var entry: Dictionary = _discovered_rooms[key]
		if now - int(entry.get("last_seen_msec", 0)) > ROOM_EXPIRY_MSEC:
			_discovered_rooms.erase(key)
			removed = true
	return removed


static func get_broadcast_targets() -> Array[String]:
	var targets: Array[String] = ["255.255.255.255"]
	for addr in IP.get_local_addresses():
		if _is_usable_ipv4(addr):
			var parts := addr.split(".")
			if parts.size() == 4:
				var bcast := "%s.%s.%s.255" % [parts[0], parts[1], parts[2]]
				if not targets.has(bcast):
					targets.append(bcast)
	return targets


static func get_primary_local_ipv4() -> String:
	var fallback := "127.0.0.1"
	for addr in IP.get_local_addresses():
		if _is_usable_ipv4(addr):
			if addr.begins_with("192.168.") or addr.begins_with("10.") or addr.begins_with("172."):
				return addr
			fallback = addr
	return fallback


static func _is_usable_ipv4(addr: String) -> bool:
	if addr.contains(":") or addr.begins_with("127.") or addr.begins_with("169.254."):
		return false
	var parts := addr.split(".")
	return parts.size() == 4
