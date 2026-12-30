## The stats of a player and, next to them, how they would be after a change.
class_name StatsView extends GridContainer

## The getters of the player without "get_", and how the stats are called.
const STATS: Dictionary[String, String] = {
	"max_hp": "HP", "max_mp": "MP", "attack": "Attack", "defense": "Defense", "intelligence": "Intelligence",
	"speed": "Speed", "accuracy": "Accuracy", "evasion": "Evasion", "luck": "Luck",
}
const BETTER := Color(0.45, 0.95, 0.5)
const WORSE := Color(1.0, 0.45, 0.4)

var titles: Dictionary[String, Label] = {}
var values: Dictionary[String, Label] = {}
var new_values: Dictionary[String, Label] = {}

func _init() -> void:
	columns = 3
	add_theme_constant_override("h_separation", 10)
	add_theme_constant_override("v_separation", 0)

func _ready() -> void:
	for stat in STATS:
		var title := Label.new()
		title.text = STATS[stat]
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(title)
		titles[stat] = title
		values[stat] = add_value()
		new_values[stat] = add_value()

func add_value() -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.custom_minimum_size.x = 38
	add_child(label)
	return label

func show_stats(player: Player, preview: Player = null) -> void:
	var now := BattleGrowth.read_stats(player)
	show_values(now, BattleGrowth.read_stats(preview) if preview else now)

func show_values(before: Dictionary[String, int], after: Dictionary[String, int]) -> void:
	for stat in STATS:
		var value := before[stat]
		var new_value := after[stat]
		values[stat].text = str(value)
		new_values[stat].text = str(new_value) if new_value != value else ""
		new_values[stat].modulate = BETTER if new_value > value else WORSE

## For a screen that shows it in another way.
func hide_stat(stat: String) -> void:
	for label: Label in [titles[stat], values[stat], new_values[stat]]:
		label.hide()

## The differences in a line, or an empty text if there are none.
static func compare(player: Player, preview: Player) -> String:
	var changes: PackedStringArray = []
	for stat in STATS:
		var difference: int = preview.call("get_" + stat) - player.call("get_" + stat)
		if difference:
			changes.append("%s %+d" % [TranslationServer.translate(STATS[stat]), difference])
	return ", ".join(changes)

## What an equipment is, besides its stats: its kind, its element and the skills it gives.
static func describe(item: ItemEquippable) -> String:
	var parts: PackedStringArray = []
	var type := item.get_type()
	if type:
		parts.append(TranslationServer.translate(type.get("name")))
	if item is Weapon:
		if item.is_two_handed:
			parts.append(TranslationServer.translate("both hands"))
		for element in item.elements:
			parts.append(TranslationServer.translate(element.name))
	if item.traits:
		for _trait in item.traits.entries:
			if _trait is TraitCanUseSkill:
				parts.append(TranslationServer.translate("gives %s") % TranslationServer.translate(_trait.skill.display_name))
			elif _trait is TraitStatusChanceAttack:
				parts.append("%s %d%%" % [TranslationServer.translate(_trait.status.name), _trait.chance])
			elif _trait is TraitStatusCancel:
				parts.append(TranslationServer.translate("stops %s") % TranslationServer.translate(_trait.status.name))
			elif _trait is TraitElementOfAttack:
				parts.append(TranslationServer.translate(_trait.element.name))
			elif _trait is TraitAdditionalAttack:
				parts.append(TranslationServer.translate("hits %d times") % (_trait.extra_attacks_number + 1))
			# The others are in the table of stats.
			elif _trait is TraitStat and _trait.stat.id >= Stat.ID.HP_REGEN and _trait.sum:
				parts.append("%s %+d%%" % [TranslationServer.translate(_trait.stat.display_name), _trait.sum])
	return ", ".join(parts)
