extends Node
## Arkadaşın internet sağlayıcısı oda adresini bulamazsa: adres Cloudflare'in açık DNS'inden sorulur,
## oyun bu bilgisayardaki küçük köprüye bağlanır, köprü de şifreli olarak odaya.

const LOOKUPS := ["https://cloudflare-dns.com/dns-query?type=A&name=", "https://dns.google/resolve?type=A&name=", "https://1.1.1.1/dns-query?type=A&name="]

signal ready_at(address: String)      # oyunun bağlanacağı yer; boşsa bulunamadı

var host := ""
var ip := ""
var port := 443
var options: TLSOptions = null
var _server := TCPServer.new()
var _near: StreamPeerTCP              # oyun
var _tcp: StreamPeerTCP               # oda
var _far: StreamPeerTLS
var _head := PackedByteArray()        # el sıkışma isteği: içindeki ad düzeltilir
var _asked := false
var _up := PackedByteArray()
var _down := PackedByteArray()


func find(the_host: String) -> void:
	host = the_host
	process_mode = Node.PROCESS_MODE_ALWAYS
	_look(0)


func _look(i: int) -> void:
	if i >= LOOKUPS.size():
		ready_at.emit("")
		return
	var ask := HTTPRequest.new()
	ask.timeout = 6.0
	add_child(ask)
	ask.request_completed.connect(func(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray):
		var found := first_address(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and status == 200 else ""
		ask.queue_free()
		if found == "":
			_look(i + 1)
		else:
			open(found))
	if ask.request(LOOKUPS[i] + host.uri_encode(), ["accept: application/dns-json"]) != OK:
		ask.queue_free()
		_look(i + 1)


static func first_address(text: String) -> String:
	var answer: Variant = JSON.parse_string(text)
	if answer is Dictionary and answer.get("Answer") is Array:
		for line: Variant in answer["Answer"]:
			if line is Dictionary and int(line.get("type", 0)) == 1 and str(line.get("data", "")).is_valid_ip_address():
				return line["data"]
	return ""


func open(the_ip: String) -> void:
	ip = the_ip
	if _server.listen(0, "127.0.0.1") != OK:
		ready_at.emit("")
		return
	ready_at.emit("ws://127.0.0.1:%d" % _server.get_local_port())


func _process(_delta: float) -> void:
	if _server.is_connection_available():      # her denemede baştan
		_close()
		_near = _server.take_connection()
		_near.set_no_delay(true)
		_tcp = StreamPeerTCP.new()
		_tcp.connect_to_host(ip, port)
	if _near == null:
		return
	_near.poll()
	_tcp.poll()
	if _near.get_status() != StreamPeerTCP.STATUS_CONNECTED or _tcp.get_status() == StreamPeerTCP.STATUS_ERROR:
		_close()
		return
	if _tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return
	if _far == null:
		_tcp.set_no_delay(true)
		_far = StreamPeerTLS.new()
		if _far.connect_to_stream(_tcp, host, options if options != null else TLSOptions.client()) != OK:
			_close()
			return
	_far.poll()
	if _far.get_status() == StreamPeerTLS.STATUS_HANDSHAKING:
		return
	if _far.get_status() != StreamPeerTLS.STATUS_CONNECTED:
		_close()
		return
	_up.append_array(_read(_near))
	if not _asked:
		_head.append_array(_up)
		_up = PackedByteArray()
		var text := _head.get_string_from_ascii()
		if not text.contains("\r\n\r\n"):
			return
		var line := RegEx.create_from_string("(?i)\\r\\nHost:[^\\r]*")
		_up = line.sub(text, "\r\nHost: " + host).to_ascii_buffer()
		_asked = true
	_down.append_array(_read(_far))
	_up = _write(_far, _up)
	_down = _write(_near, _down)


func _read(from: StreamPeer) -> PackedByteArray:
	var n := from.get_available_bytes()
	if n <= 0:
		return PackedByteArray()
	var got: Array = from.get_partial_data(n)
	return got[1] if got[0] == OK else PackedByteArray()


func _write(to: StreamPeer, bytes: PackedByteArray) -> PackedByteArray:
	while not bytes.is_empty():
		var sent: Array = to.put_partial_data(bytes)
		if sent[0] != OK or sent[1] <= 0:
			break
		bytes = bytes.slice(sent[1])
	return bytes


func _close() -> void:
	if _far != null:
		_far.disconnect_from_stream()
	if _tcp != null:
		_tcp.disconnect_from_host()
	if _near != null:
		_near.disconnect_from_host()
	_far = null
	_tcp = null
	_near = null
	_asked = false
	_head = PackedByteArray()
	_up = PackedByteArray()
	_down = PackedByteArray()


func _exit_tree() -> void:
	_close()
	_server.stop()
