## Restores everyone: HP, MP and status. Also the fallen, and the ones who wait.
class_name CommandHealParty extends Command

const EDITOR_MENU := "Party/Heal everybody"
const EDITOR_TEXT := "Heal everybody"

func execute(_context: CommandContext) -> void:
	Audio.play_sfx(Audio.sounds.heal)
	for player in GameManager.party.get_members():
		player.status.clear()
		player.refresh_traits()
		player.current_hp = player.get_max_hp()
		player.current_mp = player.get_max_mp()
