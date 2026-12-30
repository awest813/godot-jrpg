## How near the hero is to everybody. [code]GameManager.bonds[/code] is the one of the game being played.
##
## Where a [Bond] is expected, the name of its file or of the person works too. This is for the dialogues:
## [code]if GameManager.bonds.get_level("lyra") >= 2[/code]
class_name BondLog extends RefCounted

class Entry:
	var points: int = 0
	## How many of [member Bond.levels] they reached.
	var level: int = 0
	var is_sweetheart: bool = false
	## The day of the last gift, and how many there were in it.
	var gift_day: int = 0
	var gifts: int = 0
	## The day of the last [Outing] together.
	var outing_day: int = 0
	## How the outings went, by their files: a value of [enum Outing.Success].
	var outings: Dictionary[String, int] = {}
	## What they said about each gift, by its file: a value of [enum Bond.Taste].
	var tastes: Dictionary[String, int] = {}

signal points_changed(bond: Bond, amount: int)
signal level_changed(bond: Bond)

var book: BondBook
## By the file of the [Bond].
var entries: Dictionary[String, Entry] = {}

func _init(_book: BondBook = null) -> void:
	book = _book

# --- Questions ---
## Null if there is none.
func find_bond(who: Variant) -> Bond:
	if who == null or book == null:
		return null
	if who is Bond:
		return who
	for bond in book.bonds:
		if bond == null:
			continue
		if who is Player:
			if bond.player and MonsterLog.get_file(bond.player) == MonsterLog.get_file(who):
				return bond
		elif bond.resource_path.get_file().get_basename() == str(who) or bond.get_person() == str(who):
			return bond
	return null

## Null if they never met.
func find(who: Variant) -> Entry:
	var bond := find_bond(who)
	return entries.get(bond.resource_path) if bond else null

func is_known(who: Variant) -> bool:
	return find(who) != null

## The ones that the player knows, in the order of the book.
func get_known() -> Array[Bond]:
	var known: Array[Bond] = []
	if book:
		known.assign(book.bonds.filter(func(bond: Bond): return bond and is_known(bond)))
	return known

func get_points(who: Variant) -> int:
	var entry := find(who)
	return entry.points if entry else 0

func get_level(who: Variant) -> int:
	var entry := find(who)
	return entry.level if entry else 0

func is_sweetheart(who: Variant) -> bool:
	var entry := find(who)
	return entry != null and entry.is_sweetheart

func has_sweetheart() -> bool:
	return entries.values().any(func(entry: Entry): return entry.is_sweetheart)

## What the player reads about how near they are.
func get_title(bond: Bond) -> String:
	if is_sweetheart(bond):
		return tr("Sweethearts")
	var level := mini(get_level(bond), bond.levels.size())
	return tr(bond.levels[level - 1].title) if level > 0 else tr("Acquaintance")

func get_next_level(bond: Bond) -> BondLevel:
	var level := get_level(bond)
	return bond.levels[level] if level < bond.levels.size() else null

## How much of the way to the next level is done, from 0 to 1.
func get_progress(bond: Bond) -> float:
	var next := get_next_level(bond)
	if next == null:
		return 0.0
	var start := bond.levels[get_level(bond) - 1].points if get_level(bond) > 0 else 0
	return clampf(float(get_points(bond) - start) / maxi(next.points - start, 1), 0.0, 1.0)

## They have something to say, and the bond doesn't grow until the player listens.
func is_ready(who: Variant) -> bool:
	var bond := find_bond(who)
	var next := get_next_level(bond) if bond and is_known(bond) else null
	return next != null and get_points(bond) >= next.points

func has_news() -> bool:
	return get_known().any(is_ready)

func can_give(bond: Bond, day: int) -> bool:
	var entry := find(bond)
	return entry != null and (entry.gift_day != day or entry.gifts < book.gifts_per_day)

func can_confess(bond: Bond) -> bool:
	return bond.can_romance and is_known(bond) and get_level(bond) >= bond.romance_level and not is_sweetheart(bond) \
			and (book.allows_many or not has_sweetheart())

# --- Outings ---
## Where they could go now.
func get_outings(bond: Bond) -> Array[Outing]:
	var found: Array[Outing] = []
	for outing in bond.outings:
		if outing and get_level(bond) >= outing.level and (is_sweetheart(bond) or not outing.needs_romance) and outing.is_open():
			found.append(outing)
	return found

