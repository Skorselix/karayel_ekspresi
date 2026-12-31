extends CanvasLayer
## Ekrandaki göstergeler.

const UI = preload("res://scripts/ui.gd")
const Data = preload("res://scripts/data.gd")
const Draw = preload("res://scripts/drawings.gd")
const Papers = preload("res://scripts/papers.gd")

const DIM_FROM := 70.0          # can bunun altına inince ekran kararmaya başlar
const HELP := """W A S D : yürü     Shift : koş     C basılı : çömel     E ya da sol tık : kullan     Tab : yardım     O : grafik     Esc : ayarlar, ses
1 : tabanca (sol tık ateş, R şarjör)     2 3 4 : yanındaki eşyalar     Q : bırak     L : gaz lambası     K : emirler   N : gazete   B : ilanlar   J : defter
R / F : gaz     T / G : fren     düdük ipi (kabinde H) : durakta kapıları kapatır     V : dışarıdan bak     İlk yardım: sağ tık kendine, sol tık arkadaşına

KÜREK: kabinin arkasında asılı. Kömür atmak ve yoldaki kütüğü, taşı temizlemek için al, işin bitince Q ile as.
KÖMÜR: ocağın yanındaki saat %50–80 arası ideal. Azında elektrik düşer, %20 altında kesilir. Basınç kırmızıysa VANA ile boşalt.
ELEKTRİK: jeneratörün yanındaki tahtada kim kaç kW yiyor yazar. Yük üretimi geçerse şalter atar, birini kapat. KABİN kapalıysa interkom, yazıcı, telsiz ve megafon susar.
SERİ KATİL: kimse bakmazken öldürür. Cesedi incele, yolculara “Cinayet anında ne gördün?” diye sor, cevaplar defterine yazılır (J). İlandaki yüz izi değişmez.
YAKALAMA: tabancayla E “Eller yukarı!”, sonra E basılı kelepçele (hırsızı da). Direnirse çatışırsın. SAVAŞ KAÇAĞI freni çekip atlarsa in, silahla yaklaş, “Dur!” de, kelepçele, trene dön.
PUSU ve HAVA SALDIRISI: telsiz söyler, haritada kırmızıyla görünür. “Yere yatın” de, BÜTÜN ışıkları söndür, sen de C ile çömel.
DIŞ KAPILAR: E ile açılır, tren dururken inilir. Kalkınca peronda yine durursan perona da inebilirsin.
SÜVARİ: atlılara ve depoya girene ateş et, yeterince vurursan kaçarlar. Sonra in, sökük rayı onar.
SİPARİŞ: başının üstünde ne istediği ve kalan süre yazar, istediğini tepsisine koy. Vagon karanlıksa yiyemez, ödemez. Yiyince çöpü kalır: topla, depodaki kutuya at. Pislik ceza getirir. Yalnız VIP bahşiş verir: ne kadar çabuk, o kadar çok.
TEMİZLİK: vagonun sonunda solda hizmet dolabı, sağda tuvalet. Paspası al, kire bak, E. ATIK ya da SU lambası yanarsa durakta soldan in, hortumu lokomotifin altındaki kapağa tak.
HİKÂYE: üstünde sarı ! olanla konuş (E). İyiliğin ilerde sana döner. RÜŞVET alırsan adam yakalanınca cezası sana da kesilir.
OTEL: odada kalanların valizini masanın önünde aç, kayıtsız eski eser varsa sahibine sor. Temizse biletiyle aynı numaralı dolaba kilitle; inerken söylediği dolabı aç, valizini ver.
ODA SERVİSİ: resepsiyondaki telefon çalınca aç. Tepsiyle asansöre bin (tek kişilik), odaya ver. Asansör kalırsa kapısından yeniden çalıştır. Giden misafirin çarşafını yıka, yatağı yap.
MAKAS: haritada sapmayı işaretle, makas kolunun yanında dur, in, E basılı tutup kolu çevir.
ARIZA: kabindeki kırmızı lamba yerini söyler, parçanın üstünde ! belirir. CAMLAR kırılırsa tahta çak.
KASA: depo vagonunda. Şirket her gün 20 kr ekler. Kota iki kez kaçarsa maaşından kesilir, üçüncüde işten atılırsın.
CER ATÖLYESİ: Haydarpaşa garının içinde. Biriken parayla mutfak, lokomotif ve vagon alınır; yeni vagonun 4 cıvatasını sık. “Vagon düzeni”nden sırayı değiştir, vinç taşır.
GÜNDELİKÇİ: Haydarpaşa salonunda bekler, kalkmadan E ile tut. Temizlikçi siler, tekniker depodaki malzemeyle onarır, biletçi temize yeşil OK, şüphelendiğine kırmızı ! koyar (masum da olabilir).
AĞIRLIK: kabindeki seyir defterine bak. Lokomotifin çektiğini aşan tren çok yavaşlar. Yük işi perondaki memurdan alınır, vinç yükler.
MUTFAK: malzemeyi yerine götür, E: her yemeğin kendi küçük oyunu var. Köfte ve şişi çevir. Baklavayı fırından sonra şerbetle. Döner ocağı elektriklidir: yandaki düğmeden kapatırsan et yanmaz, somunla kes. PERSONEL sigortası kapalıysa buzdolabı ısınır.
VALİZLER: valiz vagonunda ara. Saklı bir şey bulursan sahibine “Valizindeki ne?” diye sor.
KOPARSA: dur, yönü GERİ yap, yavaşça yanaş, cıvataları tak. YANGIN: tüpü al, alevlere sık.
SON DURAK: trenden in, perondaki arabana bin. Herkes binince eve gidilir."""


