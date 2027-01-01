# Vanilla Roguelike - Architecture Documentation

This document provides a comprehensive overview of how the Vanilla Roguelike codebase works, including its architecture, design patterns, and data flow.

## Table of Contents

* [Overview](#overview)
* [Core Architecture](#core-architecture)
* [Entity-Component-System Pattern](#entity-component-system-pattern)
* [Game Loop](#game-loop)
* [System Execution Flow](#system-execution-flow)
* [Input and Command Processing](#input-and-command-processing)
* [Event System](#event-system)
* [Maze Generation](#maze-generation)
* [Rendering Pipeline](#rendering-pipeline)
* [Data Flow Examples](#data-flow-examples)
* [Key Design Patterns](#key-design-patterns)

## Overview

Vanilla is a roguelike game written in Ruby that uses an **Entity-Component-System (ECS)** architecture combined with an **event-driven system** for logging and debugging. The game features procedurally generated mazes, turn-based gameplay, and a modular design that makes it easy to extend with new features.

### High-Level Architecture

```mermaid
graph TB
    subgraph "Entry Point"
        A[bin/play.rb]
    end

    subgraph "Game Layer"
        B[Vanilla::Game]
        B --> C[Game Loop]
    end

    subgraph "ECS Coordinator"
        D[Vanilla::World]
        D --> E[Entities]
        D --> F[Systems]
        D --> G[Commands Queue]
        D --> H[Events Queue]
    end

    subgraph "Services"
        I[EventManager]
        J[ServiceRegistry]
        K[Logger]
    end

    subgraph "Rendering"
        L[DisplayHandler]
        M[TerminalRenderer]
    end

    A --> B
    B --> D
    D --> I
    D --> L
    L --> M
    B --> J
    I --> K

    style B fill:#e1f5ff
    style D fill:#fff4e1
    style I fill:#ffe1f5
```

## Core Architecture

The codebase is built around three main pillars:

1. **Entity-Component-System (ECS)**: Separates data (components) from behavior (systems)
2. **Command Pattern**: Encapsulates user actions as command objects
3. **Event System**: Provides decoupled communication and comprehensive logging

### Core Components Relationship

```mermaid
classDiagram
    class World {
        -entities: Hash
        -systems: Array
        -command_queue: Queue
        -event_queue: Queue
        +add_entity()
        +remove_entity()
        +query_entities()
        +add_system()
        +update()
        +queue_command()
        +emit_event()
    }

    class Entity {
        -id: String
        -components: Array
        -component_map: Hash
        -tags: Set
        +add_component()
        +remove_component()
        +has_component?()
        +get_component()
        +add_tag()
    }

    class Component {
        +type()
        +to_hash()
    }

    class System {
        -world: World
        +update()
        +entities_with()
        +emit_event()
        +queue_command()
    }

    class Command {
        +execute()
    }

    class EventManager {
        -subscribers: Hash
        -event_store: EventStore
        +publish()
        +subscribe()
        +query_events()
    }

    World "1" o--> "*" Entity : manages
    World "1" o--> "*" System : manages
    Entity "1" o--> "*" Component : contains
    System --> World : queries
    System --> Entity : processes
    System --> EventManager : emits events
    World --> Command : executes
    World --> EventManager : publishes events
```

## Entity-Component-System Pattern

### Entities

Entities are simple containers with a unique ID. They don't contain logic—only data through components.

```ruby
# Example: Player Entity
player = Entity.new
player.add_component(PositionComponent.new(row: 5, column: 10))
player.add_component(RenderComponent.new(character: '@', color: :white))
player.add_component(HealthComponent.new(max_health: 100))
player.add_tag(:player)
```

### Components

Components are pure data containers. They define *what* an entity is, not *how* it behaves.

**Key Components:**
- `PositionComponent`: Location in the grid
- `RenderComponent`: Visual representation
- `MovementComponent`: Movement capability
- `InputComponent`: Player input state
- `HealthComponent`: Health and damage
- `InventoryComponent`: Item storage
- `ItemComponent`: Item properties

### Systems

Systems contain the logic that operates on entities with specific component combinations. They define *how* entities behave.

**System Priority Order** (registered in `Game#setup_world`, `lib/vanilla/game.rb`):

| Priority | System | Job |
|---|---|---|
| 0 | MazeSystem | Generates the maze for the current level |
| 1 | InputSystem | Blocks on one keypress, turns it into a command |
| 2 | MovementSystem | Moves entities |
| 2.5 | FOVSystem | Recomputes what the player can see |
| 2.6 | MonsterAISystem | On `turn_ended`, after the player acts: monsters step toward visible hostiles |
| 3 | CombatSystem | Resolves attacks and deaths |
| 3 | CollisionSystem | Detects the player reaching stairs or items. Creatures never share a cell: `MovementSystem` turns a move into another creature into a bump |
| 3 | LootSystem | Drops loot from dead monsters |
| 3.5 | ItemUseSystem | Applies an item's effects when the player uses it (via `UseItemCommand`) |
| 3.6 | ItemDropSystem | Puts a dropped item on the floor (via `DropItemCommand`) |
| 3.7 | EquipmentSystem | Equips and unequips items (via `EquipItemCommand`). Combat reads equipped modifiers through `Vanilla::Equipment` |
| 3.8 | MonsterTraitSystem | Monster on-hit traits: poison, steal gold, corrode armor. `CombatSystem` calls it after each hit; poison ticks on `turn_ended` |
| 4 | MonsterSystem | Spawns and despawns monsters |
| 4.5 | HungerSystem | Food clock: one food per turn, starvation damage and death |
| 4.6 | ProgressionSystem | Adds XP from kills and levels up on doubling thresholds |
| 4.7 | RegenerationSystem | Heals 1 HP after 8 turns without damage, not while starving. Trolls (`:regenerate`) heal 1 HP every turn |
| 5 | MessageSystem | Message log, and the menus on `UI::MenuStack` |
| 5.5 | SpeechSystem | Speaks new lines when speech is on (#245) |
| 10 | RenderSystem | Draws the frame |

`World#add_system` keeps systems sorted by priority. Systems with the same priority run in the order they were added, so Combat, Collision and Loot run in that order.

## Game Loop

The game follows a turn-based loop pattern:

```mermaid
sequenceDiagram
    participant User
    participant Game
    participant World
    participant Systems
    participant EventManager

    User->>Game: Start Game
    Game->>World: Initialize
    World->>Systems: Register Systems
    Game->>Systems: Generate Initial Maze

    loop Game Loop (until quit)
        User->>Systems: Press Key
        Systems->>World: Queue Command
        World->>Systems: Update All Systems (priority order)
        Systems->>World: Emit Events
        World->>EventManager: Process Events
        World->>World: Process Commands
        Systems->>Systems: Render Frame
    end

    Game->>World: Cleanup
```

### Game Loop Implementation

```ruby
def game_loop
  @turn = 0
  until @world.quit?
    if message_system&.selection_mode?
      input_system.update(nil)  # Wait for input
      @world.update(nil)         # Process commands
    else
      @world.update(nil)         # Run all systems
      @turn += 1
    end
    render
  end
end
```

## System Execution Flow

Each frame, systems are updated in priority order:

```mermaid
flowchart TD
    A[World#update called] --> B[System Priority 0: MazeSystem]
    B --> C[System Priority 1: InputSystem]
    C --> D[System Priority 2-2.6: Movement, FOV, MonsterAI]
    D --> E[System Priority 3: Combat, Collision, Loot]
    E --> F[System Priority 4-5: Monster, Message]
    F --> G[System Priority 10: RenderSystem]
    G --> H[Process Commands Queue]
    H --> I[Process Events Queue]
    I --> J[Frame Complete]

    style B fill:#e1f5ff
    style C fill:#fff4e1
    style D fill:#ffe1f5
    style E fill:#e1ffe1
    style F fill:#f5e1ff
    style G fill:#ffe1e1
```

### System Update Pattern

Each system follows this pattern:

```ruby
class MovementSystem < System
  def update(_delta_time)
    # 1. Query entities with required components
    movable_entities = entities_with(:position, :movement, :input, :render)

    # 2. Process each entity
    movable_entities.each { |entity| process_entity_movement(entity) }

    # 3. Emit events if needed
    emit_event(:movement_completed, { count: movable_entities.size })
  end
end
```

## Input and Command Processing

Input flows through multiple layers before execution:

```mermaid
sequenceDiagram
    participant Keyboard
    participant KeyboardHandler
    participant InputHandler
    participant InputSystem
    participant World
    participant Command

    Keyboard->>KeyboardHandler: Key Press
    KeyboardHandler->>InputHandler: handle_input(key)
    InputHandler->>InputHandler: Create Command Object
    InputHandler->>World: queue_command(command)
    World->>World: Add to command_queue
    World->>InputSystem: update() called
    InputSystem->>World: process_commands()
    World->>Command: execute(world)
    Command->>World: Modify state / Queue actions
```

### Command Types

- **MoveCommand**: Moves an entity in a direction
- **ExitCommand**: Quits the game
- **ChangeLevelCommand**: Transitions to next level
- **OpenInventoryCommand**: Opens the inventory screen (`i` or `m`)
- **NullCommand**: Handles unknown input (no-op)

### Input Processing Example

```ruby
# InputHandler converts keys to commands
def process_command(key, entity)
  case key
  when 'k' then MoveCommand.new(entity, :north)
  when 'j' then MoveCommand.new(entity, :south)
  when 'h' then MoveCommand.new(entity, :west)
  when 'l' then MoveCommand.new(entity, :east)
  when 'q' then ExitCommand.new
  else NullCommand.new
  end
end
```

## Event System

The event system provides decoupled communication and comprehensive logging:

```mermaid
graph LR
    subgraph "Event Sources"
        A[Systems]
        B[Commands]
        C[World]
    end

    subgraph "Event Flow"
        D[emit_event]
        E[Event Queue]
        F[EventManager]
    end

    subgraph "Event Storage"
        G[FileEventStore]
        H[event_logs/*.jsonl]
    end

    subgraph "Event Subscribers"
        I[Systems]
        J[Loggers]
        K[Visualizers]
    end

    A --> D
    B --> D
    C --> D
    D --> E
    E --> F
    F --> G
    F --> I
    F --> J
    F --> K
    G --> H

    style F fill:#ffe1f5
    style G fill:#e1f5ff
```

### Event Lifecycle

1. **Emission**: System/Command calls `world.emit_event(type, data)`
2. **Queuing**: Event added to `World#event_queue`
3. **Processing**: `World#process_events` called after systems update
4. **Publishing**: `EventManager#publish` stores and delivers to subscribers
5. **Storage**: Events written to JSONL files in `event_logs/`

### Common Events

- `key_pressed`: User pressed a key
- `command_issued`: A command was created
- `entity_moved`: Entity changed position
- `movement_succeeded`: Movement completed successfully
- `collision_detected`: Two entities collided
- `item_picked_up`: Player picked up an item
- `combat_attack`: Combat action initiated

## Maze Generation

Maze generation happens in the `MazeSystem`:

```mermaid
flowchart TD
    A[MazeSystem#update] --> B{Level exists?}
    B -->|No| C[Select Algorithm]
    B -->|Yes| Z[Skip Generation]
    C --> D[Create Grid]
    D --> E[Run Algorithm]
    E --> F[Create Level Object]
    F --> G[Place Player]
    G --> H[Place Stairs]
    H --> I[Spawn Monsters]
    I --> J[Update World]

    style C fill:#e1f5ff
    style E fill:#fff4e1
    style F fill:#ffe1f5
```

### Available Algorithms

1. **Binary Tree**: Creates passages north or east
2. **Aldous-Broder**: Random walk, completely unbiased
3. **Recursive Backtracker**: Default (`MazeSystem`). Long corridors, fewer dead ends
4. **Recursive Division**: Boxy, rectangular mazes

### Grid Structure

```mermaid
classDiagram
    class Grid {
        -rows: Integer
        -columns: Integer
        -cells: Array
        +each_cell()
        +[row, col]
    }

    class Cell {
        -row: Integer
        -column: Integer
        -links: Set
        -tile: Symbol
        +north: Cell
        +south: Cell
        +east: Cell
        +west: Cell
        +linked?()
    }

    class Level {
        -grid: Grid
        -entities: Array
        -difficulty: Integer
        +add_entity()
        +update_grid_with_entities()
    }

    Grid "1" o--> "*" Cell : contains
    Level "1" --> "1" Grid : has
```

## Rendering Pipeline

Rendering happens in the `RenderSystem`:

```mermaid
flowchart TD
    A[RenderSystem#update] --> B[Get Current Level]
    B --> C[Get Grid]
    C --> D[Render Grid Cells]
    D --> E[Render Entities]
    E --> F[Render Messages]
    F --> G[Display to Terminal]

    subgraph "Entity Rendering"
        H[Query entities with RenderComponent]
        I[Get PositionComponent]
        J[Draw character at position]
    end

    E --> H
    H --> I
    I --> J

    style D fill:#e1f5ff
    style E fill:#fff4e1
    style G fill:#ffe1f5
```

### Rendering Process

1. **Grid Rendering**: Draws walls (`#`) and empty spaces (`.`)
2. **Entity Rendering**: Overlays entities (player `@`, stairs `%`, monsters `M`)
3. **Message Rendering**: Displays game messages
4. **Terminal Update**: Flushes to screen

## Data Flow Examples

### Example 1: Player Movement

```mermaid
sequenceDiagram
    participant User
    participant InputHandler
    participant InputSystem
    participant MovementSystem
    participant World
    participant Entity
    participant EventManager

    User->>InputHandler: Press 'k' (north)
    InputHandler->>InputHandler: Create MoveCommand
    InputHandler->>World: queue_command(MoveCommand)
    World->>InputSystem: update()
    InputSystem->>Entity: Set InputComponent.move_direction = :north
    World->>MovementSystem: update()
    MovementSystem->>Entity: Get PositionComponent
    MovementSystem->>World: Check if movement valid
    MovementSystem->>Entity: Update PositionComponent
    MovementSystem->>World: emit_event(:entity_moved)
    World->>EventManager: Publish event
    World->>World: Update grid
    World->>RenderSystem: update()
    RenderSystem->>User: Display updated frame
```

### Example 2: Entity Creation

```mermaid
sequenceDiagram
    participant EntityFactory
    participant World
    participant Entity
    participant Components
    participant Systems

    EntityFactory->>Entity: new Entity
    EntityFactory->>Components: Create PositionComponent
    EntityFactory->>Components: Create RenderComponent
    EntityFactory->>Components: Create HealthComponent
    EntityFactory->>Entity: add_component() for each
    EntityFactory->>World: add_entity(player)
    World->>World: Store in entities hash
    World->>Systems: Systems can now query entity
    Systems->>Entity: Query by components
```

## Key Design Patterns

### 1. Entity-Component-System (ECS)

**Purpose**: Separate data from behavior for flexibility

**Benefits**:
- Easy to add new entity types by composing components
- Systems are reusable across different entity types
- Clear separation of concerns

**Example**:
```ruby
# Create a monster with different components
monster = Entity.new
monster.add_component(PositionComponent.new(row: 10, column: 15))
monster.add_component(RenderComponent.new(character: 'M'))
monster.add_component(HealthComponent.new(max_health: 50))
# No MovementComponent = monster can't move (until AI system adds it)
```

### 2. Command Pattern

**Purpose**: Encapsulate actions as objects

**Benefits**:
- Undo/redo capability (future)
- Command queuing
- Easy to log and replay actions

**Example**:
```ruby
command = MoveCommand.new(player, :north)
world.queue_command(command)
# Command executes later in the game loop
```

### 3. Service Locator Pattern

**Purpose**: Provide global access to services

**Implementation**:
```ruby
Vanilla::ServiceRegistry.register(:game, game)
Vanilla::ServiceRegistry.register(:event_manager, event_manager)

# Access anywhere
game = Vanilla::ServiceRegistry.get(:game)
```

### 4. Observer Pattern (Event System)

**Purpose**: Decouple components through events

**Benefits**:
- Systems don't need direct references
- Easy to add logging and debugging
- Components can react to events without tight coupling

### 5. Factory Pattern

**Purpose**: Centralize entity creation

**Example**:
```ruby
player = EntityFactory.create_player(0, 0)
stairs = EntityFactory.create_stairs(10, 15)
monster = EntityFactory.create_monster(:goblin, 5, 5, 30, 5)
```

## System Interactions

```mermaid
graph TB
    subgraph "Input Flow"
        A[Keyboard] --> B[InputHandler]
        B --> C[Commands]
        C --> D[World Command Queue]
    end

    subgraph "System Processing"
        D --> E[InputSystem]
        E --> F[MovementSystem]
        F --> G[CollisionSystem]
        G --> H[MonsterSystem]
    end

    subgraph "Output Flow"
        H --> I[RenderSystem]
        I --> J[Terminal]
    end

    subgraph "Event Flow"
        E --> K[Event Queue]
        F --> K
        G --> K
        H --> K
        K --> L[EventManager]
        L --> M[Event Storage]
    end

    style E fill:#e1f5ff
    style F fill:#fff4e1
    style G fill:#ffe1f5
    style H fill:#e1ffe1
    style I fill:#ffe1e1
    style L fill:#f5e1ff
```

## File Organization

```
lib/vanilla/
├── game.rb              # Main game class and loop
├── world.rb             # ECS coordinator
├── entities/            # Entity definitions
│   ├── entity.rb
│   ├── player.rb
│   └── monster.rb
├── components/          # Component data structures
│   ├── component.rb
│   ├── position_component.rb
│   ├── render_component.rb
│   └── ...
├── systems/             # System logic
│   ├── system.rb
│   ├── movement_system.rb
│   ├── collision_system.rb
│   └── ...
├── commands/            # Command objects
│   ├── command.rb
│   ├── move_command.rb
│   └── ...
├── events/              # Event system
│   ├── event_manager.rb
│   ├── event.rb
│   └── storage/
├── algorithms/           # Maze generation
│   ├── binary_tree.rb
│   └── ...
└── renderers/           # Rendering
    └── terminal_renderer.rb
```

## Key Takeaways

1. **ECS Architecture**: Entities are data containers, Systems contain logic, Components define capabilities
2. **Turn-Based Loop**: Game processes input → updates systems → renders → repeats
3. **Priority-Based Systems**: Systems run in a specific order to ensure correct execution
4. **Event-Driven**: Systems communicate through events, enabling logging and debugging
5. **Command Pattern**: User actions are encapsulated as command objects
6. **Modular Design**: Easy to add new features by creating new components and systems

## Extending the Codebase

To add a new feature:

1. **Create Components**: Define data structures for your feature
2. **Create System**: Implement logic that processes entities with your components
3. **Register System**: Add it to the World with appropriate priority
4. **Create Commands** (if needed): For user interactions
5. **Emit Events**: For logging and other systems to react

Example: Adding a combat system
- Components: `CombatComponent`, `DamageComponent`
- System: `CombatSystem` (processes entities with combat components)
- Commands: `AttackCommand`
- Events: `combat_attack`, `combat_damage`, `combat_death`

## Design Rationale

- **ECS over class hierarchies.** A monster, the player and an item differ by which components they carry, not by subclass. New behaviour is a new component plus a system that queries for it. This is the main teaching point of the companion book.
- **Commands for input.** `InputHandler` returns command objects instead of acting directly. Specs can build and execute a command without a terminal, and the headless harness drives the real dispatch path with scripted keys.
- **Events for everything observable.** Systems publish events instead of logging ad hoc. The same stream feeds `event_logs/`, the visualizer, and the replay tapes in `spec/fixtures/tapes/`, which fail any PR that changes behaviour.
- **One seed per run.** `Game#start` calls `srand(seed)`, so a seed reproduces a run. Bug reports and tapes depend on this.
- **Plain Ruby.** The runtime needs only the standard library plus `i18n` and `logger`. No game framework, no curses.

## Where This Design Strains

These are known limits. Read them before a large change.

- **Input blocks inside a system.** `InputSystem#update` waits on the keyboard, so the game is strictly turn-based. Animation or real-time play would need input moved out of the system loop. The headless harness works around it by not registering `InputSystem`.
- **Two paths through a frame.** When a menu is open, `Game#game_loop` runs input, events and messages by hand, then calls `World#update` with `skip: [input_system]` so it does not block for a second key. Changes to frame order must be checked in both paths.
- **Global services.** `ServiceRegistry` makes systems reachable from anywhere. This couples systems that the ECS split was meant to keep apart.
- **MessageSystem is large.** It owns the message log and opens every menu on `Vanilla::UI::MenuStack`: fight, loot, inventory and item actions (#239, #240). `Messages::InventoryMenu` builds the inventory screens. It is the most likely place for a change to have side effects.
- **One shared random stream.** Every `rand` call draws from the global seed. Adding or reordering a `rand` call shifts every later roll and will change the replay tapes. That is expected; re-record them in the same PR.
- **Linear entity queries.** `World#query_entities` scans every entity. Fine at current map sizes; large maps or many entities would need an index.
- **Two presentations.** `RenderSystem` draws either the visual frame (`TerminalRenderer`, `Screen`) or, in screen reader mode, hands the world to `Renderers::LinearPresenter`, which prints only new labelled lines (#244). Both read the same messages, menus and status; neither changes game state.
- **Text rows, not cells.** `TerminalRenderer` builds each frame as lines of text and `Screen` rewrites the rows that changed (#237). In a terminal narrower than the frame, wrapped lines put later rows out of place. Neither narrow terminals nor resizing is handled yet.

