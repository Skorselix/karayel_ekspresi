extends CanvasLayer
## Seyir defteri: trenin ağırlık ve elektrik hesabı, yüklü iş. Kabindeki rahlede durur.

const UI = preload("res://scripts/ui.gd")
const Loads = preload("res://scripts/loads.gd")
const Upgrades = preload("res://scripts/upgrades.gd")
const PAGE := Color(0.9, 0.85, 0.7)
const GOOD := Color(0.1, 0.38, 0.14)

signal closed

var is_open := false
var day
var _root: Control
var _shown := 0
var _mouse_before := Input.MOUSE_MODE_VISIBLE


func setup(the_day) -> void:
	day = the_day
	layer = 5


func open() -> void:
	if is_open:
		return
	is_open = true
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()


func _print() -> int:
	var t = day.train
	return hash([t.owned, t.fuses, t.cargo, t.wagon_ids(), roundi(t.output()), day.job])


func _row(box: Node, name: String, value: String, color: Color = UI.INK, size: int = 16) -> void:
	var row := UI.hbox(box, 8)
	var l := UI.label(row, name, size, color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.label(row, value, size, color, HORIZONTAL_ALIGNMENT_RIGHT)


func _page(row: Node, title: String) -> VBoxContainer:
	var box := UI.vbox(UI.panel(row, PAGE, Color.TRANSPARENT, 14), 2)
	box.custom_minimum_size = Vector2(390, 520)
	UI.label(box, title, 20, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box)
	return box


func _build() -> void:
	if _root != null:
		_root.queue_free()
	_shown = _print()
	var train = day.train
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var all := UI.vbox(UI.panel(center, Color(0.27, 0.13, 0.07, 0.98), UI.INK, 12), 8)
	var row := UI.hbox(all, 8)

	# Sol sayfa: ağırlık
	var left := _page(row, "AĞIRLIK VE ÇEKİŞ")
	var lines: Array = Loads.weights(train.owned, train.wagon_ids(), train.cargo.get("weight", 0))
	for line: Array in lines:
		_row(left, line[0], "%d ton" % line[1])
	UI.rule(left)
	var heavy := Loads.total(lines)
	var pull := Loads.pull(train.owned)
	_row(left, "Trenin toplamı", "%d ton" % heavy, UI.INK, 18)
	UI.label(left, "", 6)
	_row(left, "Lokomotif", "%d ton çeker" % Loads.PULL)
	for id: String in Loads.PULL_MORE:
		if train.owned.has(id):
			_row(left, str(Upgrades.info(id)[1]), "+%d ton" % Loads.PULL_MORE[id])
	_row(left, "Toplam çekiş", "%d ton" % pull, UI.INK, 18)
	UI.rule(left)
	var spare := pull - heavy
	UI.text(left, ("%d ton daha çekebiliriz." % spare if spare > 0 else "Tam sınırda: bir vagon daha takılırsa tren ağırlaşır.") if spare >= 0 else "%d ton FAZLA: tren ağır ilerler, çok kömür yakar. Lokomotifi güçlendir ya da yükü bırak." % -spare,
			17, GOOD if spare >= 0 else UI.RED_INK, 360)

	# Sağ sayfa: elektrik
	var right := _page(row, "ELEKTRİK")
	for info: Array in train.FUSES:
		if train.fuses.has(info[0]):
			var on: bool = train.fuses[info[0]]
			_row(right, info[1], ("%d kW" if on else "%d kW (kapalı)") % Loads.kw(info[0], train.owned), UI.INK if on else Color(0.5, 0.45, 0.38))
	UI.rule(right)
	var need: int = train.demand()
	var out: float = train.output()
	_row(right, "Açık olanların istediği", "%d kW" % need, UI.INK, 18)
	UI.label(right, "", 6)
	_row(right, "Dinamo (ocak doluyken)", "%d kW" % Loads.power(train.owned))
	_row(right, "Şu an ürettiği", "%d kW" % roundi(out), UI.INK, 18)
	UI.rule(right)
	UI.text(right, "Elektrik yetiyor." if need <= out + 0.05 else ("Elektrik yok: ocağa kömür at." if out <= 0.0 else "%d kW EKSİK: sigortalar atar. Önemsiz olanları kapat ya da dinamo al." % ceili(need - out)),
			17, GOOD if need <= out + 0.05 else UI.RED_INK, 360)
	UI.rule(right)
	UI.label(right, "YÜK", 17, UI.INK)
	if train.cargo.is_empty():
		UI.text(right, "Üstümüzde teslimat yok." if train.has_wagon("yuk") else "Yük vagonumuz yok. Cer Atölyesi'nde satılıyor.", 15, UI.INK, 360)
	else:
		UI.text(right, "%s, %d ton → %s, %d kr%s" % [train.cargo["name"], train.cargo["weight"], day.job.get("place", ""), day.job.get("pay", 0), "   (hasarlı, yarı ücret)" if day.job.get("hurt", false) else ""], 16, UI.INK, 360)
	UI.button(all, "E   Kapat", close, Color(0.28, 0.2, 0.12))


func update() -> void:
	if is_open and _print() != _shown:
		_build()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.queue_free()
	_root = null
	Input.mouse_mode = _mouse_before
	closed.emit()
