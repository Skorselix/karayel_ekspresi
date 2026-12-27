extends CanvasLayer
## Tam ekran sayfalar (telgraf, gazete, rapor, bütçe...). Açıkken oyun durur.

const UI = preload("res://scripts/ui.gd")
const Data = preload("res://scripts/data.gd")
const Draw = preload("res://scripts/drawings.gd")
const Papers = preload("res://scripts/papers.gd")

const HOWTO := """W A S D: yürü   Shift: koş   E / sol tık: kullan   Tab: bütün ipuçları
1: tabanca   2 3 4: yanındaki eşyalar   Q: bırak   C: çömel   J: dedektif defteri   Esc: ayarlar
R / F: gaz   T / G: fren   H ya da düdük ipi (kabinde): kapıları kapat

Kabindeki küreği al, ocağı %50–80 dolu tut. Basınç kırmızıysa vanayla boşalt.
Kırmızı lamba yanınca o parçaya git, küçük tamir oyununu oyna.
Evrakta iki bilgiye tıkla, uyuşuyor mu gör. Valizleri de ara.
Yolculara yemek ve mal sat: para trenin kasasına girer.
Duraklarda mal o kasadan alınır. Sefer kotasını doldur!
Artan parayla Haydarpaşa'daki Cer Atölyesi'nden treni yükselt.
Yol kapalıysa sapmaya geç ya da önünde dur, in, temizle.
Süvari yolu keserse ateş et, depoyu koru, sonra rayı onar.
Ağırlık ve elektrik hesabı kabindeki seyir defterinde.
Pusuyu telsiz söyler: “Yere yatın” de, ışıkları söndür, C ile çömel.
Seri katili kanıtlardan bul: cesedi incele, yolcuları sorgula.
Üstünde sarı ! olanlarla konuş: iyilik de, bela da çıkabilir.
Kırılan camları tahtayla kapat, yolcular üşümesin.
Son durakta perondaki arabana bin, eve git."""

const BAR := 14.0              # kaydırma çubuğuna ayrılan en

var _fit_frame := -1
var _fits := 0
var live := false             # arkadaşlarla oynarken sayfalar oyunu durdurmaz
var is_open := false
var kind := ""

var _root: Control
var _buttons: Array = []
var _scroll: ScrollContainer
var _box: VBoxContainer
var _foot: VBoxContainer
var _mouse_before := Input.MOUSE_MODE_VISIBLE


func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


