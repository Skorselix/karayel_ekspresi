extends Node
## Arkadaşlarla oynama (2–6 kişi). Asıl oyun oda sahibinin bilgisayarında döner; katılanlar
## kendi karakterini yürütür, tuşlarını gönderir, trenin ve yolcuların durumunu alır.
##
## İnternetten bağlantı Cloudflare "Quick Tunnel" ile kurulur: hesap ve ücret gerekmez.
## Oda sahibinin bilgisayarında "cloudflared" programı bulunmalıdır.

const VERSION := 23               # herkes aynı sürümü kullanmalı
const PORT := 7777
const MAX_PLAYERS := 6
const TICK := 0.05                # konumlar saniyede 20 kez
const SLOW := 0.1                 # değişen her şey saniyede 10 kez
const TUNNEL := ".trycloudflare.com"
const SECOND := ".lhr.life"       # ikinci yol: localhost.run (bilgisayardaki hazır ssh ile, kurulum ve hesap istemez)
const SECOND_AFTER := 10.0        # Cloudflare bu kadar sn'de hazır olmazsa ikinci yol kullanılır
const SHOW_AFTER := 30.0          # ikisi de hazır değilse Cloudflare kodu yine de gösterilir; ondan sonra kod değişmez
const JOIN_TIME := 45.0           # odaya girmeyi kaç sn dener
const WAIT_TIME := 1200.0         # Cloudflare odayı daha tanımıyorsa kaç sn beklenir (yeni adresler dakikalarca gecikebiliyor)
const TRY_TIME := 12.0            # bir deneme en çok kaç sn
const Relay = preload("res://scripts/relay.gd")

signal changed                    # oda ekranı yenilensin (kod geldi, biri katıldı...)
signal joined                     # odaya girildi
signal lost(reason: String)       # bağlantı koptu
signal trying(text: String)       # bağlanma ekranındaki yazı

var main
var active := false
var hosting := false
var nick := "Makinist"
var code := ""                    # arkadaşlara verilecek kod
var tunnel_state := ""            # "", "bekliyor", "baglaniyor" (kod var, hat daha açılmadı), "soruluyor" (hat açık, tanınıyor mu bakılıyor), "yayiliyor" (daha tanınmıyor, kod gösterildi), "hazir", "yok" (cloudflared kurulu değil), "hata"
var friends := {}                 # ağ numarası -> ad

var _port := PORT
var _pid := -1
var _log := ""
var _wait := 0.0
var _tick := 0.0
var _slow := 0.0
var _taps := 0
var _known := {}                  # arkadaş -> {parça adı: son gönderilenin özeti}
var _ids := {}                    # yolcu düğümü -> numara
var _people := {}                 # numara -> yolcu
var _next := 1
var _heard := {}                  # tek seferlik sesler: ad -> çalarken kaldığı yer
var _join_time := 0.0             # vazgeçmeye kalan süre
var _try_left := 0.0
var _tries := 0
var _address := ""                # wss://... ya da ws://ip:kapı
var _why := ""                    # son denemenin sebebi: "", "ad" (adres bulunamadı), "kapali", "engel", "modem" (modem oda yerine kendi adresini veriyor)
var _relay: Node
var _probing := false
var _since := 0.0                 # odanın tanınması kaç sn'dir bekleniyor (0 = beklenmiyor)
var _asking := false
var _age := 0.0                   # oda kurulalı kaç sn oldu
var _ssh := {}                    # ikinci yolun programı
var _ssh_text := ""
var _ssh_host := ""
var _ssh_ok := false              # kendimize bu yoldan bağlanabildik
var _ssh_test: WebSocketPeer
var _ssh_since := 0.0
var _silent := 0
var _found := ""                  # Cloudflare'in verdiği kod (gösterilmeden önce)
var _through := ""                # köprünün adresi
var _http2 := false               # hat ikinci yoldan (TCP) deneniyor


func _ready() -> void:
	var api := multiplayer as SceneMultiplayer
	api.server_relay = false
	api.peer_packet.connect(_on_packet)
	multiplayer.peer_disconnected.connect(_on_left)
	multiplayer.connected_to_server.connect(func(): _join_time = maxf(_join_time, 15.0); _try_left = 0.0; send(1, "hello", [VERSION, nick]))
	multiplayer.connection_failed.connect(_missed)
	multiplayer.server_disconnected.connect(func(): _drop("Oda kapandı ya da bağlantı koptu."))


func _peer() -> WebSocketMultiplayerPeer:
	var peer := WebSocketMultiplayerPeer.new()
	peer.inbound_buffer_size = 1 << 20
	peer.outbound_buffer_size = 1 << 20
	peer.max_queued_packets = 4096
	peer.handshake_timeout = 10.0      # 3 sn yavaş internette yetmiyor
	return peer


# ---------------------------------------------------------------- oda kurma

