extends Node

signal money_changed(amount: int)
signal stats_changed()
signal unlock_completed(unlock_id: String)
signal upgrade_purchased(upgrade_id: String)
signal camera_mode_changed(is_first_person: bool)

const SAVE_PATH := "user://pizzeria_save.json"

var money: int = 45
var pizzas_served: int = 0
var total_earned: int = 45
var sound_enabled: bool = true
var first_person_mode: bool = false

var unlocked: Dictionary = {
	"oven_2": false,
	"table_2": false,
	"table_3": false,
	"table_4": false,
	"helper_waiter": false,
	"helper_baker": false,
	"decor_vip": false,
}

var pad_paid: Dictionary = {}

var upgrades: Dictionary = {
	"speed": 1,
	"carry": 1,
	"oven": 1,
	"price": 1,
}

var _save_timer: float = 0.0
var _dirty: bool = false


func _ready() -> void:
	load_game()


func _process(delta: float) -> void:
	if _dirty:
		_save_timer += delta
		if _save_timer >= 4.0:
			_save_timer = 0.0
			_dirty = false
			save_game()


func get_move_speed() -> float:
	var lvl: int = int(upgrades.get("speed", 1))
	return 5.8 + float(lvl - 1) * 0.85


func get_max_carry() -> int:
	var lvl: int = int(upgrades.get("carry", 1))
	return 4 + (lvl - 1) * 2


func get_oven_bake_time() -> float:
	var lvl: int = int(upgrades.get("oven", 1))
	return maxf(0.85, 2.5 - float(lvl - 1) * 0.30)


func get_pizza_price() -> int:
	var lvl: int = int(upgrades.get("price", 1))
	var base: int = 12 + (lvl - 1) * 6
	if bool(unlocked.get("decor_vip", false)):
		base = int(round(float(base) * 1.35))
	return base


func get_upgrade_level(upgrade_id: String) -> int:
	return int(upgrades.get(upgrade_id, 1))


func get_upgrade_cost(upgrade_id: String) -> int:
	var lvl: int = get_upgrade_level(upgrade_id)
	match upgrade_id:
		"speed":
			return 45 + (lvl - 1) * 40
		"carry":
			return 55 + (lvl - 1) * 50
		"oven":
			return 65 + (lvl - 1) * 55
		"price":
			return 80 + (lvl - 1) * 70
		_:
			return 50


func add_money(amount: int) -> void:
	if amount <= 0:
		return
	money += amount
	total_earned += amount
	_dirty = true
	money_changed.emit(money)


func spend_money(amount: int) -> bool:
	if amount <= 0 or money < amount:
		return false
	money -= amount
	_dirty = true
	money_changed.emit(money)
	return true


func record_served(count: int = 1) -> void:
	pizzas_served += count
	_dirty = true
	stats_changed.emit()


func is_unlocked(unlock_id: String) -> bool:
	return bool(unlocked.get(unlock_id, false))


func complete_unlock(unlock_id: String) -> void:
	unlocked[unlock_id] = true
	pad_paid.erase(unlock_id)
	save_game()
	unlock_completed.emit(unlock_id)


func buy_upgrade(upgrade_id: String) -> bool:
	var lvl: int = get_upgrade_level(upgrade_id)
	if lvl >= 10:
		return false
	var cost: int = get_upgrade_cost(upgrade_id)
	if not spend_money(cost):
		return false
	upgrades[upgrade_id] = lvl + 1
	save_game()
	upgrade_purchased.emit(upgrade_id)
	stats_changed.emit()
	return true


func toggle_camera_mode() -> void:
	first_person_mode = not first_person_mode
	camera_mode_changed.emit(first_person_mode)


func reset_save() -> void:
	money = 45
	pizzas_served = 0
	total_earned = 45
	pad_paid.clear()
	for k in unlocked.keys():
		unlocked[k] = false
	for k in upgrades.keys():
		upgrades[k] = 1
	save_game()
	money_changed.emit(money)
	stats_changed.emit()


func save_game() -> void:
	var data: Dictionary = {
		"money": money,
		"pizzas_served": pizzas_served,
		"total_earned": total_earned,
		"sound_enabled": sound_enabled,
		"unlocked": unlocked,
		"pad_paid": pad_paid,
		"upgrades": upgrades,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
		file.close()


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		return
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	money = int(data.get("money", 45))
	pizzas_served = int(data.get("pizzas_served", 0))
	total_earned = int(data.get("total_earned", money))
	sound_enabled = bool(data.get("sound_enabled", true))
	var saved_unlocks: Variant = data.get("unlocked", {})
	if typeof(saved_unlocks) == TYPE_DICTIONARY:
		for k in unlocked.keys():
			if saved_unlocks.has(k):
				unlocked[k] = bool(saved_unlocks[k])
	var saved_paid: Variant = data.get("pad_paid", {})
	if typeof(saved_paid) == TYPE_DICTIONARY:
		pad_paid = saved_paid.duplicate()
	var saved_up: Variant = data.get("upgrades", {})
	if typeof(saved_up) == TYPE_DICTIONARY:
		for k in upgrades.keys():
			if saved_up.has(k):
				upgrades[k] = maxi(1, int(saved_up[k]))
