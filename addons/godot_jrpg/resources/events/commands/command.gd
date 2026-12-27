## Something that an event does. The event editor shows every class that extends this one.
##
## Two constants, both optional, tell the editor how to show it:
## [codeblock]
## const EDITOR_MENU := "Party/Give an item"      # Where it is in the "Add" menu.
## const EDITOR_TEXT := "Give {stuff} x{amount}"  # Its line in the list, with the values of its properties.
## [/codeblock]
## A part in brackets, like [code]"Give[ {stuff} x{amount}]"[/code], disappears when its first property is empty or 0.
## [code]EDITOR_REQUIRED[/code] names the properties that can't be empty, for "Check the project".
## A property of the type [CommandList] is shown as a branch, with its own commands.
@abstract class_name Command extends Resource

## Whether the next command waits for this one to end.
@export var is_wait: bool = true

## Does what the command is for. It ends when this method returns, so use await for anything that takes
## time.
@abstract func execute(context: CommandContext) -> void
