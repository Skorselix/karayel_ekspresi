extends CanvasLayer
## Cer Atölyesi kataloğu. Ana sayfada bölümler (lokomotif, vagon, mutfak, mobilya) ve vagon düzeni durur;
## bölüme girince yükseltmeler başlıklarına göre ayrılır. Satın almayı oda sahibi yapar.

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
var page := ""                # "": ana sayfa, "duzen": vagon düzeni, yoksa bölümün resminin adı
var _title: Label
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
	_switch = UI.button(top, "◀  Geri", func(): show_page(""), Color(0.16, 0.3, 0.42))
	_switch.custom_minimum_size = Vector2(150, 34)
	_title = UI.label(top, "", 24, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(150, 0)
	top.add_child(gap)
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


func show_page(what: String) -> void:
	page = what
	plan = day.train.order()
	_shown = ""
	_fill()


## Renkli küçük resim (resimler/emoji).
static func picture(parent: Node, id: String, size: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://resimler/emoji/%s.png" % id)
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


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
		"bar": [Color(0.12, 0.2, 0.34), "İçkiler"], "yuk": [Color(0.27, 0.29, 0.3), "Teslimatlar"], "otel": [Color(0.32, 0.12, 0.16), "Odalar"]}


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
		card.custom_minimum_size = Vector2(96, 150)
		UI.label(card, str(i + 1), 22, Color(1.0, 0.85, 0.35) if went else Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
		UI.label(card, {"v1": "1. vagon", "v2": "2. vagon", "valiz": "Valiz", "personel": "Personel", "depo": "Depo", "vip": "VIP", "bar": "Bar", "yuk": "Yük", "otel": "Otel"}[tag], 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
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


func _part() -> Array:
	for part: Array in Upgrades.CATALOGUE:
		if part[0] == page:
			return part
	return []


func _fill() -> void:
	var part := _part()
	_switch.modulate.a = 0.0 if page == "" else 1.0
	_switch.disabled = page == ""
	_title.text = "HAYDARPAŞA CER ATÖLYESİ" if page == "" else ("VAGON DÜZENİ" if page == "duzen" else UI.upper(part[1]))
	_hint.text = "Sıra kaydedilir, yarın da böyle başlarsın.     E: kapat" if page == "duzen" else "Para trenin kasasından çıkar.     E: kapat"
	_state.visible = page != "duzen"
	_money.visible = page != "duzen"
	if page == "duzen":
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
	var need: int = Loads.KW.keys().reduce(func(sum, f): return sum + (Loads.kw(f, owned) if not f in ["v3", "v4", "v5"] or owned.has({"v3": "vip", "v4": "bar", "v5": "otel"}[f]) else 0), 0)
	_state.text = "Tren %d ton, lokomotif %d ton çeker     Elektrik ihtiyacı %d kW, dinamo %d kW üretir" % [heavy, Loads.pull(owned), need, Loads.power(owned)]
	_state.add_theme_color_override("font_color", Color(0.65, 0.95, 0.7) if heavy <= Loads.pull(owned) and need <= Loads.power(owned) else Color(1.0, 0.65, 0.45))
	var state := "%s|%s|%s|%s" % [page, day.cash, owned, shut]
	if state == _shown:
		return
	_shown = state
	for child in _cards.get_children():
		child.queue_free()
	if page == "":
		_home_page(owned)
		return
	for group: Array in part[4]:
		var column := UI.vbox(_cards, 8)
		var head := UI.panel(column, part[3], Color.TRANSPARENT, 8)
		head.custom_minimum_size = Vector2(268, 0)
		var row := UI.hbox(head, 10)
		picture(row, group[0], 40)
		var names := UI.vbox(row, 0)
		UI.label(names, group[1], 20, Color(1.0, 0.93, 0.75))
		UI.label(names, group[2], 14, Color(1, 1, 1, 0.65))
		for item: Array in Upgrades.sorted(group):
			_card(column, item, owned, shut)


## Ana sayfa: dört bölüm ve altta vagon düzeni.
func _home_page(owned: Array) -> void:
	var box := UI.vbox(_cards, 16)
	var row := UI.hbox(box, 16)
	for part: Array in Upgrades.CATALOGUE:
		var items: Array = []
		for group: Array in part[4]:
			items.append_array(group[3])
		var have: int = items.filter(func(item): return owned.has(item[0])).size()
		var tile := UI.button(row, "", show_page.bind(part[0]), part[3])
		tile.name = "Bolum_" + part[0]
		tile.custom_minimum_size = Vector2(262, 260)
		var inside := VBoxContainer.new()
		inside.set_anchors_preset(Control.PRESET_FULL_RECT)
		inside.alignment = BoxContainer.ALIGNMENT_CENTER
		inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inside.add_theme_constant_override("separation", 6)
		tile.add_child(inside)
		picture(inside, part[0], 104)
		UI.label(inside, part[1], 28, Color(1.0, 0.93, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
		UI.label(inside, part[2], 15, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
		UI.label(inside, "%d / %d trende" % [have, items.size()], 15, Color(0.6, 1.0, 0.65) if have == items.size() else Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER)
	var order := UI.button(box, "", show_page.bind("duzen"), Color(0.16, 0.3, 0.42))
	order.name = "Duzen"
	order.custom_minimum_size = Vector2(0, 62)
	var line := HBoxContainer.new()
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 14)
	order.add_child(line)
	picture(line, "sira", 34)
	var word := UI.label(line, "Vagon düzeni: vagonların sırasını değiştir", 21, Color(1.0, 0.93, 0.75))
	word.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _card(column: Control, item: Array, owned: Array, shut: String) -> void:
	var id: String = item[0]
	var have: bool = owned.has(id)
	var why := Upgrades.why_not(id, owned, day.cash)
	var card := UI.panel(column, Color(0.12, 0.2, 0.14) if have else Color(0.17, 0.15, 0.13), Color.TRANSPARENT, 6)
	card.custom_minimum_size = Vector2(268, 0)
	var box := UI.vbox(card, 2)
	var top := UI.hbox(box, 6)
	var name := UI.label(top, item[1], 18 if str(item[1]).length() < 18 else 14, Color(1.0, 0.93, 0.75))
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if have:
		UI.label(top, "TRENDE", 15, Color(0.5, 1.0, 0.55))
	else:
		var b := UI.button(top, "%d kr" % item[3], func(): picked.emit(id), Color(0.5, 0.32, 0.08))
		b.custom_minimum_size = Vector2(84, 30)
		b.add_theme_font_size_override("font_size", 17)
		b.disabled = why != "" or shut != ""
	UI.text(box, item[2], 15, PALE, 250)
	var what := Loads.effect(id)
	if what != "":
		UI.text(box, what, 14, Color(0.6, 0.85, 1.0), 250)
	if why != "" and not have and not why.begins_with("Kasada"):      # parası yetmeyenin düğmesi zaten sönük
		UI.text(box, why, 14, Color(1.0, 0.68, 0.45), 250)


func _process(_delta: float) -> void:
	if is_open:
		_fill()