## use_tunnel false ise yalnız aynı ağdakiler (ya da test) bağlanır.
func host(the_nick: String, use_tunnel: bool = true, port: int = PORT) -> String:
	leave()
	nick = _clean(the_nick)
	var peer := _peer()
	var error := peer.create_server(port)
	if error != OK:
		return "Oda kurulamadı: %d numaralı kapı dolu. Oyun iki kez mi açık?" % port
	multiplayer.multiplayer_peer = peer
	active = true
	hosting = true
	main.screens.live = true
	_port = port
	if use_tunnel:
		_age = 0.0
		_open_tunnel(port)
		_open_second(port)
	return ""


## Bu bilgisayarın ev ağındaki adresi (aynı Wi-Fi'dakiler için).
static func local_address() -> String:
	for address: String in IP.get_local_addresses():
		if address.begins_with("192.168.") or address.begins_with("10."):
			return address
	for address: String in IP.get_local_addresses():
		if address.begins_with("172.") and int(address.get_slice(".", 1)) in range(16, 32):
			return address
	return ""


static func find_cloudflared() -> String:
	var windows := OS.get_name() == "Windows"
	var file := "cloudflared.exe" if windows else "cloudflared"
	var home := OS.get_environment("USERPROFILE" if windows else "HOME")
	var places := [ProjectSettings.globalize_path("res://"), OS.get_executable_path().get_base_dir(), home + "/Downloads",
			"/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "C:/Program Files (x86)/cloudflared", "C:/Program Files/cloudflared"]
	places.append_array(OS.get_environment("PATH").split(";" if windows else ":"))
	for place: String in places:
		if place != "" and FileAccess.file_exists(place.path_join(file)):
			return place.path_join(file)
	return ""


## http2: UDP kapalı internetlerde hat böyle açılır.
func _open_tunnel(port: int, http2: bool = false) -> void:
	_http2 = http2
	var program := find_cloudflared()
	if program == "":
		tunnel_state = "yok"
		return
	_log = ProjectSettings.globalize_path("user://tunel.log")
	if FileAccess.file_exists("user://tunel.log"):
		DirAccess.remove_absolute(_log)
	# Oyun editörden durdurulunca kapanmadan kalmış eski tünelimiz varsa kapat (yalnız bizim komutumuz)
	if OS.get_name() != "Windows":
		OS.execute("pkill", ["-f", "cloudflared tunnel --no-autoupdate --url http://127.0.0.1:%d" % port])
	var words: Array = ["tunnel", "--no-autoupdate", "--url", "http://127.0.0.1:%d" % port, "--logfile", _log]
	if http2:
		words.append_array(["--protocol", "http2"])
	_pid = OS.create_process(program, words)
	tunnel_state = "bekliyor" if _pid > 0 else "hata"
	_wait = 0.0


## cloudflared adresini günlüğüne yazar; oradan okunur.
func _watch_tunnel(delta: float) -> void:
	if not hosting or tunnel_state == "":
		return
	_age += delta
	_watch_second(delta)
	if _ssh_ok and not tunnel_state in ["hazir", "yayiliyor"] and (_age >= SECOND_AFTER or tunnel_state in ["yok", "hata"]):
		if _pid > 0:
			OS.kill(_pid)
		_pid = -1
		code = _ssh_host
		tunnel_state = "hazir"
		changed.emit()
		return
	if code.ends_with(SECOND):
		if _ssh.is_empty() or not OS.is_process_running(_ssh["pid"]):
			_close_second()
			code = ""
			tunnel_state = "hata"
			changed.emit()
		return
	if tunnel_state in ["hazir", "yayiliyor"]:      # kod verildi, öteki yol artık gereksiz
		_close_second()
	elif tunnel_state == "soruluyor" and (_age >= SHOW_AFTER or not trying_second()):
		code = _found
		tunnel_state = "yayiliyor"
		changed.emit()
	if tunnel_state in ["soruluyor", "yayiliyor"]:
		_watch_spread(delta)
		return
	if not tunnel_state in ["bekliyor", "baglaniyor"]:
		return
	var before := int(_wait * 2.0)
	_wait += delta
	if int(_wait * 2.0) == before:
		return
	var file := FileAccess.open("user://tunel.log", FileAccess.READ)
	if file != null:
		var text := file.get_as_text()
		var found := find_code(text)
		if found != "" and is_open(text):      # kod ancak hat açılınca işe yarar
			_found = found
			tunnel_state = "soruluyor"
			_wait = 0.0
			_silent = 0
			_asking = false
			_ask_edge()
			changed.emit()
			return
		if found != "" and tunnel_state == "bekliyor":
			tunnel_state = "baglaniyor"
			changed.emit()
	var dead := not OS.is_process_running(_pid)
	if not _http2 and (dead or _wait > 20.0):      # ilk yol açılmadı: ikinci yoldan yeni kod alınır
		if not dead:
			OS.kill(_pid)
		_open_tunnel(_port, true)
		changed.emit()
	elif dead or _wait > 45.0:
		if not dead:
			OS.kill(_pid)
		_pid = -1
		tunnel_state = "hata"
		changed.emit()


func _watch_spread(delta: float) -> void:
	_wait += delta
	if _asking or _wait < 4.0:
		return
	_wait = 0.0
	if not OS.is_process_running(_pid):
		_pid = -1
		code = ""
		tunnel_state = "hata"
		changed.emit()
		return
	_ask_edge()


## Cloudflare'in kapısı odamızı tanıyor mu? 530: daha tanımıyor.
func _ask_edge() -> void:
	_asking = true
	var mine := _found
	var ask := HTTPRequest.new()
	ask.timeout = 6.0
	ask.process_mode = Node.PROCESS_MODE_ALWAYS
	ask.set_tls_options(TLSOptions.client(Relay.trust, mine + TUNNEL))
	add_child(ask)
	ask.request_completed.connect(func(result: int, status: int, _headers: PackedStringArray, _body: PackedByteArray):
		ask.queue_free()
		if not tunnel_state in ["soruluyor", "yayiliyor"] or _found != mine:
			return
		_asking = false
		_silent += int(result != HTTPRequest.RESULT_SUCCESS)
		if (result == HTTPRequest.RESULT_SUCCESS and status != 530) or _silent >= 3:      # kapıya sorulamıyorsa bekletme
			code = _found
			tunnel_state = "hazir"
			changed.emit())
	if ask.request("https://%s/" % Relay.edges[0], ["Host: " + mine + TUNNEL]) != OK:
		ask.queue_free()
		_asking = false
		_silent += 1


static func find_ssh() -> String:
	for place: String in ["C:/Windows/System32/OpenSSH/ssh.exe"] if OS.get_name() == "Windows" else ["/usr/bin/ssh", "/usr/local/bin/ssh", "/opt/homebrew/bin/ssh"]:
		if FileAccess.file_exists(place):
			return place
	return ""


static var ssh_program := find_ssh()


func _open_second(port: int) -> void:
	_close_second()
	if ssh_program == "":
		return
	var known := ProjectSettings.globalize_path("user://bilinenler")
	_ssh = OS.execute_with_pipe(ssh_program, ["-F", "none", "-T", "-o", "StrictHostKeyChecking=accept-new", "-o", "UserKnownHostsFile=\"%s\"" % known,
			"-o", "ExitOnForwardFailure=yes", "-o", "ConnectTimeout=15", "-o", "ServerAliveInterval=30", "-R", "80:127.0.0.1:%d" % port, "nokey@localhost.run"], false)
	_ssh_since = 0.0


func trying_second() -> bool:
	return not _ssh.is_empty()


func _close_second() -> void:
	if _ssh_test != null:
		_ssh_test.close()
	if not _ssh.is_empty():
		OS.kill(_ssh["pid"])
	_ssh = {}
	_ssh_test = null
	_ssh_text = ""
	_ssh_host = ""
	_ssh_ok = false


## Adresi programın yazdıklarından okur, sonra o adresten kendi odamıza bağlanıp dener.
func _watch_second(delta: float) -> void:
	if _ssh.is_empty():
		return
	var came: PackedByteArray = _ssh["stdio"].get_buffer(4096)
	_ssh["stderr"].get_buffer(4096)
	if _ssh_ok:
		return
	_ssh_text += came.get_string_from_utf8()
	if _ssh_host == "":
		var hit := RegEx.create_from_string("([a-z0-9-]+\\.lhr\\.life)\\b").search(_ssh_text)
		if hit != null:
			_ssh_host = hit.get_string(1)
		elif _age > 40.0 or not OS.is_process_running(_ssh["pid"]):
			_close_second()
			changed.emit()
		return
	if _age > 60.0:
		_close_second()
		changed.emit()
		return
	_ssh_since += delta
	if _ssh_test == null:
		_ssh_test = WebSocketPeer.new()
		_ssh_test.handshake_headers = ["X-Deneme: 1"]
		_ssh_since = 0.0
		if _ssh_test.connect_to_url("wss://" + _ssh_host, TLSOptions.client(Relay.trust)) != OK:
			_close_second()
			changed.emit()
			return
	_ssh_test.poll()
	match _ssh_test.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			_ssh_ok = true
			_ssh_test.close()
			_ssh_test.poll()
			_ssh_test = null
		WebSocketPeer.STATE_CLOSED:
			if _ssh_since > 3.0:      # olmadı, yeniden
				_ssh_test = null


## cloudflared hattı gerçekten açtı mı?
static func is_open(text: String) -> bool:
	return text.contains("Registered tunnel connection") or (text.contains("Connection") and text.contains("registered connIndex"))


static func find_code(text: String) -> String:
	var pattern := RegEx.create_from_string("https://([a-z0-9-]+)\\.trycloudflare\\.com")
	for hit in pattern.search_all(text):
		if hit.get_string(1) != "api":
			return hit.get_string(1)
	return ""


# ---------------------------------------------------------------- odaya katılma

## where: oda kodu, tam adres ya da ev ağındaki IP.
static func address_of(where: String) -> String:
	var text := where.strip_edges().replace("İ", "i").replace("I", "i").replace("ı", "i").to_lower()      # Türkçe klavye
	var second := RegEx.create_from_string("([a-z0-9-]+\\.lhr\\.life)\\b").search(text)
	if second != null:
		return "wss://" + second.get_string(1)
	var inside := find_code(text)      # mesajın tamamını yapıştırmış olabilir
	if inside != "":
		return "wss://" + inside + TUNNEL
	text = text.trim_prefix("https://").trim_prefix("wss://").trim_prefix("ws://").trim_prefix("http://").trim_suffix("/")
	for mark: String in ["\"", "'", "“", "”", "\n", "\r", "\t"]:
		text = text.replace(mark, " ")
	text = text.replace("–", "-").replace("—", "-").replace("_", "-").strip_edges()
	text = text.replace(" ", "") if text.contains("-") else "-".join(text.split(" ", false))
	if text == "":
		return ""
	if text.ends_with(TUNNEL):
		return "wss://" + text
	var ip := text.get_slice(":", 0)
	if ip.is_valid_ip_address() or ip == "localhost":
		return "ws://" + (text if text.contains(":") else "%s:%d" % [text, PORT])
	return "wss://" + text + TUNNEL


func join(where: String, the_nick: String) -> String:
	leave()
	nick = _clean(the_nick)
	var address := address_of(where)
	if address == "":
		return "Önce oda kodunu yaz."
	_address = address
	_why = ""
	_through = ""
	_probing = false
	_tries = 0
	_since = 0.0
	active = true
	hosting = false
	if address.ends_with(TUNNEL):
		_bridge().start(address.trim_prefix("wss://"))
	if not _attempt():
		leave()
		return "Kod geçersiz görünüyor."
	_join_time = JOIN_TIME if address.begins_with("wss://") else 20.0
	main.screens.live = true
	return ""


func _attempt() -> bool:
	var peer := _peer()
	var where := _through if _through != "" else _address
	if peer.create_client(where, TLSOptions.client(Relay.trust) if where.begins_with("wss://") else null) != OK:
		return false
	multiplayer.multiplayer_peer = peer
	_probing = false
	_tries += 1
	_try_left = TRY_TIME
	if _tries > 1:
		trying.emit("Odaya bağlanılıyor... (%d. deneme)\n%s" % [_tries, {"ad": "Adres internette aranıyor, yeni kodlarda yarım dakika sürebilir.", "kapali": _waiting_text(), "engel": "Bağlantı yarıda kesiliyor, başka yol deneniyor.", "modem": "Modemin oda adresini yanlış veriyor, başka yoldan giriliyor."}.get(_why, "")])
	return true


## Deneme tutmadı: sebebine bakılır, süre varsa yeniden denenir.
func _missed() -> void:
	if not active or hosting or _join_time <= 0.0 or _probing:
		return
	_probing = true
	_try_left = 0.0
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if not _address.begins_with("wss://"):
		_drop(_reason())
		return
	var mine := _address
	if _through != "" and _relay != null:       # köprüden denendi: sebebi köprü bilir
		_why = verdict(HTTPRequest.RESULT_SUCCESS, _relay.status) if _relay.status > 0 else "engel"
		if _why == "kapali":
			_wait_for_room()
			_again()
		else:                                    # bir de doğrudan
			_forget_relay()
			_again()
		return
	var ask := HTTPRequest.new()
	ask.timeout = 8.0
	ask.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ask)
	ask.request_completed.connect(func(result: int, status: int, _headers: PackedStringArray, _body: PackedByteArray):
		ask.queue_free()
		if not active or hosting or _address != mine:
			return
		_why = verdict(result, status)
		if _why == "engel" and at_home(IP.resolve_hostname(mine.trim_prefix("wss://"))):
			_why = "modem"
		if _why == "kapali":
			_wait_for_room()
		elif _relay == null:      # sağlayıcının DNS'i bilmiyor ya da yanlış biliyor: açık DNS'ten sor
			trying.emit("Odaya bağlanılıyor...\nAdres başka yoldan aranıyor.")
			_bridge().ready_at.connect(func(_address): _again())
			_relay.find(mine.trim_prefix("wss://"))
			return
		_again())
	if ask.request("https://" + mine.trim_prefix("wss://")) != OK:
		ask.queue_free()
		_again()


