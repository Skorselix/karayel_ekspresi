extends CanvasLayer
## Cer Atölyesi kataloğu: yükseltmeler ve yeni vagonlar. Satın almayı oda sahibi yapar.

const UI = preload("res://scripts/ui.gd")
const Upgrades = preload("res://scripts/upgrades.gd")
const Loads = preload("res://scripts/loads.gd")
const BRASS := Color(0.86, 0.66, 0.26)
const PALE := Color(0.92, 0.9, 0.82)

signal picked(id: String)
signal ordered(tags: Array)      # vagonların istenen sırası
signal closed

var is_open := false
var day
var _root: Control
var _cards: Control
var _money: Label
var _state: Label             # trenin ağırlık ve elektrik hesabı
var _shown := ""
var _switch: Button
var _hint: Label
var page := ""                # "duzen": vagon düzeni sayfası
var plan: Array = []          # düzen sayfasındaki sıra
var _apply: Button
var _mouse_before := Input.MOUSE_MODE_VISIBLE


func setup(the_day) -> void:
	day = the_day
	layer = 5


func open() -> void:
	if is_open:
		return
	is_open = true
	_shown = ""
	page = ""
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var sheet := UI.panel(center, UI.DARK, BRASS, 10)
	var box := UI.vbox(sheet, 4)
	var top := UI.hbox(box, 10)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(190, 0)
	top.add_child(gap)
	UI.label(top, "HAYDARPAŞA CER ATÖLYESİ", 22, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_switch = UI.button(top, "", turn_page, Color(0.16, 0.3, 0.42))
	_switch.custom_minimum_size = Vector2(190, 26)
	_switch.add_theme_font_size_override("font_size", 16)
	_money = UI.label(box, "", 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_state = UI.label(box, "", 17, Color(0.75, 0.9, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_cards = UI.hbox(box, 10)
	_hint = UI.label(box, "Para trenin kasasından çıkar.     E: kapat", 15, Color(0.7, 0.7, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	_fill()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.queue_free()
	_root = null
	Input.mouse_mode = _mouse_before
	closed.emit()


## Katalog ile vagon düzeni arasında geçer.
func turn_page() -> void:
	page = "duzen" if page == "" else ""
	plan = day.train.order()
	_shown = ""
	_fill()


## Düzen sayfasında bir vagonu öne (-1) ya da arkaya (1) alır.
func shift(tag: String, way: int) -> void:
	var i := plan.find(tag)
	if i < 0 or i + way < 0 or i + way >= plan.size():
		return
	plan.remove_at(i)
	plan.insert(i + way, tag)
	_shown = ""


func apply() -> void:
	if plan != day.train.order() and day.workshop.order_why() == "":
		ordered.emit(plan.duplicate())
		close()


const LOOK := {"v1": [Color(0.5, 0.1, 0.1), "Yolcular"], "v2": [Color(0.1, 0.32, 0.24), "Yolcular"], "valiz": [Color(0.3, 0.34, 0.2), "Valizler"],
		"personel": [Color(0.42, 0.3, 0.16), "Mutfak"], "depo": [Color(0.36, 0.22, 0.12), "Mal, kömür, çöp"], "vip": [Color(0.32, 0.07, 0.13), "Zenginler"],
		"bar": [Color(0.12, 0.2, 0.34), "İçkiler"], "yuk": [Color(0.27, 0.29, 0.3), "Teslimatlar"]}


func _order_page() -> void:
	var now: Array = day.train.order()
	if plan.size() != now.size():
		plan = now.duplicate()
	var why: String = day.workshop.order_why()
	var state := "duzen|%s|%s|%s" % [plan, now, why]
	if state == _shown:
		return
	_shown = state
	for child in _cards.get_children():
		child.queue_free()
	var box := UI.vbox(_cards, 14)
	box.custom_minimum_size = Vector2(1130, 0)
	UI.label(box, "VAGON DÜZENİ", 20, BRASS, HORIZONTAL_ALIGNMENT_CENTER)
	UI.text(box, "Oklarla vagonları öne ya da arkaya al, sonra Uygula. Vinç yeri değişenleri kaldırıp koyar; yeni bağlanan her kavramanın 4 cıvatasını sen sıkarsın.", 16, PALE, 1100)
	var row := UI.hbox(box, 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var loco := UI.vbox(UI.panel(row, Color(0.08, 0.08, 0.09), BRASS, 8), 2)
	loco.custom_minimum_size = Vector2(92, 150)
	loco.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.label(loco, "◀ ÖN", 15, BRASS, HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(loco, "Lokomotif\nve kömür", 15, PALE, HORIZONTAL_ALIGNMENT_CENTER)
	for i in plan.size():
		var tag: String = plan[i]
		var went: bool = now[i] != tag
		var card := UI.vbox(UI.panel(row, LOOK[tag][0], Color(1.0, 0.85, 0.35) if went else Color(0, 0, 0, 0.4), 8), 4)
		card.custom_minimum_size = Vector2(102, 150)
		UI.label(card, str(i + 1), 22, Color(1.0, 0.85, 0.35) if went else Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
		UI.label(card, {"v1": "1. vagon", "v2": "2. vagon", "valiz": "Valiz", "personel": "Personel", "depo": "Depo", "vip": "VIP", "bar": "Bar", "yuk": "Yük"}[tag], 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		var note := UI.label(card, LOOK[tag][1], 13, PALE, HORIZONTAL_ALIGNMENT_CENTER)
		note.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var arrows := UI.hbox(card, 6)
		arrows.alignment = BoxContainer.ALIGNMENT_CENTER
		for way: int in [-1, 1]:
			var b := UI.button(arrows, "◀" if way < 0 else "▶", shift.bind(tag, way), Color(0.05, 0.05, 0.06))
			b.custom_minimum_size = Vector2(44, 32)
			b.disabled = i + way < 0 or i + way >= plan.size()
	var links: Array = day.workshop.new_links(now, plan)
	var lifted: Array = day.workshop.moved(now, plan)
	var said := "Sıra değişmedi."
	if plan != now:
		said = "Vinç %d vagonu taşıyacak. Sıkılacak kavrama: %d (toplam %d cıvata)." % [lifted.size(), links.size(), links.size() * 4]
	UI.label(box, said, 18, Color(0.75, 0.9, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(box, why if why != "" else " ", 17, Color(1.0, 0.68, 0.45), HORIZONTAL_ALIGNMENT_CENTER)
	var foot := UI.hbox(box, 16)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	var undo := UI.button(foot, "Geri al", func(): plan = day.train.order(); _shown = "", Color(0.25, 0.22, 0.2))
	undo.custom_minimum_size = Vector2(150, 40)
	undo.disabled = plan == now
	_apply = UI.button(foot, "Uygula", apply, Color(0.5, 0.32, 0.08))
	_apply.custom_minimum_size = Vector2(200, 40)
	_apply.disabled = plan == now or why != ""


func _fill() -> void:
	_switch.text = "Kataloğa dön" if page != "" else "Vagon düzeni"
	_hint.text = "Sıra kaydedilir, yarın da böyle başlarsın.     E: kapat" if page != "" else "Para trenin kasasından çıkar.     E: kapat"
	_state.visible = page == ""
	_money.visible = page == ""
	if page != "":
		_order_page()
		return
	var owned: Array = day.state.owned
	var shut: String = day.workshop.closed_why()
	var over: int = day.cash - day.quota
	_money.text = "Kasada %d kr     Bu seferin kotası %d kr     " % [day.cash, day.quota] + ("Kotadan artan: %d kr" % over if over >= 0 else "Kotaya %d kr eksik" % -over)
	if shut != "":
		_money.text = shut
	# Yeni alınanlar takılınca nasıl olacak?
	var wagons: Array = Upgrades.WAGONS.filter(func(id): return owned.has(id))
	var heavy := Loads.total(Loads.weights(owned, wagons, day.train.cargo.get("weight", 0)))
	var need: int = Loads.KW.keys().reduce(func(sum, f): return sum + (Loads.kw(f, owned) if not f in ["v3", "v4"] or owned.has("vip" if f == "v3" else "bar") else 0), 0)
	_state.text = "Tren %d ton, lokomotif %d ton çeker     Elektrik ihtiyacı %d kW, dinamo %d kW üretir" % [heavy, Loads.pull(owned), need, Loads.power(owned)]
	_state.add_theme_color_override("font_color", Color(0.65, 0.95, 0.7) if heavy <= Loads.pull(owned) and need <= Loads.power(owned) else Color(1.0, 0.65, 0.45))
	var state := "%s|%s|%s" % [day.cash, owned, shut]
	if state == _shown:
		return
	_shown = state
	for child in _cards.get_children():
		child.queue_free()
	var column: VBoxContainer = null
	for group: Array in Upgrades.GROUPS:
		if group[0] != "ELEKTRİK":      # vagonların altına sığar
			column = UI.vbox(_cards, 4)
		UI.label(column, group[0], 18, BRASS, HORIZONTAL_ALIGNMENT_CENTER)
		for item: Array in group[1]:
			_card(column, item, owned, shut)


func _card(column: Control, item: Array, owned: Array, shut: String) -> void:
	var id: String = item[0]
	var have: bool = owned.has(id)
	var why := Upgrades.why_not(id, owned, day.cash)
	var card := UI.panel(column, Color(0.12, 0.2, 0.14) if have else Color(0.17, 0.15, 0.13), Color.TRANSPARENT, 6)
	card.custom_minimum_size = Vector2(268, 0)
	var box := UI.vbox(card, 2)
	var top := UI.hbox(box, 6)
	var name := UI.label(top, item[1], 16 if str(item[1]).length() < 20 else 14, Color(1.0, 0.93, 0.75))
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if have:
		UI.label(top, "TRENDE", 15, Color(0.5, 1.0, 0.55))
	else:
		var b := UI.button(top, "%d kr" % item[3], func(): picked.emit(id), Color(0.5, 0.32, 0.08))
		b.custom_minimum_size = Vector2(76, 24)
		b.add_theme_font_size_override("font_size", 16)
		b.disabled = why != "" or shut != ""
	UI.text(box, item[2], 13, PALE, 250)
	var what := Loads.effect(id)
	if what != "":
		UI.text(box, what, 13, Color(0.6, 0.85, 1.0), 250)
	if why != "" and not have and not why.begins_with("Kasada"):      # parası yetmeyenin düğmesi zaten sönük
		UI.text(box, why, 13, Color(1.0, 0.68, 0.45), 250)


func _process(_delta: float) -> void:
	if is_open:
		_fill()
