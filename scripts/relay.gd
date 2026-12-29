extends Node
## Oyun bu bilgisayardaki küçük köprüye bağlanır, köprü de şifreli olarak odaya. Köprü odanın adını
## hiç kimseye sormadan doğrudan Cloudflare'in kapısına gider (yeni adlar internete geç yayılıyor,
## "yok" cevabı da bilgisayarda takılı kalıyor). O kapı kapalıysa adres açık DNS'ten sorulur.

## Bütün oda adresleri (*.trycloudflare.com) bu kapılara çıkar; hangi oda olduğu bağlanırken söylenir.
static var edges := ["104.16.230.132", "104.16.231.132"]

## Sırayla sorulanlar: [adres, sertifikadaki ad]. İlk ikisi doğrudan numarayla: modemin DNS'i
## bozuksa bu adların kendisini de bulamaz.
static var lookups := [["https://1.1.1.1/dns-query?type=A&name=", "cloudflare-dns.com"], ["https://8.8.8.8/resolve?type=A&name=", "dns.google"],
		["https://cloudflare-dns.com/dns-query?type=A&name=", ""], ["https://dns.google/resolve?type=A&name=", ""]]
static var trust: X509Certificate = null   # yalnız denemelerde

signal ready_at(address: String)      # oyunun bağlanacağı yer; boşsa bulunamadı

var host := ""
var ip := ""
var port := 443
var options := TLSOptions.client(trust)
var status := 0                       # odanın son cevabı (101 = girildi, 0 = cevap gelmedi)
var _server := TCPServer.new()
var _near: StreamPeerTCP              # oyun
var _tcp: StreamPeerTCP               # oda
var _far: StreamPeerTLS
var _head := PackedByteArray()        # el sıkışma isteği: içindeki ad düzeltilir
var _asked := false
var _up := PackedByteArray()
var _down := PackedByteArray()


## Adı sormadan doğrudan kapıya.
func start(the_host: String) -> void:
	host = the_host
	process_mode = Node.PROCESS_MODE_ALWAYS
	open(edges[0])


func find(the_host: String) -> void:
	host = the_host
	process_mode = Node.PROCESS_MODE_ALWAYS
	_look(0)


func _look(i: int) -> void:
	if i >= lookups.size():
		_last_door()
		return
	var ask := HTTPRequest.new()
	ask.timeout = 5.0
	if lookups[i][1] != "":
		ask.set_tls_options(TLSOptions.client(trust, lookups[i][1]))
	add_child(ask)
	ask.request_completed.connect(func(result: int, got: int, _headers: PackedStringArray, body: PackedByteArray):
		var text := body.get_string_from_utf8() if result == HTTPRequest.RESULT_SUCCESS and got == 200 else ""
		var found := first_address(text)
		ask.queue_free()
		if found == "" and no_such_name(text):
			_last_door()
			return
		if found == "":
			_look(i + 1)
		else:
			open(found))
	if ask.request(lookups[i][0] + host.uri_encode(), ["accept: application/dns-json"]) != OK:
		ask.queue_free()
		_look(i + 1)


func _last_door() -> void:
	if host.ends_with(".trycloudflare.com"):
		open(edges[1])
	else:
		ready_at.emit("")


static func first_address(text: String) -> String:
	var answer: Variant = JSON.parse_string(text) if text != "" else null
	if answer is Dictionary and answer.get("Answer") is Array:
		for line: Variant in answer["Answer"]:
			if line is Dictionary and int(line.get("type", 0)) == 1 and str(line.get("data", "")).is_valid_ip_address():
				return line["data"]
	return ""


static func no_such_name(text: String) -> bool:
	var answer: Variant = JSON.parse_string(text) if text != "" else null
	return answer is Dictionary and int(answer.get("Status", 0)) == 3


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
		status = 0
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
		if _far.connect_to_stream(_tcp, host, options) != OK:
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
	var came := _read(_far)
	if status == 0 and came.size() >= 12:
		status = came.slice(9, 12).get_string_from_ascii().to_int()
	_down.append_array(came)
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