static func verdict(result: int, status: int) -> String:
	if result == HTTPRequest.RESULT_CANT_RESOLVE:
		return "ad"
	if result != HTTPRequest.RESULT_SUCCESS:
		return "engel"
	return "kapali" if status in [404, 502, 521, 522, 523, 530] else "engel"


## Ev içi adres mi? İnternetteki oda için bu cevap yanlıştır, modem kendini göstermiştir.
static func at_home(ip: String) -> bool:
	if ip == "::1" or ip.begins_with("fe80") or ip.begins_with("fc") or ip.begins_with("fd"):
		return true
	var part := ip.split(".")
	if part.size() != 4:
		return false
	var a := int(part[0])
	var b := int(part[1])
	return a in [0, 10, 127] or (a == 192 and b == 168) or (a == 172 and b >= 16 and b < 32) or (a == 169 and b == 254)


func _bridge() -> Node:
	_forget_relay()
	_relay = Relay.new()
	add_child(_relay)
	_relay.ready_at.connect(func(address: String): _through = address)
	return _relay


func _forget_relay() -> void:
	if _relay != null:
		_relay.queue_free()
	_relay = null
	_through = ""


## Cloudflare odayı tanımıyor: yeni açılmıştır, tanıyana dek beklenir.
func _wait_for_room() -> void:
	if _since == 0.0 and _address.ends_with(TUNNEL):
		_since = Time.get_ticks_msec() / 1000.0
		_join_time = WAIT_TIME


