class_name GameModule
extends Node
## Base class for the entry script of a folder under res://modules/.

## Filled from the manifest before setup() is called.
var id: String = ""
var version: String = ""


## Called once, after the board is ready. Override to add menu entries and screens.
## The module is a child of the board and is freed with it.
func setup(_context: ModuleContext) -> void:
	pass
