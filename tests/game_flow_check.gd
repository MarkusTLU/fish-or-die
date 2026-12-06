extends SceneTree
var failures := 0
func check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		failures += 1

func key(target: Node, character: String) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.unicode = character.unicode_at(0)
	target._input(event)

func capture(path: String) -> void:
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var title = load("res://scenes/title.tscn").instantiate()
	root.add_child(title)
	await process_frame
	var menu_music = title.get_node("MenuMusic")
	check(menu_music.playing and menu_music.stream.loop, "Menu music starts and loops")
	menu_music.seek(maxf(0.0, menu_music.stream.get_length() - 0.1))
	await create_timer(0.25).timeout
	check(menu_music.playing, "Menu music continues after the track ends")
	await capture("/tmp/fish-title.png")
	title.menu.get_child(3).pressed.emit()
	check(root.get_node("UIAudio").click.playing, "Buttons play click sound")
	check(menu_music.playing, "Music continues in controls screen")
	await process_frame
	await capture("/tmp/fish-help.png")
	title.hide_help()
	title.queue_free()
	await process_frame
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	await process_frame
	var hud = game.get_node("UI/DayHUD")
	var dock = game.get_node("DockView")
	var shop = game.get_node("UI/UpgradeStore")
	var boat = game.get_node("Paat")
	var typing = game.get_node("UI/FishingMinigame")
	var feedback = game.get_node("GameplayAudio")
	dock.kalur.can_move = true
	Input.action_press("ui_right")
	dock.kalur._process(0.1)
	feedback.walk_animation.frame = 1
	check(feedback.step.playing, "Walking animation plays footstep")
	Input.action_release("ui_right")
	feedback.step.stop()
	dock.paused = true
	feedback.walk_animation.frame = 3
	check(not feedback.step.playing, "Paused dock does not play footsteps")
	dock.paused = false
	hud.start_round()
	check(not hud.is_fishing(), "Cannot depart without accepting quota")
	await process_frame
	await capture("/tmp/fish-prompt-guide.png")
	dock.kalur.place_at(55)
	await process_frame
	await process_frame
	await capture("/tmp/fish-prompt-shop.png")
	dock.kalur.place_at(145)
	dock.open_dialogue()
	await process_frame
	await capture("/tmp/fish-dock.png")
	dock.accept_quota()
	# Base gear must provide a viable first quota even with the worst fish rolls.
	var catalog = load("res://scripts/fish_catalog.gd")
	for roll_index in range(1001):
		var species: Dictionary = catalog.roll_species(24.0, 0.0, float(roll_index) / 1000.0)
		check(species["value"] >= 10, "Deep casts never roll a fish below 10 gold")
	check(catalog.roll_species(4.0, 0.0, 0.0)["value"] == 5, "Shallow casts retain easy common fish")
	for zone in catalog.DEPTH_ZONES:
		boat.reset_fishing()
		boat.state = boat.State.IN_WATER
		boat.depth = maxf(4.0, zone["start"])
		boat.update_bite_chance(zone["max_wait"] - 0.01, 1.0)
		check(boat.state == boat.State.IN_WATER, "Failed rolls wait until the zone limit")
		boat.update_bite_chance(0.02, 1.0)
		check(boat.state == boat.State.BITE, "Every zone guarantees a bite at its wait limit")
	boat.reset_fishing()
	boat.state = boat.State.IN_WATER
	boat.depth = 4.0
	boat.update_bite_chance(1.0, 0.6)
	check(boat.state == boat.State.BITE, "Shallows have frequent bites")
	boat.reset_fishing()
	boat.state = boat.State.IN_WATER
	boat.depth = 24.0
	boat.update_bite_chance(1.0, 0.6)
	check(boat.state == boat.State.IN_WATER, "Deep water has lower bite chance")
	boat.attract_fish()
	for tap in range(20):
		boat.attract_fish()
	check(is_equal_approx(boat.lure_bonus, 0.125), "Rapid taps respect lure cooldown")
	boat.update_bite_chance(0.3, 1.0)
	boat.attract_fish()
	check(is_equal_approx(boat.lure_bonus, 0.25), "Optional lure bonus is capped")
	boat.update_bite_chance(0.71, 0.5)
	check(boat.state == boat.State.BITE, "Optional lure improves the next bite roll")
	boat.reset_fishing()
	boat.state = boat.State.IN_WATER
	boat.depth = 4.0
	boat.update_bite_chance(2.9, 1.0)
	boat.depth = 24.0
	boat.update_bite_chance(0.1, 1.0)
	check(is_equal_approx(boat.bite_elapsed, 0.1), "Switching zones cannot bank a shallow wait for a deep fish")
	boat.depth = 30.0
	boat.update_bite_chance(0.1, 1.0)
	check(is_equal_approx(boat.bite_elapsed, 0.2), "Movement within a zone gives no timing bonus")
	boat.reset_fishing()
	check(InputMap.has_action("attract_fish"), "Optional lure has an input action")
	var held_lure := InputEventKey.new()
	held_lure.physical_keycode = KEY_F
	held_lure.pressed = true
	held_lure.echo = true
	check(not held_lure.is_action_pressed("attract_fish"), "Held-key repeat cannot trigger lure taps")
	# Ten common fish can cover the first quota without using the optional lure.
	var common_catch_seconds := 3.0 + 0.87 + 1.1 * 1.3 + 0.8 + 2.8 + 4.0 * 0.34
	check(common_catch_seconds * 10.0 + 10.0 < hud.day_length_seconds, "Shallow common catches can cover the first quota without lure taps")
	# Five deep catches cover 50 gold even allowing the entire longest typing timer.
	var worst_catch_seconds := 6.0 + 0.87 + 1.1 * 1.3 + 0.8 + 2.8 + 23.0 * 0.34
	check(worst_catch_seconds * 5.0 + 10.0 < hud.day_length_seconds, "First quota has time for five minimum-value deep fish and travel")
	hud.open_shop()
	shop.award_coins(360)
	for item in shop.ITEMS:
		shop.purchase(item)
	check(boat.max_depth == 65.0 and boat.speed == 60.0, "Depth and reel upgrades")
	check(shop.coins == 60, "Purchase accounting")
	check(feedback.coin.playing, "Successful purchases play coin sound")
	shop.purchase(shop.ITEMS[0])
	check(shop.coins == 60 and boat.max_depth == 65.0, "Owned upgrades cannot charge or stack twice")
	check(shop.catch_count(0.03) == 2 and shop.catch_count(0.1) == 1, "Double hook outcomes")
	shop.award_coins(575)
	for i in 3:
		for item in shop.ITEMS:
			shop.purchase(item)
	check(shop.coins == 0 and boat.speed == 100.0 and is_equal_approx(boat.reel_duration, 1.1 * 0.7), "Quick Reel levels set speed from base")
	check(shop.typing_bonus() == 3.0 and shop.catch_count(0.14) == 2 and shop.catch_count(0.16) == 1, "Sharper and Double Hook level 3")
	check(is_equal_approx(shop.rarity_bonus(), 0.3 + (0.25 if hud.rounds_survived >= 3 else 0.0)), "Salvage Hook level 3")
	check(shop.card_buttons["Quick Reel"].text == "MAX" and shop.card_buttons["Deep Line"].text == "OWNED", "Maxed cards are locked")
	await process_frame
	await capture("/tmp/fish-shop.png")
	hud.close_shop()
	hud.start_round()
	check(hud.is_fishing(), "Accepted quota permits departure")
	var presence = game.get_node("KrakenPresence")
	presence.show_shadow(1.0)
	presence.shadow_x = 110.0
	presence.shadow_age = presence.shadow_duration * 0.5
	presence.queue_redraw()
	await capture("/tmp/fish-lake-tentacles.png")
	for arm in range(5):
		for point in presence.dock_arm_points(arm, presence.time):
			check(point.y - 3.0 > presence.water.surface_y + 1.0, "Lake tentacles stay fully submerged")
			check(point.x > 230.0, "Lake tentacles stay under the dock")
	await process_frame
	await capture("/tmp/fish-prompt-dock.png")
	boat.bite_chance = 1.0
	boat.bite_cooldown = 0.0
	boat.bite_zone = catalog.depth_zone(boat.depth)["name"]
	boat.bite_elapsed = 100.0
	boat.update_bite_chance(0.01, 0.0)
	check(boat.state == boat.State.BITE and feedback.bite.playing, "Bite plays sound")
	boat._process(boat.STRIKE_WINDOW + 0.01)
	check(boat.state == boat.State.IN_WATER and boat.target_fish == null, "Missed strike releases the fish")
	boat.reset_fishing()
	boat.state = boat.State.MINIGAME
	var fish := Sprite2D.new()
	fish.texture = load("res://art/kalad/sardiin.png")
	boat.hook.add_child(fish)
	boat.target_fish = fish
	typing.start_game(fish)
	check(is_equal_approx(typing.time_limit, 2.8 + shop.typing_bonus() + typing.target_text.length() * 0.34), "Sharper Hook extends timer")
	typing.target_text = "Bait Net"
	key(typing, "b")
	check(feedback.wrong.playing, "Incorrect character plays wrong sound")
	check(typing.typed_text.is_empty() and typing.mistake_flash > 0.0, "Wrong case is rejected")
	key(typing, "B")
	check(feedback.correct.playing and not feedback.wrong.playing, "Correct character plays quiet feedback")
	key(typing, "a")
	await capture("/tmp/fish-typing.png")
	for character in "it Net":
		key(typing, character)
	check(not typing.active and hud.bucket_count >= 1 and hud.catch_value >= 5, "Exact phrase catches and banks fish")
	check(feedback.reel.playing and feedback.reel.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "Retrieval plays reel sound once")
	boat.finish_reeling()
	check(not feedback.reel.playing, "Reel stops with retrieval")
	boat.start_reeling()
	boat.reset_fishing()
	check(not feedback.reel.playing, "Round transition cancels reel sound")
	var quota_events := [0]
	hud.quota_reached.connect(func() -> void: quota_events[0] += 1)
	hud.record_catch(hud.quota - hud.catch_value)
	check(feedback.quota.playing and quota_events[0] == 1, "Quota crossing plays sound")
	hud.record_catch(5)
	check(quota_events[0] == 1, "Further catches do not repeat quota sound")
	hud.time_remaining = 0.0
	hud._process(0.01)
	check(hud.rounds_survived == 1 and shop.coins >= 50 and not dock.quota_accepted, "Timeout sells qualifying catch; next quota requires acceptance")
	check(presence.shadow_duration == 0.0, "Tentacles clear when returning to dock")
	check(feedback.coin.playing, "Selling catch plays coin sound")
	dock.accept_quota()
	hud.start_round()
	boat.state = boat.State.MINIGAME
	fish = Sprite2D.new()
	fish.texture = load("res://art/kalad/sardiin.png")
	boat.hook.add_child(fish)
	boat.target_fish = fish
	typing.start_game(fish)
	typing.time_remaining = 0.0
	typing._process(0.01)
	check(not typing.active and boat.state == boat.State.IN_WATER and hud.catch_value == 0, "Typing timeout releases fish without reward")
	hud.time_remaining = 0.0
	hud._process(0.01)
	check(hud.phase == hud.Phase.GAME_OVER, "Unmet quota ends run")
	var death = game.get_node("KrakenDeath")
	var loss_overlay = game.get_node("UI/GameOverOverlay")
	var boat_start_y: float = boat.position.y
	for visual_name in ["PaadiPilt", "Kalur", "Ong", "Konks", "Tamiil"]:
		check(boat.get_node(visual_name).material == death.material, "Boat and fisherman share tentacle water effect")
	check(not loss_overlay.get_child(0).visible, "Results remain hidden during attack")
	await create_timer(1.2).timeout
	await capture("/tmp/fish-death-grab.png")
	check(loss_overlay.color.a > 0.3 and loss_overlay.color.a < 1.0, "Scene dims while tentacles grab")
	await create_timer(1.0).timeout
	await capture("/tmp/fish-death-pull.png")
	check(boat.position.y > boat_start_y + 20.0, "Tentacles drag the boat down")
	await death.finished
	await process_frame
	check(loss_overlay.get_child(0).visible and boat.modulate.a == 0.0, "Results appear after boat disappears")
	await capture("/tmp/fish-gameover.png")
	hud.restart_run()
	await process_frame
	await process_frame
	game = current_scene
	hud = game.get_node("UI/DayHUD")
	dock = game.get_node("DockView")
	shop = game.get_node("UI/UpgradeStore")
	check(hud.day_number == 1 and shop.coins == 0 and not dock.quota_accepted, "Retry resets progression and upgrades")
	dock.accept_quota()
	hud.start_round()
	hud.end_run()
	await game.get_node("KrakenDeath").finished
	await process_frame
	var overlay = game.get_node("UI").get_child(-1)
	var title_button = overlay.get_child(0).get_child(-1)
	title_button.pressed.emit()
	await process_frame
	await process_frame
	check(current_scene.name == "TitleScreen", "Game over returns to title")
	check(current_scene.get_node("MenuMusic").playing, "Music restarts on return to title")
	current_scene.start_game()
	await process_frame
	await process_frame
	check(current_scene.name == "Main", "Play button starts game")
	current_scene.queue_free()
	await process_frame
	print("FLOW CHECK: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(failures)