func _waiting_text() -> String:
	if _since == 0.0:
		return "Oda bulundu ama şu an cevap vermiyor."
	var spent := int(Time.get_ticks_msec() / 1000.0 - _since)
	return "Oda adresi daha açılmadı, bekleniyor (%d:%02d).\nCloudflare'de bu ara 2–15 dakika sürebiliyor. Bekle, açılınca kendiliğinden gireceksin.\n\nOda sahibi odayı KAPATMASIN: yeni kod, baştan beklemek demek. Kodun aynısı mı, bir karşılaştırın." % [spent / 60, spent % 60]


func _again() -> void:
	await get_tree().create_timer(3.0 if _since == 0.0 else 5.0, true).timeout
	if active and not hosting and _join_time > 0.0 and _try_left <= 0.0 and not _linked():
		_attempt()


func _linked() -> bool:
	return multiplayer.multiplayer_peer is WebSocketMultiplayerPeer and multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED


func _reason() -> String:
	if not _address.begins_with("wss://"):
		return "Bu adreste oda yok. Aynı Wi-Fi'da mısınız, oda sahibinin oyunu açık mı?"
	match _why:
		"ad":
			return "Böyle bir oda bulunamadı. Kod yanlış yazılmış ya da eskimiş: oda sahibi “Kodu kopyala”ya basıp yeniden göndersin, sen yapıştır. (Kod her oda kuruşta değişir.)"
		"kapali":
			if _since == 0.0:
				return "Bu kodun odası kapalı. Oda sahibinin ekranındaki kodla karşılaştırın."
			return "Oda 20 dakikadır açılmadı. Kod eski olabilir ya da oda kapanmıştır: oda sahibinin ekranındaki kodla karşılaştırın."
		"engel":
			return "Odaya giden bağlantı kesiliyor, başka yol da tutmadı. İnternetin ya da virüs programın engelliyor olabilir: telefonunun internetini paylaşıp dene."
		"modem":
			return "Modemin oda yerine kendi adresini gösteriyor. Başka siteler de açılmıyorsa internetin kesik. Açılıyorsa bilgisayarının DNS ayarını 1.1.1.1 yap ya da telefonunun internetini paylaşıp dene."
	return "Odaya ulaşılamadı. Oda sahibi yeni kod göndersin, bir daha dene."


