extends SceneTree
## Yayından önceki kısa deneme: oyunu açar, günü başlatır.
func _initialize():
	var main = load("res://main.tscn").instantiate(); root.add_child(main)
	for i in 5: await process_frame
	main.new_game(); main.screens.press(0)
	for i in 3: await process_frame
	main.screens.press(0); main.screens.press(0)
	for i in 100: await process_frame
	print("OK ", main.day.phase, " ", main.day.track.length, " block ", main.day.track.block_length)
	quit()