## Telsiz çağrısı simgesi.
class RadioIcon extends Control:
	func _draw() -> void:
		var t := Time.get_ticks_msec() / 1000.0
		var amber := Color(1.0, 0.7, 0.2)
		draw_rect(Rect2(0, 0, 230, 74), Color(0.06, 0.07, 0.09, 0.82))
		draw_rect(Rect2(0, 0, 230, 74), amber, false, 2.0)
		draw_rect(Rect2(14, 28, 38, 34), amber)
		draw_line(Vector2(20, 28), Vector2(12, 8), amber, 3.0)
		draw_circle(Vector2(27, 45), 9, Color(0.1, 0.08, 0.05))
		for i in 3:
			draw_line(Vector2(41, 36 + i * 8), Vector2(48, 36 + i * 8), Color(0.1, 0.08, 0.05), 3.0)
			var lit := fmod(t * 2.0, 3.0) > i
			draw_arc(Vector2(56, 26), 9.0 + i * 8.0, -0.9, 0.5, 14, Color(amber, 1.0 if lit else 0.2), 3.0, true)
		var font := get_theme_default_font()
		draw_string(font, Vector2(96, 33), "TELSİZ", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
		draw_string(font, Vector2(96, 56), "harita masası", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, amber)


## Yakalanan ya da öldürülen arananın ilanındaki kırmızı çizik.
class Crossed extends Control:
	var word := ""

	func _init(the_word: String) -> void:
		word = the_word
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var red := Color(0.82, 0.04, 0.03, 0.9)
		draw_line(Vector2(4, 5), size - Vector2(4, 5), red, 6.0, true)
		draw_line(Vector2(size.x - 4, 5), Vector2(4, size.y - 5), red, 6.0, true)
		var font := get_theme_default_font()
		var w := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_set_transform(size / 2.0, -0.12)
		draw_rect(Rect2(-w / 2.0 - 8, -17, w + 16, 32), Color(0.9, 0.88, 0.8, 0.95))
		draw_rect(Rect2(-w / 2.0 - 8, -17, w + 16, 32), red, false, 3.0)
		draw_string(font, Vector2(-w / 2.0, 7), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, red)


var _top: HBoxContainer          # en üstte: can, kese, trenin kasası
var _money: Label
var _station: Label
var _dot: Label
var _prompt: Label
var _message: Label
var _warning: Label
var _help: PanelContainer
var _orders: Label
var _tray: Label
var _posters: VBoxContainer
var _poster_list: Array = []
var _dim: ColorRect              # can azaldıkça kararan ekran
var _dim_level := 0.0
var _kitchen: Label
var _health: ProgressBar
var _radio: RadioIcon
var _ammo: Label
var _flash: ColorRect
var _black: ColorRect
var _slot_row: HBoxContainer
var _slot_boxes: Array = []      # [kutu, ad, adet]
var _slots_shown: Array = []
var _message_time := 0.0
var _flash_time := 0.0


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(0.7, 0.0, 0.0, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)

	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := Shader.new()
	shade.code = "shader_type canvas_item; uniform float level = 0.0; void fragment() { float d = distance(UV, vec2(0.5)) * 1.42; float edge = smoothstep(1.05 - level * 1.15, 1.15 - level * 0.75, d); COLOR = vec4(0.03 * (1.0 - level), 0.0, 0.0, clamp(edge * min(level * 1.6, 1.0) + level * level * 0.72, 0.0, 0.97)); }"
	var dark := ShaderMaterial.new()
	dark.shader = shade
	_dim.material = dark
	_dim.visible = false
	root.add_child(_dim)

	_black = ColorRect.new()
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.color = Color(0, 0, 0, 0)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_black)

	_top = HBoxContainer.new()
	_top.position = Vector2(12, 8)
	_top.add_theme_constant_override("separation", 10)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_top)
	_label(_top, 13).text = "Can"
	_health = _bar(_top, Color(0.85, 0.2, 0.2))
	_health.value = 100.0
	_money = _label(_top, 13)
	_radio = RadioIcon.new()
	_radio.anchor_left = 1.0
	_radio.anchor_right = 1.0
	_radio.offset_left = -246
	_radio.offset_top = 262
	_radio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio.visible = false
	root.add_child(_radio)
	_station = _anchored(root, 1.0, 0.0, Vector2(-436, 16), Vector2(420, 90), 20)
	_station.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_orders = _anchored(root, 1.0, 0.0, Vector2(-436, 156), Vector2(420, 100), 16)
	_orders.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_orders.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
	_kitchen = _anchored(root, 0.0, 0.0, Vector2(20, 60), Vector2(330, 200), 16)
	_kitchen.add_theme_color_override("font_color", Color(0.75, 0.95, 1.0))
	var pocket := CanvasLayer.new()     # evrak ekranının da üstünde görünür
	pocket.layer = 6
	add_child(pocket)
	_posters = VBoxContainer.new()
	_posters.anchor_left = 1.0
	_posters.anchor_right = 1.0
	_posters.offset_left = -338
	_posters.offset_right = -18
	_posters.offset_top = 322
	_posters.add_theme_constant_override("separation", 6)
	_posters.visible = false
	pocket.add_child(_posters)
	_tray = _anchored(root, 0.0, 1.0, Vector2(16, -124), Vector2(345, 86), 17)
	_tray.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tray.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_ammo = _anchored(root, 1.0, 1.0, Vector2(-316, -44), Vector2(300, 30), 20)
	_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dot = _anchored(root, 0.5, 0.5, Vector2(-10, -16), Vector2(20, 30), 22)
	_dot.text = "•"
	_dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt = _anchored(root, 0.5, 0.5, Vector2(-350, 34), Vector2(700, 70), 20)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_constant_override("outline_size", 8)
	_warning = _anchored(root, 0.5, 0.0, Vector2(-300, 16), Vector2(600, 60), 21)
	_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
	_warning.add_theme_constant_override("outline_size", 8)
	_message = _anchored(root, 0.5, 1.0, Vector2(-430, -132), Vector2(860, 60), 19)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_theme_constant_override("outline_size", 8)
	var hint := _anchored(root, 0.0, 1.0, Vector2(16, -34), Vector2(200, 26), 15)
	hint.text = "Tab: bütün tuşlar"
	_slot_row = HBoxContainer.new()
	_slot_row.anchor_left = 0.5
	_slot_row.anchor_right = 0.5
	_slot_row.anchor_top = 1.0
	_slot_row.anchor_bottom = 1.0
	_slot_row.offset_left = -273
	_slot_row.offset_right = 273
	_slot_row.offset_top = -60
	_slot_row.offset_bottom = -8
	_slot_row.add_theme_constant_override("separation", 6)
	_slot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_slot_row)
	for i in 4:
		var slot := _panel(_slot_row)
		slot.custom_minimum_size = Vector2(132, 50)
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", -2)
		lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(lines)
		var title := _label(lines, 14)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var amount := _label(lines, 15)
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		amount.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
		_slot_boxes.append([slot, title, amount])

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	_help = _panel(center)
	(_help.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a = 0.93
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help.add_child(page)
	var parts := HELP.split("\n\n")
	var keys := _label(page, 15)
	keys.text = parts[0]
	keys.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 26)
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(columns)
	var lines := parts[1].split("\n")
	var half := 0
	var long := 0
	while long < parts[1].length() / 2:      # iki sütun eşit dolsun
		long += lines[half].length()
		half += 1
	for column: PackedStringArray in [lines.slice(0, half), lines.slice(half)]:
		var words := _label(columns, 14)
		words.custom_minimum_size = Vector2(595, 0)
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		words.text = "\n".join(column)
	_help.visible = false