func leave() -> void:
	if _pid > 0:
		OS.kill(_pid)
	_pid = -1
	_close_second()
	_http2 = false
	_join_time = 0.0
	if _relay != null:
		_relay.queue_free()
		_relay = null
	if active and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	active = false
	hosting = false
	code = ""
	tunnel_state = ""
	friends.clear()
	_known.clear()
	if main != null:
		main.screens.live = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if _pid > 0:
			OS.kill(_pid)
			_pid = -1
		_close_second()


func _drop(reason: String) -> void:
	if not active or hosting:
		return
	leave()
	lost.emit(reason)


static func _clean(text: String) -> String:
	var name := text.strip_edges().left(14)
	return name if name != "" else "Makinist"


# ---------------------------------------------------------------- paketler

func send(peer: int, what: String, data: Variant = null) -> void:
	if not active or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var bytes := var_to_bytes([what, data])
	if bytes.size() > 600:      # büyük paketler sıkıştırılır: ilk bayt işaret
		var small := bytes.compress(FileAccess.COMPRESSION_ZSTD)
		var head := PackedByteArray([1, 0, 0, 0, 0])
		head.encode_u32(1, bytes.size())
		bytes = head + small
	else:
		bytes = PackedByteArray([0]) + bytes
	(multiplayer as SceneMultiplayer).send_bytes(bytes, peer, MultiplayerPeer.TRANSFER_MODE_RELIABLE)