func can_go_out(bond: Bond, day: int) -> bool:
	var entry := find(bond)
	return entry != null and entry.outing_day != day

func has_gone(bond: Bond, outing: Outing) -> bool:
	var entry := find(bond)
	return entry != null and entry.outings.has(outing.resource_path)

## Remembers how it went. Returns whether it is the first time that it went so well.
func add_outing(bond: Bond, outing: Outing, success: Outing.Success, day: int) -> bool:
	var entry := meet(bond)
	var best: int = entry.outings.get(outing.resource_path, -1)
	entry.outing_day = day
	entry.outings[outing.resource_path] = maxi(best, success)
	add_points(bond, outing.get_points(success))
	return success > best

# --- Changes ---
func meet(who: Variant) -> Entry:
	var bond := find_bond(who)
	return entries.get_or_add(bond.resource_path, Entry.new()) if bond else Entry.new()

## The bond never loses a level that it has, and it never goes past a scene that wasn't seen.
func add_points(who: Variant, amount: int) -> void:
	var bond := find_bond(who)
	if bond == null or amount == 0:
		return
	var entry := meet(bond)
	var before := entry.points
	entry.points += amount
	while entry.level < bond.levels.size() and entry.points >= bond.levels[entry.level].points:
		if bond.levels[entry.level].scene:
			entry.points = bond.levels[entry.level].points
			break
		raise(bond)
	entry.points = clampi(entry.points, bond.levels[entry.level - 1].points if entry.level > 0 else 0,
			maxi(bond.levels.back().points, before) if bond.levels else 0)
	if entry.points != before:
		points_changed.emit(bond, entry.points - before)

## They reached the next level.
func raise(who: Variant) -> void:
	var bond := find_bond(who)
	if bond == null or get_level(bond) >= bond.levels.size():
		return
	var entry := meet(bond)
	entry.level += 1
	entry.points = maxi(entry.points, bond.levels[entry.level - 1].points)
	level_changed.emit(bond)

func give(bond: Bond, stuff: Stuff, day: int) -> Bond.Taste:
	var entry := meet(bond)
	entry.gifts = entry.gifts + 1 if entry.gift_day == day else 1
	entry.gift_day = day
	var taste := bond.get_taste(stuff)
	entry.tastes[MonsterLog.get_file(stuff)] = taste
	add_points(bond, book.get_gift_points(taste))
	return taste

func set_sweetheart(who: Variant, value: bool = true) -> void:
	var bond := find_bond(who)
	if bond and is_sweetheart(bond) != value:
		meet(bond).is_sweetheart = value
		level_changed.emit(bond)

## Whoever fought beside the hero.
func add_battle(fighters: Array[Player]) -> void:
	if book == null or not fighters.any(is_hero):
		return
	for player in fighters:
		add_points(player, book.battle_points)

# --- What it gives ---
func get_hero_file() -> String:
	if book and book.hero:
		return book.hero.resource_path
	var party: Party = GameManager.starting_party
	return party.players[0].resource_path if party and party.players else ""

func is_hero(player: Player) -> bool:
	return MonsterLog.get_file(player) == get_hero_file() and get_hero_file() != ""

## Everything that the bonds give to a member of the party.
func get_traits(player: Player) -> Array[TraitList]:
	var result: Array[TraitList] = []
	if book == null:
		return result
	var hero := is_hero(player)
	var own := find_bond(player)
	for bond in get_known():
		if bond == own or hero and bond.player == null:
			for i in mini(get_level(bond), bond.levels.size()):
				result.append(bond.levels[i].traits)
		if (bond == own or hero) and is_sweetheart(bond):
			result.append(bond.romance_traits)
	return result.filter(func(list: TraitList): return list != null)

## Gives everybody in the party what their bonds and their last meal give, and meets the ones who are new. What they
## can do together is for the whole party.
func apply_to(party: Party) -> void:
	for player in party.get_members():
		if find_bond(player) and not is_hero(player):
			meet(player)
	for bond in get_known():
		for i in mini(get_level(bond), bond.levels.size()):
			party.learn_team_skill(bond.levels[i].team_skill)
	for player in party.get_members():
		var traits := get_traits(player)
		traits.append_array(party.get_meal_traits())
		if traits != player.added_traits:
			player.added_traits = traits
			player.refresh_traits()
