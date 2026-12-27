extends CanvasLayer
## Harita masası: hattın şeması, trenin anlık yeri, bloklar ve makaslar.

const UI = preload("res://scripts/ui.gd")
const Data = preload("res://scripts/data.gd")

const PAPER := Color(0.86, 0.8, 0.62)
const LINE := Color(0.25, 0.2, 0.14)


## Haritanın kendisi (hem ekranda hem masanın üstündeki kâğıtta kullanılır).
class MapView extends Control:
	var day
	var small := false           # masadaki küçük kopya: yazısız

	func _init(the_day, side: float, is_small: bool = false) -> void:
		day = the_day
		small = is_small
		custom_minimum_size = Vector2(side, side)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## Hattaki noktanın kâğıttaki yeri. out: dışa doğru kaydırma (piksel).
	func spot(offset: float, out: float = 0.0) -> Vector2:
		var p: Vector3 = day.track.main_pos(offset)
		var flat := Vector2(p.x, p.z)
		return size / 2.0 + flat / 2650.0 * size.x * 0.35 + flat.normalized() * out

	func _arc(from: float, to: float, color: Color, width: float, line: int = -1) -> void:
		var points := PackedVector2Array()
		var n := 14
		for i in n + 1:
			var o := lerpf(from, to, i / float(n))
			var out: float = day.track.shift_at(o, line) / day.track.SIDE_SHIFT * size.x * 0.042 if line >= 0 else 0.0
			points.append(spot(o, out))
		draw_polyline(points, color, width, true)

	func _name(text: String, at: Vector2, font_size: int, color: Color) -> void:
		var font := get_theme_default_font()
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		draw_string(font, at + Vector2(-w.x / 2.0, font_size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

	func _draw() -> void:
		var track = day.track
		var k := size.x / 560.0
		draw_rect(Rect2(Vector2.ZERO, size), PAPER)
		for i in 9:      # kâğıt çizgileri
			var at := size.x * (i + 1) / 10.0
			draw_line(Vector2(at, 0), Vector2(at, size.y), PAPER.darkened(0.07), 1.0)
			draw_line(Vector2(0, at), Vector2(size.x, at), PAPER.darkened(0.07), 1.0)
		var here: int = track.block_of(day.train.distance)
		var total: int = track.LEG_BLOCKS * track.STATION_NAMES.size()
		var event: Dictionary = day.roads.event
		for block in total:
			var from: float = track.block_start(block)
			var line: int = track.side_of(block)
			var side: bool = line >= 0 and track.side_on[line]
			var color := LINE
			if line >= 0:
				_arc(from, from + track.block_length, Color(0.1, 0.45, 0.15) if side else LINE.lightened(0.35), (5.0 if side else 2.5) * k, line)
				if side:
					color = LINE.lightened(0.35)
				elif day.roads.marks[line]:      # işaretli ama daha çevrilmedi: kırmızı kalem
					_arc(from, from + track.block_length, Color(0.85, 0.35, 0.05), 4.0 * k, line)
					draw_arc(spot(from), 11.0 * k, 0, TAU, 24, Color(0.85, 0.35, 0.05), 3.0 * k, true)
			if block == here:
				color = Color(0.75, 0.12, 0.08) if not side else color
			_arc(from, from + track.block_length, color, (3.0 if side else 5.0) * k)
			var tick := spot(from)
			var out := (tick - size / 2.0).normalized()
			draw_line(tick - out * 6.0 * k, tick + out * 6.0 * k, LINE, 2.0 * k)
			if small:
				continue
			var mid: float = from + track.block_length / 2.0
			_name(track.block_name(block), spot(mid, -25.0), 13, Color(0.75, 0.12, 0.08) if block == here and not side else LINE)
			if line >= 0:
				_name(track.side_name(line), spot(mid, 41.0), 13, Color(0.1, 0.45, 0.15) if side else LINE.lightened(0.2))
		# Telsizin bildirdiği ateş bölgeleri: kırmızı kalemle taranır
		var zones: Array = []
		if not day.war.raid.is_empty() and day.war.raid.get("known", false):
			zones.append([day.war.raid["block"], "PUSU"])
		if event.get("type", "") == "hava" and event["known"]:
			zones.append([event["block"], "HAVA SALDIRISI"])
		for zone: Array in zones:
			var from: float = track.block_start(zone[0])
			_arc(from, from + track.block_length, Color(0.9, 0.04, 0.02, 0.33), 30.0 * k)
			_arc(from, from + track.block_length, Color(0.85, 0.03, 0.02), 6.0 * k)
			for i in 9:
				var o: float = from + track.block_length * (i + 0.5) / 9.0
				draw_line(spot(o, -14.0 * k), spot(o + 40.0, 14.0 * k), Color(0.85, 0.03, 0.02), 2.0 * k)
			if not small:
				_name(zone[1], spot(from + track.block_length / 2.0, -52.0), 15, Color(0.8, 0.03, 0.02))
		for i in track.stations.size():
			var at: Vector2 = spot(track.stations[i]["offset"])
			draw_circle(at, 9.0 * k, LINE)
			draw_circle(at, 5.0 * k, PAPER)
			if not small:
				var title := UI.upper(track.stations[i]["name"])
				if absf(at.x - size.x / 2.0) > size.x * 0.3:      # yan durakların adı işaretin yanına
					draw_string(get_theme_default_font(), at + Vector2(15, 4), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, LINE)
				else:
					_name(title, spot(track.stations[i]["offset"], 28.0), 16, LINE)
		if not event.is_empty() and event["known"] and event["type"] != "hava":
			var at := spot(event["at"])
			var red := Color(0.8, 0.05, 0.03)
			for d: Vector2 in [Vector2(9, 9), Vector2(9, -9)]:
				draw_line(at - d * k, at + d * k, red, 4.0 * k)
			if not small:
				_name(day.roads.TITLES[event["type"]], spot(event["at"], -52.0), 14, red)
		# Tren: yön oku ve yanıp sönen nokta
		var nose: float = day.train.distance
		var out_now: float = 0.0
		var line_now: int = track.side_of(here)
		if line_now >= 0 and track.side_on[line_now]:
			out_now = track.shift_at(nose, line_now) / track.SIDE_SHIFT * size.x * 0.042
		var p := spot(nose, out_now)
		var ahead := (spot(nose + 40.0) - spot(nose - 40.0)).normalized()
		var red_train := Color(0.85, 0.08, 0.05)
		draw_colored_polygon(PackedVector2Array([p + ahead * 14.0 * k, p + ahead.orthogonal() * 8.0 * k - ahead * 7.0 * k,
				p - ahead.orthogonal() * 8.0 * k - ahead * 7.0 * k]), red_train)
		draw_arc(p, (13.0 + 4.0 * sin(Time.get_ticks_msec() * 0.006)) * k, 0, TAU, 28, red_train, 2.0 * k, true)
		if not small:
			_name("ŞARK DEMİRYOLLARI", size / 2.0 + Vector2(0, -26), 20, LINE)
			_name("Karayel hattı", size / 2.0, 15, LINE)
			_name("Hız %d km/sa" % roundi(absf(day.train.speed) * 3.6), size / 2.0 + Vector2(0, 26), 15, red_train)


signal closed

var is_open := false
var day
var _root: Control
var _view: MapView
var _info: Label
var _switches: Array = []        # [düğme, sapma numarası]
var _radio_button: Button
var _table: SubViewport
var _table_view: MapView
var _refresh := 0.0
var _mouse_before := Input.MOUSE_MODE_VISIBLE


func setup(the_day) -> void:
	day = the_day
	layer = 5
	# Masanın üstündeki kâğıtta aynı harita canlı görünür
	_table = SubViewport.new()
	_table.size = Vector2i(384, 384)
	_table.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_table)
	_table_view = MapView.new(day, 384.0, true)
	_table.add_child(_table_view)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _table.get_texture()
	m.roughness = 0.95
	day.train.map_paper.material_override = m


func open() -> void:
	if is_open:
		return
	is_open = true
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
	var sheet := UI.panel(center, Color(0.24, 0.14, 0.07, 0.97), UI.INK, 16)
	var row := UI.hbox(sheet, 18)
	_view = MapView.new(day, 560.0)
	row.add_child(_view)
	var side := UI.vbox(row, 10)
	side.custom_minimum_size = Vector2(330, 0)
	UI.label(side, "HARİTA MASASI", 24, UI.PAPER)
	_info = UI.text(side, "", 17, UI.PAPER, 330)
	_info.custom_minimum_size.y = 190
	UI.label(side, "SAPMALAR (bu ayak): işaretle", 16, Color(1.0, 0.85, 0.4))
	_switches.clear()
	for line in day.track.side_blocks.size():
		if day.track.side_blocks[line] / day.track.LEG_BLOCKS != day.leg:
			continue
		var b := UI.button(side, "", _toggle.bind(line), Color(0.3, 0.24, 0.14))
		b.custom_minimum_size = Vector2(330, 46)
		_switches.append([b, line])
	_radio_button = UI.button(side, "3   Telsizi aç", _answer, Color(0.45, 0.2, 0.05))
	UI.button(side, "E   Masadan kalk", close, Color(0.25, 0.25, 0.27))
	_update_side()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.queue_free()
	_root = null
	_view = null
	_switches.clear()
	Input.mouse_mode = _mouse_before
	closed.emit()


func _toggle(line: int) -> void:
	day.roads.toggle_mark(line)
	_update_side()


## Klavye: 1 ve 2 makaslar, 3 telsiz.
func press(index: int) -> void:
	if index < _switches.size():
		_toggle(_switches[index][1])


func _answer() -> void:
	var before := _mouse_before
	close()
	Input.mouse_mode = before
	day.roads.answer()


func _update_side() -> void:
	var track = day.track
	var here: int = track.block_of(day.train.distance)
	var line: int = track.side_of(here)
	var now: String = track.side_name(line) if line >= 0 and track.side_on[line] else track.block_name(here)
	var next_line: int = track.side_of(here + 1 if here + 1 < 21 else 0)
	var next: String = track.side_name(next_line) if next_line >= 0 and track.side_on[next_line] else track.block_name(here + 1)
	var left: float = track.block_length - fposmod(day.train.distance - track.first_block, track.block_length)
	var text := "Şu an:  %s rayı\nSonraki:  %s   (%d m sonra)\nSıradaki durak:  %s\n" % [now, next, roundi(left), day.next_station()["name"]]
	var event: Dictionary = day.roads.event
	if not event.is_empty() and event["known"]:
		text += "\n⚠ %s: %s" % [track.block_name(event["block"]), day.roads.TITLES[event["type"]]]
		if event["line"] >= 0:
			text += "\nÇözüm: %s sapması. İşaretle, makasın önünde dur, inip kolu çevir." % track.side_name(event["line"])
	if not day.war.raid.is_empty() and day.war.raid.get("known", false):
		text += "\n⚠ %s: PUSU. Işıklar sönük, herkes yerde geçilecek." % track.block_name(day.war.raid["block"])
	if day.roads.calling and day.train.powered("kabin"):
		text += "\nTelsiz çağırıyor!"
	_info.text = text
	for i in _switches.size():
		var b: Button = _switches[i][0]
		var id: int = _switches[i][1]
		b.text = "%d   %s yerine %s:  %s" % [i + 1, track.block_name(track.side_blocks[id]), track.side_name(id), "MAKAS ÇEVRİLDİ" if track.side_on[id] else ("işaretli" if day.roads.marks[id] else "işaretle")]
		b.modulate = Color(0.7, 1.0, 0.7) if track.side_on[id] else (Color(1.0, 0.85, 0.5) if day.roads.marks[id] else Color.WHITE)
	_radio_button.visible = day.roads.calling and day.train.powered("kabin")


func update(delta: float) -> void:
	_refresh -= delta
	if is_open:
		_view.queue_redraw()
	if _refresh > 0.0:
		return
	_refresh = 0.5
	if is_open:
		_update_side()
	if day.player.pos.y < 12.0:
		_table_view.queue_redraw()
		_table.render_target_update_mode = SubViewport.UPDATE_ONCE