## Oda sahibinden bir arkadaşa.
func to(peer: int, what: String, data: Variant = null) -> void:
	send(peer, what, data)


func to_all(what: String, data: Variant = null) -> void:
	for peer: int in friends:
		send(peer, what, data)


## Katılandan oda sahibine: yapılan iş.
func act(what: String, data: Variant = null) -> void:
	send(1, "act", [what, data])


func _on_packet(peer: int, bytes: PackedByteArray) -> void:
	if bytes.size() < 2:
		return
	var body := bytes.slice(1)
	if bytes[0] == 1:
		if bytes.size() < 6:
			return
		var size := bytes.decode_u32(1)
		if size > 1 << 22:
			return
		body = bytes.slice(5).decompress(size, FileAccess.COMPRESSION_ZSTD)
	var message: Variant = bytes_to_var(body)      # nesne çözülmez: dışarıdan kod gelemez
	if not message is Array or message.size() != 2 or not message[0] is String:
		return
	if hosting:
		_from_friend(peer, message[0], message[1])
	elif peer == 1:
		_from_host(message[0], message[1])


# ---------------------------------------------------------------- oda sahibi

func _from_friend(peer: int, what: String, data: Variant) -> void:
	if what == "hello":
		if not data is Array or data.size() != 2 or friends.has(peer):
			return
		if data[0] != VERSION:
			send(peer, "no", "Sürümler farklı. Herkes oyunu kapatıp açsın ve çıkan güncellemeyi yapsın.")
			return
		if friends.size() >= MAX_PLAYERS - 1:
			send(peer, "no", "Oda dolu (en çok %d kişi)." % MAX_PLAYERS)
			return
		var name := _clean(str(data[1]))
		friends[peer] = name
		_known[peer] = {}
		send(peer, "welcome", [nick, main.state.day])
		if main.day != null:
			_bring_in(peer)
		elif main.home != null:
			send(peer, "home", {"state": main.state.pack(), "text": main.payday})
			send(peer, "ledger", main.home.chosen.duplicate())
		else:
			send(peer, "wait", "Oda sahibi hazırlanıyor. Sefer başlayınca kendiliğinden trene bineceksin.")
		changed.emit()
		return
	if friends.has(peer) and main.home != null and what == "hpos" and data is Array and data.size() == 2 and data[0] is Vector3 and data[0].is_finite():
		main.home.place_mate(peer, friends[peer], data[0], bool(data[1]))
		return
	if not friends.has(peer) or main.day == null:
		return
	var player = _player(peer)
	if player == null:
		return
	if what == "me" and data is Array and data.size() == 12:
		player.take_packet(data)
	elif what == "act" and data is Array and data.size() == 2:
		_do(player, data[0], data[1])


func _player(peer: int):
	for p in main.day.players:
		if p.id == peer:
			return p
	return null


## Arkadaşın kendi ekranındaki düğmelerle yaptığı işler.
func _do(player, what: String, data: Variant) -> void:
	var day = main.day
	day.actor = player
	match what:
		"mark":
			if data is int and data >= 0 and data < day.track.side_on.size():
				day.roads.toggle_mark(data)
		"fixed":
			if data is String:
				day.act(player, what, data)
		"order":
			if data is Array and data.all(func(t): return t is String):
				day.act(player, what, data)
		"buy", "drink", "clue":
			if data is String:
				day.act(player, what, data)
		"say", "bag_found", "bag_closed", "suspect", "freight", "story":
			if data is int:
				day.act(player, what, data)
		"emanet":
			if data is Array and data.size() == 2 and data[0] is int and data[1] is int:
				day.act(player, what, data)
		"radio":
			day.roads.answer()
		"bulb":
			day.change_bulb(player)
		"decide":
			var person = player.inspecting
			if person != null and is_instance_valid(person) and data is bool:
				day.close_papers(player)
				day.decide_on(person, data)
		"asked":
			var person = player.inspecting
			if person != null and is_instance_valid(person) and data is int and not person.papers["asked"].has(data):
				person.papers["asked"].append(data)
		"close_papers":
			day.close_papers(player)
	day.actor = null


func _bring_in(peer: int) -> void:
	_known[peer] = {}
	send(peer, "day", main.state.day)
	main.day.add_friend(peer, friends[peer])
	main.day.announce("%s trene bindi!" % friends[peer], 4.0)


func _on_left(peer: int) -> void:
	if not hosting or not friends.has(peer):
		return
	var name: String = friends[peer]
	friends.erase(peer)
	_known.erase(peer)
	if main.home != null:
		main.home.drop_mate(peer)
	if main.day != null:
		main.day.remove_friend(peer)
		main.day.announce("%s ayrıldı." % name, 4.0)
	changed.emit()


