extends Control
## İlk açılan ekran: GitHub'da yeni sürüm varsa indirir, sonra oyunu başlatır.
## Güncelleme tek bir .pck dosyasıdır; kullanıcı klasörüne iner ve her açılışta oyunun üstüne yüklenir.
## Bu dosya oyunun başka hiçbir betiğini yüklememelidir (yoksa eskisi bellekte kalır).

const SOURCE := "https://github.com/Skorselix/karayel_ekspresi/releases/latest"
const FOLDER := "user://guncel"
const PACK := FOLDER + "/oyun.pck"
const INFO := FOLDER + "/surum.json"
const TRIAL := FOLDER + "/deneme"        # yeni sürüm açılırken durur; oyun açılınca silinir
const WAIT := 5.0                        # internet yoksa en çok bu kadar beklenir (sn)

var source := SOURCE
var _http: HTTPRequest
var _box: VBoxContainer
var _bar: ProgressBar
var _started := false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():      # yalnız deneme için: -- --kaynak=http://127.0.0.1:8000
		if arg.begins_with("--kaynak=http://127.0.0.1:"):
			source = arg.trim_prefix("--kaynak=")
	_build()
	if OS.has_feature("editor"):                # Godot'tan çalıştırınca güncelleme aranmaz
		start.call_deferred()
		return
	_say("Yeni sürüm aranıyor...")
	var latest := await _latest()
	if latest.is_empty() or int(latest["surum"]) <= maxi(built_in(), _installed()):
		start()
	elif latest["motor"] != engine():
		_ask("Yeni sürüm çıktı: %d" % latest["surum"], "Bu güncelleme için oyunu baştan indirmen gerekiyor.",
				[["İndirme sayfasını aç", func(): OS.shell_open(SOURCE); get_tree().quit()], ["Şimdi değil", start]])
	else:
		_ask("Yeni sürüm hazır: %d" % latest["surum"], str(latest.get("notlar", "")).left(600),
				[["Güncelle ve oyna  (%.1f MB)" % (float(latest["boyut"]) / 1048576.0), _update.bind(latest)], ["Şimdi değil", start]])


# ---------------------------------------------------------------- sürümler

static func engine() -> String:
	var v := Engine.get_version_info()
	return "%d.%d.%d" % [v["major"], v["minor"], v["patch"]]


## Oyunla birlikte gelen sürüm.
static func built_in() -> int:
	return int(FileAccess.get_file_as_string("res://surum.txt").strip_edges())


## İndirilmiş, sağlam ve bu motorla çalışan güncelleme (yoksa 0).
func _installed() -> int:
	if not FileAccess.file_exists(PACK) or not FileAccess.file_exists(INFO):
		return 0
	var info = JSON.parse_string(FileAccess.get_file_as_string(INFO))
	if not _valid(info) or info["motor"] != engine() or FileAccess.get_sha256(PACK) != info["sha256"]:
		return 0
	return int(info["surum"])


static func _valid(info: Variant) -> bool:
	return info is Dictionary and info.has_all(["surum", "motor", "sha256", "boyut"]) and str(info["sha256"]).length() == 64


## GitHub'daki en yeni sürümün bilgisi (ulaşılamazsa boş).
func _latest() -> Dictionary:
	_http = HTTPRequest.new()
	_http.timeout = WAIT
	_http.body_size_limit = 65536
	add_child(_http)
	if _http.request(source + "/download/surum.json") != OK:
		return {}
	var answer: Array = await _http.request_completed
	_http.queue_free()
	if answer[0] != HTTPRequest.RESULT_SUCCESS or answer[1] != 200:
		return {}
	var info = JSON.parse_string((answer[3] as PackedByteArray).get_string_from_utf8())
	return info if _valid(info) else {}


# ---------------------------------------------------------------- indirme

func _update(info: Dictionary) -> void:
	_say("Sürüm %d indiriliyor..." % info["surum"])
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(420, 26)
	_box.add_child(_bar)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var part := PACK + ".yeni"
	_http = HTTPRequest.new()
	_http.download_file = part
	_http.use_threads = true
	add_child(_http)
	var ok := _http.request(source + "/download/oyun.pck") == OK
	if ok:
		var answer: Array = await _http.request_completed
		ok = answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == 200
	_http.queue_free()
	_http = null
	_bar = null
	if ok and FileAccess.get_sha256(part) == info["sha256"]:
		DirAccess.remove_absolute(PACK)
		ok = DirAccess.rename_absolute(part, PACK) == OK
		if ok:
			var file := FileAccess.open(INFO, FileAccess.WRITE)
			file.store_string(JSON.stringify(info))
			file.close()
			DirAccess.remove_absolute(TRIAL)
			start()
			return
	DirAccess.remove_absolute(part)
	_ask("Güncelleme indirilemedi", "İnternetini kontrol et. Eldeki sürümle de oynayabilirsin, ama arkadaşlarınla aynı sürümde olman gerekir.",
			[["Yeniden dene", _update.bind(info)], ["Böyle oyna", start]])


func _process(_delta: float) -> void:
	if _bar != null and _http != null and _http.get_body_size() > 0:
		_bar.value = 100.0 * _http.get_downloaded_bytes() / _http.get_body_size()


# ---------------------------------------------------------------- başlatma

## Varsa indirilen güncellemeyi yükler, sonra oyuna geçer.
func start() -> void:
	if _started:
		return
	_started = true
	if not OS.has_feature("editor"):
		if FileAccess.file_exists(TRIAL):       # bu güncelleme geçen sefer açılmadı: oyunun kendi sürümüne dön
			for file: String in [PACK, INFO, TRIAL]:
				DirAccess.remove_absolute(file)
		elif _installed() > built_in():
			FileAccess.open(TRIAL, FileAccess.WRITE).close()
			ProjectSettings.load_resource_pack(PACK, true)
	var tree := get_tree()
	tree.change_scene_to_file("res://main.tscn")
	tree.create_timer(2.0).timeout.connect(_opened.bind(tree))


static func _opened(tree: SceneTree) -> void:
	if tree.current_scene != null and tree.current_scene.get("screens") != null:
		DirAccess.remove_absolute(TRIAL)


# ---------------------------------------------------------------- görünüm

func _build() -> void:
	var back := ColorRect.new()
	back.color = Color(0.035, 0.028, 0.024)
	back.set_anchors_preset(PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	add_child(center)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 16)
	center.add_child(_box)


func _label(text: String, size: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(620, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	_box.add_child(l)


func _say(text: String) -> void:
	for node in _box.get_children():
		node.queue_free()
	_label("KARAYEL EKSPRESİ", 42, Color(0.95, 0.82, 0.5))
	_label(text, 20, Color(0.9, 0.88, 0.8))


func _ask(title: String, body: String, actions: Array) -> void:
	_say(title)
	if body != "":
		_label(body, 17, Color(0.75, 0.73, 0.66))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	_box.add_child(row)
	for action: Array in actions:
		var b := Button.new()
		b.text = "  %s  " % action[0]
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(action[1])
		row.add_child(b)
