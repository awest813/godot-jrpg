## What a merchant sells, and the rules of buying and selling. [CommandOpenShop] opens it.
class_name Shop extends Resource

## The most that the party can carry of each thing.
const MAX_AMOUNT := 99

@export var display_name: String = "Shop"
@export var stock: Array[Stuff] = []
## Multiplies the price of each thing.
@export_range(0.1, 5.0, 0.05, "or_greater") var buy_rate: float = 1.0
## The part of the price that the merchant pays for the things of the party. 0 is a merchant who doesn't buy.
@export_range(0.0, 1.0, 0.05) var sell_rate: float = 0.5

func get_buy_price(stuff: Stuff) -> int:
	return roundi(stuff.price * buy_rate)

func get_sell_price(stuff: Stuff) -> int:
	return floori(stuff.price * sell_rate)

## Key things, and those without a price, can't be sold.
func can_sell(stuff: Stuff) -> bool:
	return not stuff.is_key and get_sell_price(stuff) > 0

## How many the party can pay for and carry.
func get_max_buy(party: Party, stuff: Stuff) -> int:
	var space := maxi(MAX_AMOUNT - party.inventory.get_amount(stuff), 0)
	var price := get_buy_price(stuff)
	return space if price <= 0 else mini(space, party.money / price)

func get_max_sell(party: Party, stuff: Stuff) -> int:
	return party.inventory.get_amount(stuff) if can_sell(stuff) else 0

func buy(party: Party, stuff: Stuff, amount: int = 1) -> bool:
	if amount < 1 or amount > get_max_buy(party, stuff):
		return false
	party.remove_money(get_buy_price(stuff) * amount)
	party.inventory.add_item(stuff, amount)
	return true

func sell(party: Party, stuff: Stuff, amount: int = 1) -> bool:
	if amount < 1 or amount > get_max_sell(party, stuff):
		return false
	party.inventory.remove_item(stuff, amount)
	party.add_money(get_sell_price(stuff) * amount)
	return true