func _panel(parent: Node) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.style(Color(0.06, 0.07, 0.09, 0.78), Color.TRANSPARENT, 12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _label(parent: Node, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _anchored(parent: Node, ax: float, ay: float, offset: Vector2, size: Vector2, font: int) -> Label:
	var l := _label(parent, font)
	l.anchor_left = ax
	l.anchor_right = ax
	l.anchor_top = ay
	l.anchor_bottom = ay
	l.offset_left = offset.x
	l.offset_top = offset.y
	l.offset_right = offset.x + size.x
	l.offset_bottom = offset.y + size.y
	return l


func _bar(parent: Node, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(120, 9)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)
	return bar


## Cepteki ilanlar: siyah beyaz fotoğraf, ad, suç.
func show_posters(list: Array, open: bool) -> void:
	_poster_list = list
	for child in _posters.get_children():
		_posters.remove_child(child)
		child.queue_free()
	for person: Dictionary in list:
		var card := UI.panel(_posters, Color(0.86, 0.84, 0.77), UI.INK, 8)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row := UI.hbox(card, 10)
		var frame := Control.new()
		frame.custom_minimum_size = Vector2(81, 99)
		row.add_child(frame)
		var photo := Draw.Portrait.new(person.get("photo", person["look"]))
		photo.scale = Vector2(0.75, 0.75)
		photo.material = UI.grey()
		frame.add_child(photo)
		var side := UI.vbox(row, 1)
		UI.label(side, "ARANIYOR", 12, UI.INK)
		UI.text(side, Papers.KINDS[person["kind"]]["title"], 18, UI.RED_INK, 190)
		UI.text(side, Papers.title(person), 15, UI.INK, 190)
		UI.text(side, person["crime"] if not person.get("secret", false) or person["caught"] != "" else person["crime"] + " • kılık değiştirmiş", 13, UI.INK, 190)
		if person["caught"] != "":
			card.add_child(Crossed.new(person["caught"]))
	_posters.visible = open and not list.is_empty()


## İlanlardan birinin durumu değişti: çizik hemen görünsün.
func redraw_posters(list: Array) -> void:
	show_posters(list, _posters.visible)


func toggle_posters(day) -> void:
	if day.posters.is_empty():
		show_message("Cebin boş. İlanlar interkomun altındaki yazıcıdan çıkar.")
		return
	show_posters(day.posters, not _posters.visible)


func toggle_help() -> void:
	_help.visible = not _help.visible


func hide_help() -> void:
	_help.visible = false


func show_message(text: String, seconds: float = 3.0) -> void:
	_message.text = text
	_message_time = seconds


## Kısa kararma (raylardan yürürken).
func blackout() -> void:
	_black.color.a = 1.6


func flash() -> void:
	_flash_time = 1.0


func refresh(delta: float, day) -> void:
	show_state(day.hud_state if day.guest else state_for(day, day.player), day.ui_open())
	_message_time -= delta
	if _message_time <= 0.0:
		_message.text = ""
	# Can azaldıkça çevre kararır; bayılınca neredeyse hiçbir şey görünmez
	var hp: float = _health.value if not day.player.down else -20.0
	var goal := clampf((DIM_FROM - hp) / DIM_FROM, 0.0, 1.0) * 0.8 if hp >= 0.0 else 0.97
	if hp >= 0.0 and hp < 30.0:
		goal += 0.05 * sin(Time.get_ticks_msec() * 0.006)      # kalp atışı
	_dim_level = move_toward(_dim_level, goal, delta * 0.8)
	_dim.visible = _dim_level > 0.01
	(_dim.material as ShaderMaterial).set_shader_parameter("level", _dim_level)
	_flash_time = maxf(_flash_time - delta, 0.0)
	_flash.color.a = _flash_time * 0.6
	_black.color.a = maxf(_black.color.a - delta * 1.3, 0.0)


## Bir oyuncunun ekranında yazacak her şey. Arkadaşlarınkini de oda sahibi hazırlar.
static func state_for(day, player) -> Dictionary:
	var train = day.train
	var out := {"radio": day.roads.calling and train.powered("kabin"), "hp": player.hp, "prompt": player.prompt, "orders": day.orders.summary() + day.hotel.summary(),
			"tray": player.tray_text(), "slots": player.slots_state()}
	var clock := ""
	if day.phase == "driving":
		var t := int(ceil(absf(day.time_left)))
		clock = ("Süre %d:%02d" if day.time_left >= 0.0 else "GECİKME %d:%02d") % [t / 60, t % 60]
	elif day.phase in ["ready", "leaving"] and not day.no_rush:
		var w := int(ceil(absf(day.wait_left)))
		clock = ("Kalkışa %d:%02d" if day.wait_left > 0.0 else "GEÇ KALKIŞ %d:%02d") % [w / 60, w % 60]
	out["money"] = "Kese %d kr     Tren kasası %d/%d kr" % [day.state.money, day.cash, day.quota]
	out["station"] = "%s%s\n%s" % [Data.date_text(day.day_data["date"]), "   •   " + clock if clock != "" else "", day.station_text]
	out["notes"] = ""      # arızalar kabindeki lambalarda, yemekler kendi üstünde görünür
	var ammo := ("R: şarjör değiştir" if player.ammo < player.AMMO and player.pocket["sarjor"] > 0 else "") if player.armed else ""
	if player.tube:
		ammo = "Yangın tüpü  •  %%%d" % roundi(maxf(player.tube_left, 0.0) / day.kitchen.TUBE_SECONDS * 100.0)
	if player.bleeding:
		ammo = "KANAMA!   " + ammo

	out["ammo"] = ammo
	var warning := ""
	if player.down:
		warning = "BAYILDIN!  Bir arkadaşın ilk yardım yapana kadar kalkamazsın"
	elif day.events.standoff == null and day.kitchen.fire <= 0.0 and day.players.any(func(p): return p.down):
		var name: String = day.players.filter(func(p): return p.down)[0].nick
		warning = "%s BAYGIN!  " % name + ("%d: ilk yardım, ona bakıp SOL TIK basılı" % player.slot_key("ilkyardim") if player.pocket["ilkyardim"] > 0 else "Depodan ilk yardım çantası getir")
	elif day.events.standoff != null:
		warning = "SİLAH!  %.1f sn   (1: tabanca, sol tık: ateş)" % maxf(day.events.standoff_left, 0.0)
	elif day.kitchen.fire > 0.0:
		warning = "YANGIN!  %%%d   (personel vagonu — tüpü al, söndür!)" % roundi(day.kitchen.fire)
	elif day.events.rampage != null:
		warning = "SERİ KATİL ATEŞ EDİYOR!  (%s)" % train.car_title(day.events.rampage.seat["car_no"])
		if day.events.aim_left < day.events.AIM_TIME:
			warning = "SANA NİŞAN ALIYOR!  %.1f sn   (1: tabanca, sol tık: ateş)" % day.events.aim_left
	elif player.healing > 0.0:
		warning = "Yaranı sarıyorsun...  %%%d" % roundi(player.healing / player.HEAL_TIME * 100.0)
	elif player.bleeding:
		warning = "KANAMAN VAR!  " + ("%d: ilk yardımı eline al, SAĞ TIK basılı tut" % player.slot_key("ilkyardim") if player.pocket["ilkyardim"] > 0 else "Depodan ilk yardım çantası al")
	elif day.riders.active():
		warning = day.riders.status()
	elif train.split >= 0:
		var behind: bool = player.pos.y > float(train.joints[train.split]["to"]) - 1.2
		if behind and train.gap_open(train.split):
			warning = "VAGONLAR KOPTU, arkada kaldın!  Geçitten öne yürü"
		elif train.touching or train.lag <= 0.05:
			warning = "Tamponlar değdi: kavramaya cıvata tak!  (%s)" % train.joints[train.split]["name"]
		else:
			warning = "VAGONLAR KOPTU: %d m geride.  Dur, yönü GERİ yap, yavaşça yanaş" % roundi(train.lag)
	elif train.pressure > train.RED_LINE:
		warning = "BASINÇ KIRMIZIDA!  %.1f bar — BUHAR VANASINI AÇ!" % train.pressure
	elif day.runaway.active() and day.events.held == null:
		warning = day.runaway.hint()
	elif not day.events.wounded.is_empty():
		warning = "YARALI YOLCU: %d sn  (ilk yardım: depo)" % ceili(day.events.wounded[0][1])
	elif day.roads.can_clear():
		warning = "YOL KAPALI  (kürekle in, yolu temizle)" if day.roads.needs_shovel() else "YOL KAPALI  (in, rayı onar)"
	elif day.events.held != null:
		warning = "TESLİM OLDU: E'yi basılı tut, kelepçele!  %.1f sn" % maxf(day.events.held_left, 0.0)
	elif not day.messages.is_empty() and train.powered("kabin") and fmod(Time.get_ticks_msec() / 1000.0, 1.2) < 0.8:
		warning = "İNTERKOM ÇALIYOR!  (lokomotif kabini, sol duvar)"
	elif not day.printed.is_empty():
		warning = "Yazıcıdan ilan çıktı (interkomun altı)"
	elif train.is_locked() and train.regulator > 0.05:
		warning = "Kapılar açık, tren bekliyor."
	elif train.firebox <= 0.0:
		warning = "Ateş söndü! Ocağa kömür at."
	elif train.regulator > 0.05 and train.brake > 0.5:
		warning = "Fren sıkılı! (G ile bırak)"
	elif train.regulator > 0.05 and train.pressure < 6.0:
		warning = "Basınç düşük, çekiş zayıf. Kömür at!"
	out["warning"] = warning
	return out


## Alttaki eşya kutuları.
func _show_slots(slots: Array) -> void:
	_slots_shown = slots
	for i in slots.size():
		var slot: Array = slots[i]
		var box: PanelContainer = _slot_boxes[i][0]
		box.add_theme_stylebox_override("panel", UI.style(Color(0.45, 0.3, 0.06, 0.92) if slot[2] else Color(0.06, 0.07, 0.09, 0.78),
				Color(1.0, 0.78, 0.3) if slot[2] else Color.TRANSPARENT, 5))
		box.modulate.a = 1.0 if slot[3] else 0.45
		(_slot_boxes[i][1] as Label).text = "%d  %s" % [i + 1, slot[0]]
		(_slot_boxes[i][2] as Label).text = slot[1]


func show_state(s: Dictionary, covered: bool) -> void:
	_top.visible = not covered
	_dot.visible = not covered
	_orders.visible = not covered
	_station.visible = not covered
	if not s.has("radio"):      # katılan: ilk tam paket daha gelmedi
		return
	_radio.visible = s["radio"] and not covered
	if _radio.visible:
		_radio.offset_top = maxf(262.0, 164.0 + _orders.get_line_count() * 26.0)      # uzun sipariş listesinin altına iner
		_radio.queue_redraw()
	_health.value = s["hp"]
	_money.text = s["money"]
	_station.text = s["station"]
	_prompt.text = "" if covered else s["prompt"]
	_orders.text = s["orders"]
	_kitchen.text = "" if covered else s["notes"]
	_tray.text = "" if covered else s["tray"]
	_ammo.text = s["ammo"]
	_slot_row.visible = not covered
	if s["slots"] != _slots_shown:
		_show_slots(s["slots"])
	_warning.text = s["warning"]
