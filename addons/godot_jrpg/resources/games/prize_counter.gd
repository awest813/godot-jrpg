## A shop that wants tokens instead of money, and buys nothing. [CommandOpenShop] opens it too.
class_name PrizeCounter extends Shop

@export var prizes: Array[TokenPrize] = []

func find_prize(stuff: Stuff) -> TokenPrize:
	for prize in prizes:
		if prize and prize.stuff == stuff:
			return prize
	return null

func get_stock() -> Array[Stuff]:
	var found: Array[Stuff] = []
	for prize in prizes:
		if prize and prize.stuff:
			found.append(prize.stuff)
	return found

func get_buy_price(stuff: Stuff) -> int:
	var prize := find_prize(stuff)
	return prize.tokens if prize else 0

func can_sell(_stuff: Stuff) -> bool:
	return false

func buys_things() -> bool:
	return false

func get_max_buy(party: Party, stuff: Stuff) -> int:
	var prize := find_prize(stuff)
	if prize == null:
		return 0
	return mini(super(party, stuff), 1 if not is_taken(party, stuff) else 0) if prize.only_one else super(party, stuff)

## The only one is already theirs.
func is_taken(party: Party, stuff: Stuff) -> bool:
	var prize := find_prize(stuff)
	return prize != null and prize.only_one and party.has_anywhere(stuff)

func get_money(party: Party) -> int:
	return party.tokens

func pay(party: Party, amount: int) -> void:
	party.add_tokens(-amount)

func get_money_name() -> String:
	return TOKEN_NAME