## Yeni bir sayfa açar ve içine içerik konacak kutuyu döndürür.
func begin(the_kind: String, bg: Color, width: float, backdrop: float = 0.62) -> VBoxContainer:
	close()
	kind = the_kind
	is_open = true
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_inside_tree() and not live:
		get_tree().paused = true

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.03, backdrop)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var sheet := UI.panel(center, bg, UI.INK.lightened(0.15), 24)
	var scroll := ScrollContainer.new()      # uzun sayfa ekrana sığmazsa tekerlekle kayar
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE      # çubuğun yeri hep ayrılır: yazının eni değişmesin
	sheet.add_child(scroll)
	var box := UI.vbox(scroll, 10)
	box.custom_minimum_size = Vector2(width, 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll = scroll
	_box = box
	box.minimum_size_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_fit()
	return box


## Sayfanın yüksekliği: içeriği kadar, ama ekrandan taşmadan.
func _fit() -> void:
	if _scroll == null or not is_instance_valid(_scroll):
		return
	# Boy ile en birbirini kovalarsa sonsuza kadar hesaplanmasın (oyunu çökertiyordu)
	if Engine.get_process_frames() != _fit_frame:
		_fit_frame = Engine.get_process_frames()
		_fits = 0
	_fits += 1
	if _fits > 24:
		return
	var need := _box.get_combined_minimum_size()
	var room := get_viewport().get_visible_rect().size.y - 76.0 - (_foot.get_combined_minimum_size().y + 12.0 if _foot != null and is_instance_valid(_foot) else 0.0)
	var size := Vector2(need.x + BAR, minf(need.y, room))
	if not _scroll.custom_minimum_size.is_equal_approx(size):
		_scroll.custom_minimum_size = size


## Düğmeler hep görünsün diye kayan kısmın altında durur.
func _footer() -> VBoxContainer:
	var sheet := _scroll.get_parent()
	sheet.remove_child(_scroll)
	var all := UI.vbox(sheet, 12)
	all.add_child(_scroll)
	_foot = UI.vbox(all, 6)
	_foot.minimum_size_changed.connect(_fit)
	return _foot


func _input(event: InputEvent) -> void:
	if not is_open or _scroll == null or not is_instance_valid(_scroll):
		return
	if event is InputEventKey and event.pressed and event.keycode in [KEY_DOWN, KEY_UP, KEY_PAGEDOWN, KEY_PAGEUP]:
		_scroll.scroll_vertical += (60 if event.keycode in [KEY_DOWN, KEY_UP] else 300) * (1 if event.keycode in [KEY_DOWN, KEY_PAGEDOWN] else -1)


## actions: [[yazı, Callable]] — düğmeye basılınca sayfa kapanır, sonra Callable çalışır.
func buttons(box: VBoxContainer, actions: Array) -> void:
	var holder: VBoxContainer = box
	if box == _box and not kind in ["title", "menu", "friends", "room", "wait", "date"]:
		holder = _foot if _foot != null else _footer()
	var row := UI.hbox(holder, 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for entry: Array in actions:
		var action: Callable = entry[1]
		var b := UI.button(row, entry[0], _pressed.bind(action))
		_buttons.append(b)


func _pressed(action: Callable) -> void:
	close()
	if action.is_valid():
		action.call()


## Klavyeden / testten düğmeye basmak için.
func press(index: int = 0) -> void:
	if is_open and index < _buttons.size():
		_buttons[index].pressed.emit()


func close() -> void:
	if not is_open:
		return
	is_open = false
	kind = ""
	_buttons.clear()
	if get_viewport().size_changed.is_connected(_fit):
		get_viewport().size_changed.disconnect(_fit)
	_scroll = null
	_foot = null
	_root.queue_free()
	_root = null
	if is_inside_tree():
		get_tree().paused = false
	Input.mouse_mode = _mouse_before


func _unhandled_key_input(event: InputEvent) -> void:
	if is_open and event.pressed and not event.echo:
		if (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER) and not kind in ["budget", "friends", "room", "wait", "level"]:
			press(0)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and kind in ["news", "rules", "howto", "menu"]:
			press(0)
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- hazır sayfalar

func message_page(the_kind: String, title: String, body: String, actions: Array, bg: Color = UI.PAPER) -> void:
	var box := begin(the_kind, bg, 660)
	var ink := UI.INK if bg.v > 0.5 else Color(0.95, 0.92, 0.84)
	UI.label(box, title, 28, ink, HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box, ink)
	UI.text(box, body, 19, ink, 660)
	buttons(box, actions)


func newspaper(day: Dictionary, extras: Array, done: Callable = Callable()) -> void:
	var box := begin("news", UI.NEWS, 800)
	UI.label(box, "TASVİR-İ HAKİKAT", 34, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(box, "%s  •  Fiyatı 10 para" % Data.date_text(day["date"]), 14, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box)
	UI.text(box, day["headline"], 27, UI.INK, 760, HORIZONTAL_ALIGNMENT_CENTER)
	var row := UI.hbox(box, 16)
	var path := "res://resimler/gun%d.png" % (Data.DAYS.find(day) + 1)
	if ResourceLoader.exists(path):
		var photo := TextureRect.new()
		photo.texture = load(path)
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.custom_minimum_size = Vector2(330, 190)
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(photo)
	UI.text(row, day["story"], 17, UI.INK, 440)
	UI.rule(box)
	UI.label(box, "CEPHELERDEN HAVADİS", 18, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 2)
	box.add_child(grid)
	for id: String in Data.NATION_ORDER:
		UI.label(grid, Data.NATIONS[id]["name"], 16, UI.RED_INK)
		UI.label(grid, day["front"][id], 16, UI.INK)
	if not extras.is_empty():
		UI.rule(box)
		for line: String in extras:
			UI.text(box, "• " + line, 16, UI.INK, 760)
	buttons(box, [["Katla", done]])


## Yeni gün: karanlıkta tarih belirir, birkaç saniye sonra kendiliğinden geçer.
func date_card(day_no: int, date: Array, done: Callable) -> void:
	var box := begin("date", Color.TRANSPARENT, 900, 1.0)
	(box.get_parent().get_parent() as PanelContainer).add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	UI.label(box, "%d. GECE" % day_no, 22, Color(0.7, 0.66, 0.55), HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(box, UI.upper(Data.date_text(date)), 58, Color(0.95, 0.9, 0.78), HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(box, "Haydarpaşa", 24, Color(0.7, 0.66, 0.55), HORIZONTAL_ALIGNMENT_CENTER)
	buttons(box, [["", done]])
	_buttons[0].visible = false
	box.modulate.a = 0.0
	var tween := box.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(box, "modulate:a", 1.0, 1.0)
	tween.tween_interval(1.8)
	tween.tween_property(box, "modulate:a", 0.0, 0.7)
	tween.tween_callback(func(): if kind == "date": press(0))


func rules(day: Dictionary, wanted: Array, done: Callable = Callable()) -> void:
	var box := begin("rules", UI.PAPER, 860)
	UI.label(box, "EMİR DEFTERİ — " + Data.date_text(day["date"]), 25, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box)
	var banned := PackedStringArray()
	for id: String in day["banned"]:
		banned.append(Data.NATIONS[id]["name"])
	UI.label(box, "Trende kalması YASAK tebaa: " + (", ".join(banned) if not banned.is_empty() else "yok"),
			19, UI.RED_INK)
	var lines := PackedStringArray()
	for id: String in day["problems"]:
		if Data.RULES.has(id):
			lines.append("• " + Data.RULES[id])
	UI.text(box, "\n".join(lines), 15, UI.INK, 860)
	if day["problems"].has("wanted"):
		var names := PackedStringArray()
		for person: Dictionary in wanted:
			names.append("%s (%s)" % [Papers.title(person), person["crime"]])
		UI.text(box, "ARANANLAR: " + (" • ".join(names) if not names.is_empty() else "ilanlar interkomun altındaki yazıcıdan çıkar"),
				17, UI.RED_INK, 860)
	UI.rule(box)
	UI.label(box, "RESMİ MÜHÜRLER", 16, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	var row := UI.hbox(box, 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for id: String in Data.NATION_ORDER:
		var cell := UI.vbox(row, 2)
		cell.custom_minimum_size = Vector2(114, 0)
		var seal := Draw.Seal.new(id)
		seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(seal)
		UI.text(cell, Data.NATIONS[id]["name"], 13, UI.INK, 114, HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box)
	UI.text(box, "Cezalar: hiç bakılmayan bozuk evrak 4 kr • bozuk evraka izin 10 kr • yersiz indirme 8 kr • yangın 8 kr\nBoş yere silah doğrultma 5 kr • silahsıza ateş 25 kr • suçsuza ateş 50 kr (ikincisi Divan-ı Harp)",
			13, UI.INK, 860)
	buttons(box, [["Kapat", done]])
