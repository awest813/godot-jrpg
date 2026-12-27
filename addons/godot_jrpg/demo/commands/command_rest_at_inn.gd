## Heals the party during a short fade, if the player said yes to the innkeeper.
extends Command

func execute(context: CommandContext) -> void:
	if not GameManager.get_switch("rested"):
		return
	GameManager.set_switch("rested", false)
	await Fade.fade_out(1.0).finished
	await CommandHealParty.new().execute(context)
	await CommandWait.create(0.6).execute(context)
	await Fade.fade_in(1.0).finished