## Yeni gün başladı: herkes yeni trene.
func on_day(day) -> void:
	day.net = self
	_ids.clear()
	_people.clear()
	_heard.clear()
	if not active:
		return
	if hosting:
		day.player.nick = nick
		day.weather.flashed.connect(func(): to_all("strike"))
		for peer: int in friends:
			_bring_in(peer)


func show_papers(player, person) -> void:
	send(player.id, "papers", [_ids.get(person, 0), person.papers, person.status])


func say(person, line: String) -> void:
	if _ids.has(person):
		to_all("say", [_ids[person], line])


## Değişen parçaları bul ve yalnız onları gönder.
func _changes(peer: int, parts: Dictionary) -> Dictionary:
	var known: Dictionary = _known[peer]
	var out := {}
	for key: String in parts:
		var print := hash(parts[key])
		if not known.has(key) or known[key] != print:
			known[key] = print
			out[key] = parts[key]
	return out


func _host_tick(slow: bool) -> void:
	var day = main.day
	var fast: Array = day.train.net_fast()
	var mates := {}
	for p in day.players:
		mates[p.id] = [p.nick, p.mate_state()]
	var parts := {}
	if slow:
		parts = {"train": day.train.net_state(), "day": day.net_state(), "roads": day.roads.net_state(), "kitchen": day.kitchen.net_state(),
				"war": day.war.net_state(), "shop": day.workshop.net_state(), "bags": day.luggage.net_state(), "case": day.murder.net_state(), "horses": day.riders.net_state(), "hotel": day.hotel.net_state(), "wc": day.wc.net_state(), "staff": day.staff.net_state(), "tale": day.stories.net_state()}
		var alive := PackedInt32Array()
		for person in get_tree().get_nodes_in_group("kisi"):
			if not is_instance_valid(person) or person.is_queued_for_deletion() or not day.is_ancestor_of(person):
				continue
			if not _ids.has(person):
				_ids[person] = _next
				_next += 1
			var id: int = _ids[person]
			alive.append(id)
			var parent := ""
			for i in day.train.cars.size():
				if day.train.cars[i]["node"] == person.get_parent():
					parent = day.train.cars[i]["tag"]
			parts["l%d" % id] = person.look
			parts["p%d" % id] = person.net_state(parent)
		parts["alive"] = alive
	for peer: int in friends:
		var player = _player(peer)
		if player == null:
			continue
		var mine := parts.duplicate() if slow else {}
		mine["me"] = player.net_state()
		if slow:
			var texts: Dictionary = day.hud.state_for(day, player)
			for key: String in texts:
				mine["h" + key] = texts[key]
		else:
			mine["hprompt"] = player.prompt
		var others := mates.duplicate()
		others.erase(peer)
		send(peer, "s", [fast, others, _changes(peer, mine)])


## Bir kez çalan sesler (kürek, çekiç, zil, silah...) arkadaşlarda da çalsın.
func _share_sounds() -> void:
	var names := PackedStringArray()
	var list := _sounds(main.day)
	for p in main.day.players:
		list["pistol%d" % p.id] = p._snd_shot
		list["sarjor%d" % p.id] = p._snd_reload
	for key: String in list:
		var p: AudioStreamPlayer = list[key]
		var at := p.get_playback_position() if p.playing else -1.0
		var before: float = _heard.get(key, -1.0)
		if at >= 0.0 and (before < 0.0 or at < before - 0.01):
			names.append("pistol" if key.begins_with("pistol") else ("sarjor" if key.begins_with("sarjor") else key))
		_heard[key] = at
	if not names.is_empty():
		to_all("snd", names)


func _sounds(day) -> Dictionary:
	return {"shovel": day.train._snd_shovel, "clack": day.train._snd_clack, "bell": day._bell, "ring": day._ring,
			"ding": day.orders._ding, "ready": day.kitchen._ding, "alarm": day.kitchen._alarm, "crackle": day.kitchen._crackle,
			"shot": day.events._alarm, "crash": day.train._snd_crash}


# ---------------------------------------------------------------- katılan

func _from_host(what: String, data: Variant) -> void:
	var day = main.day
	match what:
		"welcome":
			_join_time = 0.0
			friends = {1: data[0]}
			main.state.day = data[1]
			joined.emit()
		"no":
			_drop(data)
		"wait":
			main.guest_wait(data)
		"day":
			main.state.day = data
			main.start_guest_day()
		"over":
			main.guest_over(data)
		"home":
			main.start_guest_home(data)
		"night":
			main.guest_night(data)
		"ledger":
			if main.home != null:
				main.home.show_chosen(data)
		"hm":
			if main.home != null:
				for id: int in data:
					if id != multiplayer.get_unique_id():
						main.home.place_mate(id, data[id][0], data[id][1], data[id][2])
				for id: int in main.home.mates.keys():
					if not data.has(id):
						main.home.drop_mate(id)
	if day == null or not day.guest:
		return
	match what:
		"s":
			_take_state(day, data)
		"msg":
			day.hud.show_message(data[0], data[1])
		"fx":
			day.show_fx(data)
		"page":
			day.show_page(data[0], data[1], data[2], data[3])
		"strike":
			day.weather.strike()
		"snd":
			var list := _sounds(day)
			list["pistol"] = day.player._snd_shot
			list["sarjor"] = day.player._snd_reload
			for key: String in data:
				if list.has(key):
					list[key].play()
		"papers":
			var person = _people.get(data[0])
			if person != null and is_instance_valid(person):
				person.papers = data[1]
				person.status = data[2]
				day.player.begin_inspect(person)
				day.inspect.open(person, day.day_data)
			else:
				act("close_papers")
		"say":
			var person = _people.get(data[0])
			if person != null and is_instance_valid(person):
				day.player._say(person, data[1])


