extends TestCase

const TONIC := "res://addons/godot_jrpg/demo/items/tonic.tres"
const BOOTS := "res://addons/godot_jrpg/demo/items/swift_boots.tres"
const CHARACTERS := "res://addons/godot_jrpg/demo/actors/%s.tres"

func make_party(names: Array, max_active: int = 4) -> Party:
	var party := Party.new()
	party.max_active = max_active
	party.inventory = Inventory.new()
	for file: String in names:
		party.players.append(load(CHARACTERS % file))
	var copy := party.create_runtime_copy()
	for player in copy.get_members():
		player.fill_up()
	return copy

func get_names(players: Array[Player]) -> Array:
	return players.map(func(player: Player): return player.definition_path.get_file().get_basename())

# --- Shop ---
func test_buying() -> void:
	var shop := Shop.new()
	var party := make_party(["knight"])
	var tonic: Item = load(TONIC)
	party.money = tonic.price * 3 + 1
	check_eq(shop.get_max_buy(party, tonic), 3, "what the money pays")
	check(not shop.buy(party, tonic, 4), "not more than that")
	check(not shop.buy(party, tonic, 0), "not nothing")
	check(shop.buy(party, tonic, 3), "three")
	check_eq([party.money, party.inventory.get_amount(tonic)], [1, 3], "money and tonics")
	party.money = 1000000
	check_eq(shop.get_max_buy(party, tonic), Shop.MAX_AMOUNT - 3, "what they can carry")

func test_selling() -> void:
	var shop := Shop.new()
	var party := make_party(["knight"])
	var boots: ItemEquippable = load(BOOTS)
	party.inventory.add_item(boots, 2)
	check(not shop.sell(party, boots, 3), "not more than they have")
	check(shop.sell(party, boots, 2), "both")
	check_eq([party.money, party.inventory.get_amount(boots)], [boots.price, 0], "half of the price for each")
	var key := boots.duplicate() as ItemEquippable
	key.is_key = true
	party.inventory.add_item(key)
	check_eq(shop.get_max_sell(party, key), 0, "key things can't be sold")
	shop.sell_rate = 0.0
	check(not shop.can_sell(boots), "a merchant who doesn't buy")

func test_buying_and_selling_never_makes_money() -> void:
	var shop := Shop.new()
	for price in 10:
		var item := Item.new()
		item.price = price
		check(shop.get_sell_price(item) <= shop.get_buy_price(item), "price %d" % price)

# --- Members ---
func test_who_does_not_fit_waits() -> void:
	var party := make_party(["knight", "barbarian", "mage"], 2)
	check_eq([get_names(party.players), get_names(party.reserve)], [["knight", "barbarian"], ["mage"]], "a big starting party")
	check(party.join(load(CHARACTERS % "rogue")) != null, "someone joins")
	check_eq(get_names(party.reserve), ["mage", "rogue"], "and waits")
	check(party.join(load(CHARACTERS % "rogue")) == null, "nobody joins twice")

func test_who_left_comes_back_the_same() -> void:
	var party := make_party(["knight", "mage"])
	var mage := party.players[1]
	mage.add_xp(5000)
	var level := mage.level
	check(level > 1 and party.leave(load(CHARACTERS % "mage")), "the mage leaves")
	check_eq(get_names(party.players), ["knight"], "who stays")
	check(not party.leave(load(CHARACTERS % "knight")), "the last one can't leave")
	mage.current_hp = 1
	check_eq(party.join(load(CHARACTERS % "mage"), 1), mage, "the same mage")
	check_eq([mage.level, mage.current_hp], [level, mage.get_max_hp()], "with the level, and rested")

func test_new_members_catch_up() -> void:
	var party := make_party(["knight"])
	var rogue := party.join(load(CHARACTERS % "rogue"), 5)
	check_eq(rogue.level, 5, "level")
	check(rogue.get_max_hp() > make_party(["rogue"]).players[0].get_max_hp(), "and the stats of that level")

func test_equipment_can_stay() -> void:
	var party := make_party(["knight", "barbarian"])
	var axe := party.players[1].equip.weapon.item
	check(axe != null and party.leave(load(CHARACTERS % "barbarian"), true), "the barbarian leaves")
	check(party.inventory.get_amount(axe) > 0, "the weapon stays")
	check_eq(party.away[0].equip.weapon.item, null, "they don't have it")

func test_someone_standing_always_fights() -> void:
	var party := make_party(["knight", "barbarian", "mage"], 2)
	party.players[1].current_hp = 0
	party.players[1].die()
	check(not party.arrange([party.players[1]], [party.players[0], party.reserve[0]]), "nobody would be standing")
	check_eq(get_names(party.players), ["knight", "barbarian"], "nothing changed")
	check(party.leave(load(CHARACTERS % "knight")), "the knight leaves")
	check(party.players.any(func(player: Player): return player.is_alive()), "the mage takes the place")
	check_eq(party.get_members().size(), 2, "nobody is lost")

func test_who_waits_gets_part_of_the_xp() -> void:
	var party := make_party(["knight", "mage"], 1)
	var settings: BattleSettings = load("res://addons/godot_jrpg/demo/battle/road_1.tres")
	var engine := BattleEngine.new(settings, party, HeadlessPresenter.new(), 1)
	engine.enemies[0].xp = 4
	for player in party.get_members():
		player.xp = 0
		player.xp_formula = load(CHARACTERS % "knight").xp_formula
	for i in range(1, engine.enemies.size()):
		engine.enemies[i].xp = 0
	engine.give_rewards()
	check_eq([party.players[0].xp, party.reserve[0].xp], [4, 2], "xp")
	var growths := engine.events.filter(func(event: BattleEvent): return event.type == BattleEvent.Type.XP_EARNED)[0].growths as Array[BattleGrowth]
	check_eq(growths.map(func(growth: BattleGrowth): return [growth.player, growth.xp]), [[party.players[0], 4], [party.reserve[0], 2]], "for the screen")

func test_a_growth_remembers_how_it_was() -> void:
	var player := make_party(["knight"]).players[0]
	var old_hp := player.get_max_hp()
	var needed := player.get_required_xp() - player.xp
	var growth := BattleGrowth.give(player, needed)
	check_eq([growth.level - growth.old_level, growth.progress], [1, 0.0], "a level, and an empty bar")
	check_eq([growth.old_stats["max_hp"], growth.stats["max_hp"]], [old_hp, player.get_max_hp()], "the HP before and after")
	check(growth.stats["max_hp"] > old_hp, "and it grew")

func test_save_keeps_everybody() -> void:
	var party := make_party(["knight", "barbarian", "mage", "rogue"], 2)
	party.leave(load(CHARACTERS % "rogue"))
	party.reserve[0].add_xp(5000)
	var save := SaveState.new()
	save.store_party(party)
	var loaded := save.restore_party(party)
	check_eq([get_names(loaded.players), get_names(loaded.reserve), get_names(loaded.away)],
			[["knight", "barbarian"], ["mage"], ["rogue"]], "places")
	check_eq([loaded.max_active, loaded.reserve[0].level], [2, party.reserve[0].level], "progress")

func test_saves_from_before_the_reserve_still_load() -> void:
	var save := SaveState.new()
	save.store_party(make_party(["knight", "mage"]))
	save.party_data.erase("reserve")
	save.party_data.erase("away")
	save.version = 3
	save.migrate()
	check_eq(save.version, SaveState.CURRENT_VERSION, "version")
	check_eq(get_names(save.restore_party(make_party(["knight"])).players), ["knight", "mage"], "members")
