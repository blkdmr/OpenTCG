# OpenTCG API Reference

API reference for the shared card components in `core/`, derived from Card Framework 1.4.0. These components handle card interactions and presentation; the editable example rules live in `game/`. See [How it works](how-it-works.md) for the overall flow.

## Table of Contents

- [Configuration](#configuration)
  - [CardFrameworkSettings](#cardframeworksettings)
- [Core Classes](#core-classes)
  - [CardManager](#cardmanager)
  - [Card](#card)  
  - [CardContainer](#cardcontainer)
  - [CardFactory](#cardfactory)
  - [JsonCardFactory](#jsoncardfactory)
- [Specialized Containers](#specialized-containers)
  - [Pile](#pile)
  - [Hand](#hand)
- [Supporting Classes](#supporting-classes)
  - [DraggableObject](#draggableobject)
  - [DropZone](#dropzone)
  - [HistoryElement](#historyelement)
- [Match session and views](#match-session-and-views)

---

## Configuration

### CardFrameworkSettings

**Extends:** `RefCounted`

Centralized configuration constants for all Card Framework components. This class provides consistent default values without requiring Autoload, allowing components to reference framework-wide constants directly.

#### Animation Constants

| Constant | Type | Value | Description |
|----------|------|-------|-------------|
| `ANIMATION_MOVE_SPEED` | `float` | `2000.0` | Speed of card movement animations in pixels per second |
| `ANIMATION_HOVER_DURATION` | `float` | `0.10` | Duration of hover animations in seconds |
| `ANIMATION_HOVER_SCALE` | `float` | `1.1` | Scale multiplier applied during hover effects |
| `ANIMATION_HOVER_ROTATION` | `float` | `0.0` | Rotation in degrees applied during hover effects |

#### Physics Constants

| Constant | Type | Value | Description |
|----------|------|-------|-------------|
| `PHYSICS_HOVER_DISTANCE` | `float` | `10.0` | Distance threshold for hover detection in pixels |
| `PHYSICS_CARD_HOVER_DISTANCE` | `float` | `30.0` | Distance cards move up during hover in pixels |

#### Visual Layout Constants

| Constant | Type | Value | Description |
|----------|------|-------|-------------|
| `VISUAL_DRAG_Z_OFFSET` | `int` | `1000` | Z-index offset applied to cards during drag operations |
| `VISUAL_PILE_Z_INDEX` | `int` | `3000` | Z-index for pile cards to ensure proper layering |
| `VISUAL_SENSOR_Z_INDEX` | `int` | `-1000` | Z-index for drop zone sensors (below everything) |
| `VISUAL_OUTLINE_Z_INDEX` | `int` | `1200` | Z-index for debug outlines (above UI) |

#### Container Layout Constants

| Constant | Type | Value | Description |
|----------|------|-------|-------------|
| `LAYOUT_DEFAULT_CARD_SIZE` | `Vector2` | `Vector2(150, 210)` | Default card size used throughout the framework |
| `LAYOUT_STACK_GAP` | `int` | `8` | Distance between stacked cards in piles |
| `LAYOUT_MAX_STACK_DISPLAY` | `int` | `6` | Maximum cards to display in stack before hiding |
| `LAYOUT_MAX_HAND_SIZE` | `int` | `10` | Maximum number of cards in hand containers |
| `LAYOUT_MAX_HAND_SPREAD` | `int` | `700` | Maximum pixel spread for hand arrangements |

#### Debug Constants

| Constant | Type | Value | Description |
|----------|------|-------|-------------|
| `DEBUG_OUTLINE_COLOR` | `Color` | `Color(1, 0, 0, 1)` | Color used for sensor outlines and debug indicators |
| `DEBUG_PREVIEW_COLOR` | `Color` | `Color(0.2, 0.6, 1.0, 0.3)` | Color used for card container preview rectangles in the editor |

#### Usage

```gdscript
# Reference constants directly in component @export variables
@export var moving_speed: int = CardFrameworkSettings.ANIMATION_MOVE_SPEED
@export var hover_distance: int = CardFrameworkSettings.PHYSICS_HOVER_DISTANCE

# Or use in code
z_index = stored_z_index + CardFrameworkSettings.VISUAL_DRAG_Z_OFFSET
```

---

## Core Classes

### CardManager

**Extends:** `Control`

The central orchestrator for all card game operations. Manages card containers, handles drag-and-drop operations, and maintains game history for undo functionality.

#### Scene Hierarchy Requirements (v1.3.0+)

**Flexible Layout System**: CardManager supports complex UI hierarchies without requiring direct parent-child relationships with CardContainers.

**Requirements:**
- CardManager must be positioned **above** all CardContainers in scene tree hierarchy
- CardContainers can be nested anywhere within complex UI structures
- Automatic discovery system finds all CardContainers regardless of depth

**Valid Layouts:**
```gdscript
# Traditional: Direct children (still supported)
Main → CardManager → Hand

# Flexible: Complex UI (v1.3.0+)
Main → CardManager
Main → UI → VBoxContainer → Hand ✅

# Invalid: CardManager below containers
Main → UI → CardManager → Hand ❌
```

**Implementation Details:**
- Uses scene root meta registration for discovery
- Backward compatible with existing direct parent-child setups
- No deferred initialization required

#### Properties

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `card_size` | `Vector2` | `Vector2(150, 210)` | Default size for all cards in the game |
| `card_factory_scene` | `PackedScene` | - | Scene containing the CardFactory implementation |
| `debug_mode` | `bool` | `false` | Enables visual debugging for drop zones |

#### Methods

##### undo() -> void
Undoes the last card movement operation by restoring cards to their previous container.

```gdscript
card_manager.undo()
```

##### reset_history() -> void
Clears all stored history elements, preventing further undo operations.

```gdscript
card_manager.reset_history()
```

#### Internal Methods

These methods are called automatically by the framework:

- `_add_card_container(id: int, card_container: CardContainer)` - Registers a container
- `_delete_card_container(id: int)` - Unregisters a container
- `_on_drag_dropped(cards: Array)` - Handles completed drag operations
- `_add_history(to: CardContainer, cards: Array)` - Records movement for undo

---

### Card

**Extends:** `DraggableObject`

Represents an individual playing card with front/back faces and interaction capabilities.

#### Properties

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `card_name` | `String` | `""` | Unique identifier for the card |
| `card_size` | `Vector2` | `Vector2(150, 210)` | Dimensions of the card |
| `front_image` | `Texture2D` | - | Texture for card front face |
| `back_image` | `Texture2D` | - | Texture for card back face |
| `show_front` | `bool` | `true` | Whether front face is visible |
| `front_face_texture` | `TextureRect` | - | TextureRect node for front face display (with fallback) |
| `back_face_texture` | `TextureRect` | - | TextureRect node for back face display (with fallback) |

**TextureRect Node Configuration:**
- **Automatic Fallback**: If not assigned in Inspector, automatically uses `$FrontFace/TextureRect` and `$BackFace/TextureRect`
- **Custom Scene Support**: Assign custom TextureRect nodes for non-standard card scene structures
- **Backward Compatibility**: Existing cards using hardcoded paths continue working without modification

```gdscript
# Option 1: Use default scene structure (automatic)
# No assignment needed - uses $FrontFace/TextureRect automatically

# Option 2: Assign custom nodes (flexible)
@export var my_card: Card
my_card.front_face_texture = $CustomFront/MyTexture
my_card.back_face_texture = $CustomBack/MyTexture
```

#### Variables

| Variable | Type | Description |
|----------|------|-------------|
| `card_info` | `Dictionary` | Additional card data from JSON |
| `card_container` | `CardContainer` | Container currently holding this card |

#### Methods

##### set_faces(front_face: Texture2D, back_face: Texture2D) -> void
Sets both front and back textures for the card.

```gdscript
card.set_faces(front_texture, back_texture)
```

##### return_card() -> void
Returns card to its original position with no rotation.

```gdscript
card.return_card()
```

##### start_hovering() -> void
Initiates hover effect, raising card visually and adjusting global hover count.

```gdscript
card.start_hovering()
```

##### end_hovering(restore_object_position: bool) -> void
Ends hover effect and optionally restores position.

```gdscript
card.end_hovering(true)  # Restore position
card.end_hovering(false) # Keep current position
```

##### set_holding() -> void
*[Deprecated]* Legacy method for setting holding state. Use state machine transitions instead.

```gdscript
card.set_holding()  # Put card into holding state
```

##### get_string() -> String
Returns string representation of the card for debugging.

```gdscript
var card_info = card.get_string()  # Returns card_name
```

#### Static Variables

| Variable | Type | Description |
|----------|------|-------------|
| `hovering_card_count` | `int` | Global count of currently hovering cards |

---

### CardContainer

**Extends:** `Control`  
**Tool:** `@tool` (editor preview enabled)

Abstract base class for all card containers. Provides core functionality for holding, managing, and organizing cards with drag-and-drop support.

#### Editor Preview

CardContainer and its subclasses display a preview rectangle in the Godot editor without running the scene. The preview updates live when `card_size` is changed in the CardManager Inspector.

#### Drop Zone Properties

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `enable_drop_zone` | `bool` | `true` | Enables drop zone functionality |
| `sensor_size` | `Vector2` | `Vector2(0, 0)` | Size of drop sensor (follows card_size if unset) |
| `sensor_position` | `Vector2` | `Vector2(0, 0)` | Position offset for drop sensor |
| `sensor_texture` | `Texture` | - | Visual texture for sensor (debugging) |
| `sensor_visibility` | `bool` | `false` | Whether sensor is visible |

#### Variables

| Variable | Type | Description |
|----------|------|-------------|
| `unique_id` | `int` | Auto-generated unique identifier |
| `cards_node` | `Control` | Node containing all card children |
| `card_manager` | `CardManager` | Reference to parent CardManager |
| `debug_mode` | `bool` | Debug mode state from CardManager |

#### Core Methods

##### add_card(card: Card, index: int = -1) -> void
Adds a card to the container at specified index (-1 for end).

```gdscript
container.add_card(my_card)        # Add to end
container.add_card(my_card, 0)     # Add to beginning
```

##### remove_card(card: Card) -> bool
Removes a card from the container. Returns true if successful.

```gdscript
var success = container.remove_card(my_card)
```

##### has_card(card: Card) -> bool
Checks if container holds the specified card.

```gdscript
if container.has_card(my_card):
    print("Card is in this container")
```

##### get_card_count() -> int
Returns the number of cards currently in the container.

```gdscript
var count = container.get_card_count()
print("Container has %d cards" % count)
```

##### clear_cards() -> void
Removes all cards from the container.

```gdscript
container.clear_cards()
```

##### move_cards(cards: Array, index: int = -1, with_history: bool = true) -> bool
Moves multiple cards to this container with optional history tracking.

```gdscript
var cards_to_move = [card1, card2, card3]
container.move_cards(cards_to_move, 0, true)  # Move to beginning with history
```

##### shuffle() -> void
Randomly shuffles all cards in the container using Fisher-Yates algorithm.

```gdscript
deck_container.shuffle()
```

##### undo(cards: Array, from_indices: Array = []) -> void
Restores cards to their original positions with index precision. Supports both simple restoration and precise index-based positioning for complex undo scenarios.

**Parameters:**
- `cards`: Array of cards to restore to this container
- `from_indices`: Optional array of original indices for precise positioning (since v1.1.4)

**Features:**
- **Adaptive Algorithm**: Automatically detects consecutive vs non-consecutive card groups
- **Order Preservation**: Maintains correct card order for bulk consecutive moves
- **Fallback Safety**: Gracefully handles missing or invalid index data

```gdscript
# Simple undo (backward compatible)
source_container.undo([card1, card2])

# Precise index-based undo (new in v1.1.4)
source_container.undo([card1, card2, card3], [0, 1, 2])

# Handles complex scenarios automatically
hand_container.undo(moved_cards, original_indices)
```

#### Drop Zone Methods

##### check_card_can_be_dropped(cards: Array) -> bool
Determines if the provided cards can be dropped into this container.

```gdscript
if container.check_card_can_be_dropped([my_card]):
    # Cards can be dropped here
```

##### get_partition_index() -> int
Gets the drop partition index based on mouse position. Returns -1 if no partitioning.

```gdscript
var drop_index = container.get_partition_index()
```

#### Event Handlers

##### on_card_move_done(_card: Card) -> void
Called when a card finishes moving. Override in subclasses for custom behavior.

```gdscript
func on_card_move_done(card: Card):
    print("Card movement completed: ", card.card_name)
```

##### on_card_pressed(_card: Card) -> void
Called when a card in this container is pressed. Override for custom behavior.

```gdscript
func on_card_pressed(card: Card):
    print("Card pressed: ", card.card_name)
```

#### Utility Methods

##### hold_card(card: Card) -> void
Puts a card into holding state, preparing it for drag operations.

```gdscript
container.hold_card(my_card)  # Put card into holding state
```

##### get_string() -> String
Returns string representation for debugging.

```gdscript
print(container.get_string())  # "card_container: 1"
```

#### Abstract Methods

These methods should be overridden in subclasses:

##### update_card_ui() -> void
Updates visual positioning and appearance of all cards.

##### _card_can_be_added(_cards: Array) -> bool
Returns true if the specified cards can be added to this container. Base implementation always returns true.

##### _update_target_positions() -> void
Layout pass for held cards. Computes target positions/rotations and applies them
via `card.move()`, plus any drop-zone geometry that depends on them (e.g. Hand's
vertical partitions). **Must NOT touch `show_front` or `can_be_interacted_with`**
— card-state belongs to `_update_card_states`. The deferred reapply path that
runs after the parent Container's sort settles calls this method directly, so
state leakage here would stomp on external game logic that owns those fields.

##### _update_card_states() -> void
Per-card display + interaction defaults (`show_front`, `can_be_interacted_with`).
Override in subclasses that have container-level defaults for these fields.
Game-specific code that owns interaction state (e.g. Freecell tableaux) typically
applies its own state AFTER `update_card_ui()` returns; the deferred reapply path
intentionally skips this method so external state survives layout-only refreshes.

##### _update_target_z_index() -> void
Updates Z-index layering for all cards.

##### get_target_pose_for(card: Card) -> Dictionary
Returns the on-demand `{"position": Vector2, "rotation": float}` slot pose for a
held card, or `{}` if the card is unknown to this container. `Card.return_card`
queries this so a returning card lands at its current slot regardless of any
layout shift since the card was last placed (parent Container reposition,
window resize, etc.).

---

### CardFactory

**Extends:** `Node`

Abstract base class for creating cards. Implement this class to define custom card creation logic.

#### Variables

| Variable | Type | Description |
|----------|------|-------------|
| `preloaded_cards` | `Dictionary` | Cache for card data to improve performance |
| `card_size` | `Vector2` | Size to apply to created cards |

#### Abstract Methods

##### create_card(card_name: String, target: CardContainer) -> Card
Creates and returns a new card instance. Must be implemented by subclasses.

```gdscript
# In your custom factory:
func create_card(card_name: String, target: CardContainer) -> Card:
    var new_card = card_scene.instantiate()
    # Configure card...
    return new_card
```

##### preload_card_data() -> void
Preloads card data for improved performance. Called automatically by CardManager.

```gdscript
func preload_card_data() -> void:
    # Load and cache card data
    pass
```

---

### JsonCardFactory

**Extends:** `CardFactory`

Concrete implementation of CardFactory that creates cards from JSON metadata and image assets.

#### Properties

| Property | Type | Description |
|----------|------|-------------|
| `default_card_scene` | `PackedScene` | Base card scene to instantiate |
| `card_asset_dir` | `String` | Directory containing card image files |
| `card_info_dir` | `String` | Directory containing JSON card definitions |
| `back_image` | `Texture2D` | Common back face texture for all cards |

#### Methods

##### create_card(card_name: String, target: CardContainer) -> Card
Creates a card from JSON data and image assets.

```gdscript
var my_card = factory.create_card("ace_of_spades", target_container)
```

The factory looks for:
- JSON file: `{card_info_dir}/{card_name}.json`
- Image file: `{card_asset_dir}/{front_image}` (from JSON)

#### JSON Card Format

Cards are defined using JSON files with the following structure:

```json
{
    "name": "ace_of_spades",
    "front_image": "cardSpadesA.png",
    "suit": "spades",
    "value": "A",
    "custom_property": "additional_data"
}
```

**Required fields:**
- `front_image`: Filename of the card's front face image

**Optional fields:**
- `name`: Display name for the card
- Any additional properties for game-specific logic

---

## Specialized Containers

### Pile

**Extends:** `CardContainer`  
**Tool:** `@tool` (editor preview enabled)

A container that stacks cards in a pile formation with configurable direction and display options.

#### Enums

```gdscript
enum PileDirection {
    UP,     # Cards stack upward
    DOWN,   # Cards stack downward  
    LEFT,   # Cards stack leftward
    RIGHT   # Cards stack rightward
}
```

#### Properties

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `stack_display_gap` | `int` | `8` | Pixel distance between cards in stack |
| `max_stack_display` | `int` | `6` | Maximum cards to show stacked |
| `card_face_up` | `bool` | `true` | Whether cards show front face |
| `layout` | `PileDirection` | `UP` | Direction to stack cards |
| `allow_card_movement` | `bool` | `true` | Whether cards can be moved |
| `restrict_to_top_card` | `bool` | `true` | Only top card is interactive |
| `align_drop_zone_with_top_card` | `bool` | `true` | Drop zone follows top card |

#### Methods

##### get_top_cards(n: int) -> Array
Returns the top N cards from the pile.

```gdscript
var top_three = pile.get_top_cards(3)  # Get top 3 cards
var top_card = pile.get_top_cards(1)[0]  # Get just the top card
```

#### Usage Example

```gdscript
# Create a deck pile
@export var deck_pile: Pile

func _ready():
    deck_pile.layout = Pile.PileDirection.UP
    deck_pile.card_face_up = false  # Cards face down
    deck_pile.restrict_to_top_card = true
    
    # Add cards to deck
    for card_name in card_names:
        var card = card_factory.create_card(card_name, deck_pile)
```

---

### Hand

**Extends:** `CardContainer`  
**Tool:** `@tool` (editor preview enabled)

A container that displays cards in a fan-like hand formation with curves and spacing.

#### Layout Contract

Cards in a Hand are always distributed evenly inside a fixed **layout box** whose
width is `max_hand_spread + card_w` (so the box extends one card width past the
rightmost card position). The card distribution inside the box is independent of
the card count — when cards are added or removed, they redistribute symmetrically
about the box's center.

`hand_anchor` only chooses where this box sits relative to the node's
`global_position`. It does **not** change how cards are arranged inside the box,
which means LEFT and RIGHT modes produce the same fan as CENTER, just shifted.

> Note: with strongly asymmetric `hand_rotation_curve` / `hand_vertical_curve`,
> the post-rotation bounding box can drift slightly from the layout box. The
> anchor refers to the layout box, not the post-rotation bbox.

#### Enums

```gdscript
enum HandAnchor {
    CENTER,  # global_position aligns with the layout box's visual center (default)
    LEFT,    # global_position aligns with the layout box's left edge
    RIGHT,   # global_position aligns with the layout box's right edge
}
```

#### Properties

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `max_hand_size` | `int` | `10` | Maximum cards that can be held |
| `max_hand_spread` | `int` | `700` | Position range between leftmost and rightmost card top-left corners. The full layout box width is `max_hand_spread + card_w`. |
| `card_face_up` | `bool` | `true` | Whether cards show front face |
| `card_hover_distance` | `int` | `30` | Distance cards hover when interacted with |
| `hand_anchor` | `HandAnchor` | `CENTER` | Where the layout box is anchored relative to `global_position`. Card distribution inside the box is unchanged across values. |

#### Curve Properties

| Property | Type | Description |
|----------|------|-------------|
| `hand_rotation_curve` | `Curve` | Controls rotation of cards across hand |
| `hand_vertical_curve` | `Curve` | Controls vertical positioning of cards |

#### Drop Zone Properties

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `align_drop_zone_size_with_current_hand_size` | `bool` | `true` | Drop zone adapts to hand size |
| `swap_only_on_reorder` | `bool` | `false` | Reordering swaps positions instead of shifting |

#### Editor Preview

The Hand editor preview shows the layout box (`max_hand_spread + card_w`) and reflects `hand_anchor`:
- **CENTER**: box is centered on the node position (extends half-width to each side)
- **LEFT**: box's left edge sits on the node position (extends rightward)
- **RIGHT**: box's right edge sits on the node position (extends leftward)

The preview is a rotation-free approximation; the actual runtime layout reflects the rotation/vertical curves but the box itself remains the anchor reference. The preview updates live when `max_hand_spread`, `hand_anchor`, or CardManager's `card_size` is changed in the Inspector.

#### Methods

##### get_random_cards(n: int) -> Array
Returns N random cards from the hand without removing them.

```gdscript
var random_cards = hand.get_random_cards(3)
```

##### move_cards(cards: Array, index: int = -1, with_history: bool = true) -> bool
Enhanced version of CardContainer.move_cards() with hand-specific optimizations:
- **Single Card Reordering**: Optimized reordering when moving cards within same hand
- **Swap Mode**: Uses swap_card() when `swap_only_on_reorder` is enabled
- **Fallback**: Uses parent implementation for external card moves

```gdscript
# Move card to specific position in hand
hand.move_cards([my_card], 2)  # Move to index 2

# External card move (uses parent implementation)
hand.move_cards([external_card], -1)  # Add external card to end
```

##### swap_card(card: Card, index: int) -> void
Swaps a card with the card at the specified index.

```gdscript
hand.swap_card(my_card, 0)  # Move card to first position
```

#### Usage Example

```gdscript
# Configure hand curves
@export var hand: Hand

func _ready():
    # Create rotation curve: -30° to +30°
    hand.hand_rotation_curve = Curve.new()
    hand.hand_rotation_curve.add_point(0.0, -30.0)
    hand.hand_rotation_curve.add_point(1.0, 30.0)
    
    # Create vertical curve: arc shape
    hand.hand_vertical_curve = Curve.new()
    hand.hand_vertical_curve.add_point(0.0, 0.0)
    hand.hand_vertical_curve.add_point(0.5, 50.0)  # Peak in middle
    hand.hand_vertical_curve.add_point(1.0, 0.0)
```

---

## Supporting Classes

### DraggableObject

**Extends:** `Control`

State machine-based drag-and-drop system with Tween animations. Provides robust interaction handling with safe state transitions and smooth visual feedback.

#### Enums

##### DraggableState
Defines possible interaction states with controlled transitions.

| State | Description |
|-------|-------------|
| `IDLE` | Default state - ready for interaction |
| `HOVERING` | Mouse over with visual feedback |
| `HOLDING` | Active drag state following mouse |
| `MOVING` | Programmatic movement ignoring input |

#### Properties

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `moving_speed` | `int` | `2000` | Speed of programmatic movement (pixels/second) |
| `can_be_interacted_with` | `bool` | `true` | Whether object responds to input |
| `hover_distance` | `int` | `10` | Distance to hover when interacted with |
| `hover_scale` | `float` | `1.1` | Scale multiplier when hovering |
| `hover_rotation` | `float` | `0.0` | Rotation in degrees when hovering |
| `hover_duration` | `float` | `0.10` | Duration for hover animations |

#### State Management

| Variable | Type | Description |
|----------|------|-------------|
| `current_state` | `DraggableState` | Current interaction state |
| `is_pressed` | `bool` | Legacy compatibility - mouse pressed |
| `is_holding` | `bool` | Legacy compatibility - being dragged |
| `stored_z_index` | `int` | Original Z-index before interactions |

#### Methods

##### move(target_destination: Vector2, degree: float) -> void
Moves object to target position with optional rotation using smooth Tween animation. Automatically transitions to MOVING state.

```gdscript
draggable.move(new_position, deg_to_rad(45))  # Move with 45° rotation
draggable.move(Vector2(100, 200), 0)         # Move without rotation
```

##### return_to_original() -> void
Returns the object to its original position with smooth animation. Sets internal tracking flag for proper position management.

```gdscript
draggable.return_to_original()  # Return to original position and rotation
```

##### change_state(new_state: DraggableState) -> bool
Safely transitions between interaction states using predefined rules. Returns true if transition was successful.

```gdscript
# Manual state transitions
if draggable.change_state(DraggableObject.DraggableState.HOVERING):
    print("Now hovering")

# State machine prevents invalid transitions
draggable.change_state(DraggableObject.DraggableState.MOVING)  # Force to MOVING
```

**State Transition Rules:**
- `IDLE` → `HOVERING`, `HOLDING`, `MOVING`
- `HOVERING` → `IDLE`, `HOLDING`, `MOVING`  
- `HOLDING` → `IDLE`, `MOVING`
- `MOVING` → `IDLE`

#### Virtual Methods

##### _on_move_done() -> void
Called when movement animation completes. Override in subclasses for custom behavior.

```gdscript
func _on_move_done():
    print("Movement finished")
    # Custom post-movement logic
```

##### _can_start_hovering() -> bool
Virtual method to determine if hovering animation can start. Override for custom conditions.

```gdscript
func _can_start_hovering() -> bool:
    return not is_card_locked  # Example: prevent hover if locked
```

#### Animation System

The new Tween-based animation system provides:
- **Smooth Transitions**: All state changes use smooth animations
- **Memory Management**: Proper cleanup of animation resources
- **Interrupt Handling**: Safe animation interruption and cleanup
- **Performance**: Optimized for multiple simultaneous animations

---

### DropZone

**Extends:** `Control`

Handles drop detection and partitioning for card containers.

#### Properties

| Property | Type | Description |
|----------|------|-------------|
| `sensor_size` | `Vector2` | Size of the drop detection area |
| `sensor_position` | `Vector2` | Position offset of the sensor |
| `sensor_texture` | `Texture` | Visual texture for debugging |
| `sensor_visible` | `bool` | Whether sensor is visible |
| `sensor_outline_visible` | `bool` | Whether debug outline is visible |
| `accept_types` | `Array` | Array of acceptable drop types |

#### Variables

| Variable | Type | Description |
|----------|------|-------------|
| `vertical_partition` | `Array` | Global X coordinates for vertical partitions |
| `horizontal_partition` | `Array` | Global Y coordinates for horizontal partitions |

#### Methods

##### init(_parent: Node, accept_types: Array = []) -> void
Initializes the drop zone with parent reference and accepted types.

```gdscript
drop_zone.init(self, ["card"])
```

##### check_mouse_is_in_drop_zone() -> bool
Returns true if mouse cursor is within the drop zone area.

```gdscript
if drop_zone.check_mouse_is_in_drop_zone():
    # Mouse is over drop zone
```

##### set_sensor(_size: Vector2, _position: Vector2, _texture: Texture, _visible: bool) -> void
Configures the drop sensor properties.

```gdscript
drop_zone.set_sensor(Vector2(200, 300), Vector2(10, 10), null, false)
```

##### set_vertical_partitions(positions: Array) -> void
Sets vertical partition lines for precise drop positioning.

```gdscript
drop_zone.set_vertical_partitions([100, 200, 300])  # Three partition lines
```

##### set_horizontal_partitions(positions: Array) -> void
Sets horizontal partition lines for precise drop positioning.

```gdscript
drop_zone.set_horizontal_partitions([50, 150, 250])  # Three partition lines
```

##### get_vertical_layers() -> int
Returns the vertical partition index under the mouse cursor.

```gdscript
var partition = drop_zone.get_vertical_layers()
if partition != -1:
    print("Dropping in partition: ", partition)
```

##### get_horizontal_layers() -> int
Returns the horizontal partition index under the mouse cursor.

---

### HistoryElement

**Extends:** `Object`

Represents a single card movement operation for undo functionality.

#### Variables

| Variable | Type | Description |
|----------|------|-------------|
| `from` | `CardContainer` | Source container |
| `to` | `CardContainer` | Destination container |
| `cards` | `Array` | Array of cards that were moved |

#### Methods

##### get_string() -> String
Returns string representation for debugging.

```gdscript
var history_info = history_element.get_string()
# Returns: "from: [container_1], to: [container_2], cards: [ace_of_spades, king_of_hearts]"
```

---

## Usage Patterns

### Basic Setup

**Traditional Layout (Direct Children):**

```gdscript
# Scene structure:
# CardManager (CardManager)
# ├── DeckPile (Pile)
# ├── PlayerHand (Hand)
# └── DiscardPile (Pile)

@onready var card_manager: CardManager = $CardManager
@onready var deck: Pile = $CardManager/DeckPile
@onready var hand: Hand = $CardManager/PlayerHand

func _ready():
    # Cards are automatically managed by CardManager
    deal_initial_cards()

func deal_initial_cards():
    var cards_to_deal = deck.get_top_cards(7)
    hand.move_cards(cards_to_deal)
```

**Flexible Layout (v1.3.0+):**

```gdscript
# Scene structure:
# Main (Node2D)
# ├── CardManager (CardManager)
# ├── TopPanel (HBoxContainer)
# │   └── DeckPile (Pile)
# └── BottomPanel (VBoxContainer)
#     └── PlayerHand (Hand)

@onready var card_manager: CardManager = $CardManager
@onready var deck: Pile = $TopPanel/DeckPile  # No longer requires CardManager parent
@onready var hand: Hand = $BottomPanel/PlayerHand

func _ready():
    # CardContainers automatically discover CardManager
    deal_initial_cards()

func deal_initial_cards():
    var cards_to_deal = deck.get_top_cards(7)
    hand.move_cards(cards_to_deal)
```

### Custom Container

```gdscript
class_name CustomPile
extends CardContainer

@export var max_cards: int = 5
@export var face_up: bool = true

func _card_can_be_added(cards: Array) -> bool:
    return _held_cards.size() + cards.size() <= max_cards

# Layout: positions only. Called both from update_card_ui() and from the
# deferred reapply path that runs after the parent Container's sort settles.
func _update_target_positions():
    for i in range(_held_cards.size()):
        var card = _held_cards[i]
        var offset = Vector2(i * 20, i * 5)  # Slight offset for each card
        card.move(global_position + offset, 0)

# Card state: display + interaction defaults. Called from update_card_ui()
# only; the deferred reapply path skips this so external game logic that
# owns interaction state is preserved.
func _update_card_states():
    for card in _held_cards:
        card.show_front = face_up
        card.can_be_interacted_with = true
```

### Custom Card Factory

```gdscript
class_name MyCardFactory
extends CardFactory

@export var custom_card_scene: PackedScene

func create_card(card_name: String, target: CardContainer) -> Card:
    var card = custom_card_scene.instantiate()
    card.card_name = card_name
    # Custom card setup logic
    return card

func preload_card_data():
    # Custom preloading logic
    pass
```

For a working implementation, see the editable game in `game/` and its [rules and controls](duel-rules.md).

## Match session and views

`MatchSession` in `game/match/match_session.gd` owns offline and provider-based host/client coordination. The board does not read complete `MatchState`, call rules or select AI moves.

| API | Contract |
| --- | --- |
| `start_offline(definitions, match_seed, config, deck, enemy: Opponent, player_id = 0) -> bool` | Close the previous session, validate the enemy against the catalog and opening hand size, create authoritative rules with `session.create_rules`, which must be set first, publish the local view and schedule AI. The human deck follows `player_id`; `enemy.deck` goes to the other seat. Returns false and emits `action_rejected` for invalid configuration, leaving the session inactive. |
| `start_host(provider, definitions, match_seed, config, decks, match_id)` | Initialize authoritative host rules with both lobby-validated decks and require the initial acknowledgement. |
| `start_client(provider, definitions, config, match_id)` | Bind the expected host and match without creating rules or AI. |
| `role: Role` | `OFFLINE_AI`, `ONLINE_HOST` or `ONLINE_CLIENT`. |
| `input_enabled`, `available_actions` | Gate input during startup, the opening dice reveal, a pending client request, completion or interruption. Use these for controls rather than exposing snapshot actions directly. |
| `view: Dictionary` | Observer-specific plain snapshot: version/revision, logical local seat, settings, active player, phase, turn, winner, `opening`, `opening_rolls`, players, visible cards and local `actions`. |
| `submit_action(action: Dictionary) -> bool` | Submit an action from `available_actions` using opaque tokens. Resolve through the authority's `TurnManager`; clients return successful queuing and wait for confirmation. |
| `surrender() -> void` | Concede for the local seat, including during an AI turn. |
| `close() -> void` | Cancel pending AI work and release authority and observations. |
| `computer_delay: float` | Delay before the next scheduled AI action, paused with offline gameplay. |
| `view_updated`, `action_rejected(reason)`, `match_finished(winner)`, `match_interrupted(reason)` | Presentation notifications. Winner is a logical seat, not a visual side. |

Player dictionaries expose `life`, `energy`, `max_energy`, `deck_count`, `hand_count`, `hand`, `board`, `resources` and `discard`. Only the local hand has tokens. There is no deck array. `cards` maps opaque integer tokens to visible card data; `id` is the token, never the rule ID. Hidden backs in the board have no card identity.

`MatchProtocol.build_view(rules, player_id, revision)` constructs a perspective. Keep one instance per observer per match to preserve its token mapping. `internal_action(action)` is authority-only and requires prior validation against the current view's actions. `encode_view()` and `decode_view()` round-trip structurally validated plain snapshots with a 64 KiB limit; empty bytes/dictionaries indicate rejection. Object deserialization is disabled. The message codec adds bounded version/type/match/request/revision/payload envelopes. Sessions check provider-supplied identity and membership, deduplicate requests, reject stale revisions and resynchronize after 15 seconds, interrupting after another 15 seconds. Separate SDK processes verify local transport; cloud relay delivery remains unverified.

`MatchRules.start(definitions, match_seed, config = null, player_deck = {}, opponent_deck = {})` accepts independently validated deck dictionaries for logical seats `0` and `1`. Each empty dictionary retains the JSON starter deck. The supplied class lives in the rules [module](modules.md) and implements `RulesEngine`; get it from `RulesModule.create_rules()`. `RulesModule.card_errors(definitions)` maps the cards the rules cannot play to the reason; the board reports them and leaves them out. `MatchState.catalog` holds the public definitions for effects that create cards.

Rules roll a six-sided die for each logical seat, reroll ties and begin with the higher result. `opening_rolls` contains the final two values in seat order. Sessions set `opening` while revealing those values and block actions and AI until the reveal completes; online, the host waits for initial acknowledgement before timing the reveal. Protocol version 3 includes these public fields, and the `max_health` and `keywords` of visible units, without exposing the match seed or hidden cards.

`MultiplayerProvider` defines `connect_service()`, `create_room(code)`, `join_room(code)`, `close_admission()`, `send_message(recipient_id, data)` and `close()`, with connection, room, membership, verified-sender message and interruption signals. A production adapter must implement the contract; the base class is not a usable transport. `MatchLobby` shares `DeckLibrary`, validates compatibility and readiness, then hands the provider to the existing session. The online module creates the provider from `modules/online/gdsync_provider.tscn` and the lobby. The adapter loads SDK 1.0.2 only on connection and restores an inert `GDSync` autoload on shutdown. Configure client keys through the supplied example or runtime environment; never put service dependencies into rules or `core/`. `open_online(provider)` supports explicit integration and tests.

See [architecture](https://github.com/blkdmr/OpenTCG/blob/main/docs/ARCHITECTURE.md), [verification](https://github.com/blkdmr/OpenTCG/blob/main/docs/TESTING.md) and [online implementation status](https://github.com/blkdmr/OpenTCG/blob/main/docs/MULTIPLAYER.md).

## Configurable enemies

`EnemyAI` in `modules/enemy_ai/enemy_ai.gd` is the supplied implementation of `Opponent`. Inside the [module](modules.md) and in tests it is a preloaded script, not a global class.

| API | Contract |
| --- | --- |
| `EnemyAI.new(deck_csv_path: String, behavior_ini_path: String, create_rules: Callable)` | Read an enemy's CSV deck and INI presentation, search limits, style and optional priorities. `behavior.gd` reads and checks the INI. |
| `validation_error(definitions: Dictionary, starting_hand: int) -> String` | Return an empty string when valid, otherwise a file-specific configuration error. Requires known, unique definition IDs, positive integer quantities, at least `starting_hand + 1` cards, and priorities that name existing cards and keywords. |
| `EnemyAIModule.discover(definitions, starting_hand, directory, create_rules) -> Dictionary` | Return `enemies` and `errors` arrays, scanning subfolders in folder-name order and excluding invalid configurations. |
| `choose_action(observation: MatchState, legal_actions: Array) -> Dictionary` | Return a supplied legal action, or `{}` for an empty list. Deterministic minimax uses copied observations and the installed rules, alpha-beta pruning and iterative deepening. Identical copies of a card are simulated once, and positions reached again in the same decision are not searched twice. At full depth, only attacks (and the change to combat) continue, and either side may stop. |
| `display_name`, `description`, `deck`, `style`, `depth`, `node_budget` | Loaded configuration, outside phases. Style contains four required integer intensities from 0 to 100: `unit_combat`, `spell_removal`, `direct_damage`, `board_development`. Depth counts actions; budget counts simulated actions across all iterative depths per decision. |
| `visited: int`, `completed_depth: int` | Simulations performed and last fully completed depth for the most recent decision. |

Evaluation is own minus opposing material. The default values, which `[weights]`, `[keywords]` and `[targets]` in `behavior.ini` can change, are: life 5, board attack plus current health 2, each remaining keyword 1, hand count 1, maximum energy 3 and available energy 0.5. Each simulated AI action earns its category's style bonus only for positive net material gain after costs and losses. Gains accumulate per branch, capped at 10 per category; the leaf bonus is `0.5 × impact × sum(intensity / 100 × capped gain)`, at most 20 overall with the default impact of 1. `[cards]` bonuses are added per card played, without cap or impact. The first `[phase.*]` whose conditions hold in the real position replaces values for the whole decision. Spells are classified by their result: damage to the opposing player, removal of enemy units or development of your own. Resources, phase changes and opposing actions earn no bonus. Terminal scores are positive/negative infinity, overriding material and style. A winning root action returns immediately, so `completed_depth` may remain zero. The active seat determines maximizing/minimizing at each node, so multiple actions in the same turn keep the same role. Incomplete searches use the last completed iteration; if depth one is incomplete, they choose the best immediate action already evaluated. Strict score comparisons preserve stable tie order. No guarantee applies to threats outside the completed search.

`MatchRules.get_observation()` preserves hidden placeholders and zone counts. Legal-action generation ignores hand cards without definitions, so both seats can draw unknown cards, overdraw and exhaust decks during search without inventing identities. Opposing visible units can attack, change phase and pass. Depth and public information limit prediction: unknown spells and units cannot be played, and future enemy draws also remain unknown. See the [enemy configuration walkthrough](opponents.md) for file formats and validation.