func _take_state(day, data: Array) -> void:
	day.train.net_fast_apply(data[0])
	var others: Dictionary = data[1]
	for id: int in others:
		if not day.mates.has(id):
			day.add_mate(id, others[id][0])
		day.move_mate(id, others[id][1])
	for id: int in day.mates.keys():
		if not others.has(id):
			day.drop_mate(id)
	var parts: Dictionary = data[2]
	if parts.has("train"):
		day.train.net_apply(parts["train"])
	if parts.has("day"):
		day.net_apply(parts["day"])
	if parts.has("roads"):
		day.roads.net_apply(parts["roads"])
	if parts.has("shop"):
		day.workshop.net_apply(parts["shop"])
	if parts.has("war"):
		day.war.net_apply(parts["war"])
	if parts.has("bags"):
		day.luggage.net_apply(parts["bags"])
	if parts.has("tale"):
		day.stories.net_apply(parts["tale"])
	if parts.has("staff"):
		day.staff.net_apply(parts["staff"])
	if parts.has("wc"):
		day.wc.net_apply(parts["wc"])
	if parts.has("hotel"):
		day.hotel.net_apply(parts["hotel"])
	if parts.has("horses"):
		day.riders.net_apply(parts["horses"])
	if parts.has("case"):
		day.murder.net_apply(parts["case"])
	if parts.has("kitchen"):
		day.kitchen.net_apply(parts["kitchen"])
	if parts.has("me"):
		day.player.net_apply(parts["me"])
	for key: String in parts:
		if key.begins_with("h"):
			day.hud_state[key.substr(1)] = parts[key]
		elif key.begins_with("l") :
			var person := preload("res://scripts/passenger.gd").new()
			day.crowd.add_child(person)
			person.setup(RandomNumberGenerator.new(), false, parts[key])
			_people[int(key.substr(1))] = person
	for key: String in parts:
		if key.begins_with("p") and _people.has(int(key.substr(1))):
			var person = _people[int(key.substr(1))]
			var state: Array = parts[key]
			var car: Dictionary = day.train.car_tagged(state[0]) if state[0] != "" else {}
			var home: Node = day.crowd if car.is_empty() else car["node"]
			if person.get_parent() != home:
				person.reparent(home)
				if person.puppet:
					person.position = state[1]
			person.net_apply(state, day.train)
	if parts.has("alive"):
		for id: int in _people.keys():
			if not parts["alive"].has(id):
				var person = _people[id]
				if day.player.inspecting == person:
					day.inspect.close()
				person.queue_free()
				_people.erase(id)


# ---------------------------------------------------------------- her kare

## Evdeyken herkesin yeri saniyede on kez gider.
func _home_tick(delta: float) -> void:
	_tick += delta
	if _tick < SLOW:
		return
	_tick = 0.0
	var home = main.home
	var me := Vector3(home.pos.x, home.pos.y, home.yaw)
	if not hosting:
		send(1, "hpos", [me, home.moving])
		return
	var list := {1: [nick, me, home.moving]}
	for id: int in home.mates:
		var m = home.mates[id]
		list[id] = [friends.get(id, ""), Vector3(m._net_pos.x, m._net_pos.z, m._net_turn.y), m._net_moving]
	to_all("hm", list)


func _process(delta: float) -> void:
	if not active:
		return
	_watch_tunnel(delta)
	if not hosting and _join_time > 0.0:
		_join_time -= delta
		if _join_time <= 0.0:
			_drop(_reason())
			return
		if _try_left > 0.0:
			_try_left -= delta
			if _try_left <= 0.0:
				_missed()
	var day = main.day
	if day == null:
		if main.home != null:
			_home_tick(delta)
		return
	if hosting:
		if friends.is_empty():
			return
		_share_sounds()
	elif day.guest:
		_taps |= day.player.guest_taps()
	_tick += delta
	_slow += delta
	if _tick < TICK:
		return
	_tick = fmod(_tick, TICK)
	if hosting:
		var slow := _slow >= SLOW - 0.001
		if slow:
			_slow = 0.0
		_host_tick(slow)
	elif day.guest:
		send(1, "me", day.player.guest_packet(_taps))
		_taps = 0
