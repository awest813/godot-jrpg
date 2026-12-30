## What a merchant sells, and the rules of buying and selling. [CommandOpenShop] opens it.
class_name Shop extends Resource

## The most that the party can carry of each thing.
const MAX_AMOUNT := 99
const TOKEN_NAME := "tokens"

@export var display_name: String = "Shop"
@export var stock: Array[Stuff] = []
## Multiplies the price of each thing.
@export_range(0.1, 5.0, 0.05, "or_greater") var buy_rate: float = 1.0
## The part of the price that the merchant pays for the things of the party. 0 is a merchant who doesn't buy.
@export_range(0.0, 1.0, 0.05) var sell_rate: float = 0.5

## "1 token", "20 tokens".
static func name_tokens(amount: int) -> String:
	return "%d %s" % [amount, TranslationServer.translate("token" if amount == 1 else TOKEN_NAME)]

func get_stock() -> Array[Stuff]:
	return stock.filter(func(stuff: Stuff): return stuff != null)

func buys_things() -> bool:
	return sell_rate > 0.0

## A thing that is there only once, and they have it.
func is_taken(_party: Party, _stuff: Stuff) -> bool:
	return false

# --- What it is paid with ---
func get_money(party: Party) -> int:
	return party.money

func pay(party: Party, amount: int) -> void:
	party.remove_money(amount)

func get_money_name() -> String:
	return GameManager.money_name

# --- Prices ---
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
	return space if price <= 0 else mini(space, get_money(party) / price)

func get_max_sell(party: Party, stuff: Stuff) -> int:
	return party.inventory.get_amount(stuff) if can_sell(stuff) else 0

func buy(party: Party, stuff: Stuff, amount: int = 1) -> bool:
	if amount < 1 or amount > get_max_buy(party, stuff):
		return false
	pay(party, get_buy_price(stuff) * amount)
	party.inventory.add_item(stuff, amount)
	return true

func sell(party: Party, stuff: Stuff, amount: int = 1) -> bool:
	if amount < 1 or amount > get_max_sell(party, stuff):
		return false
	party.inventory.remove_item(stuff, amount)
	party.add_money(get_sell_price(stuff) * amount)
	return true
