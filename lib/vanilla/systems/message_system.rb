# frozen_string_literal: true

require_relative 'system'
require_relative '../messages/message'
require_relative '../messages/death_message'
require_relative '../messages/message_log'
require_relative '../messages/message_manager'
require_relative '../messages/inventory_menu'
require_relative '../messages/history_menu'
require_relative '../messages/settings_menu'
require_relative '../messages/status_summary'
require_relative '../messages/words'
require_relative '../ui'

module Vanilla
  module Systems
    class MessageSystem < System
      MAX_MESSAGES = 100
      Words = Vanilla::Messages::Words
      UI = Vanilla::UI
      InventoryMenu = Vanilla::Messages::InventoryMenu
      HistoryMenu = Vanilla::Messages::HistoryMenu
      SettingsMenu = Vanilla::Messages::SettingsMenu
      # Pause on danger (#243): HP at a quarter or below
      LOW_HEALTH_SHARE = 0.25

      # Keys inside a menu on the menu stack (#239). j and k move the focus
      # there, because the map is not taking moves while a menu is open.
      FOCUS_UP_KEYS = ['k', "\e[A"].freeze
      FOCUS_DOWN_KEYS = ['j', "\e[B"].freeze
      ENTER_KEYS = ["\r", "\n"].freeze
      ESCAPE_KEY = "\e"
      # Inventory sections and search (#240)
      SECTION_LEFT_KEY = "\e[D"
      SECTION_RIGHT_KEY = "\e[C"
      SEARCH_KEY = '/'
      BACKSPACE_KEYS = ["\u007F", "\b"].freeze
      # Message history scrolling (#240)
      SCROLL_OLDER_KEY = "\e[A"
      SCROLL_NEWER_KEY = "\e[B"
      PAGE_OLDER_KEY = "\e[5~"
      PAGE_NEWER_KEY = "\e[6~"
      # Screens with a search, where q is typed rather than quitting
      SEARCHABLE_SCREENS = [:inventory, :history].freeze
      FRESH_SCREEN_VIEW = { section: 0, query: '', typing: false, scroll: 0 }.freeze

      # Events that become lines in the message log, in subscription order.
      SUBSCRIBED_EVENTS = [
        :entity_moved, :monster_spawned, :monster_despawned, :entities_collided,
        :level_transition_requested, :level_transitioned, :item_picked_up,
        :combat_attack, :combat_damage, :combat_miss, :combat_death, :player_died,
        :hunger_status_changed, :level_up, :combat_flee_success, :combat_flee_failed, :loot_dropped,
        :turn_ended, :poisoned, :poison_damage, :poison_ended, :gold_stolen, :armor_corroded
      ].freeze

      # --- Initialization ---
      def initialize(world)
        super
        @message_queue = []
        @logger = Vanilla::Logger.instance
        @manager = Vanilla::Messages::MessageManager.new
        @last_collision_data = nil
        @last_loot_data = nil
        @menu_stack = UI::MenuStack.new(emit: ->(type, data) { emit_event(type, data) },
                                        wrap: -> { Vanilla::Settings.current.menu_wrap })
        # Pause on danger (#243) compares each turn with the last: UI state,
        # like the menu stack.
        @seen_monster_ids = []
        @last_health_share = 1.0
        # The open screen's section, search and scroll. UI state, like the
        # menu stack: never saved, never read by game systems.
        @screen_view = FRESH_SCREEN_VIEW
        SUBSCRIBED_EVENTS.each { |event_type| @world.subscribe(event_type, self) }
        Vanilla::ServiceRegistry.register(:message_system, self)
      end

      # --- Core Lifecycle Methods ---
      def update(_delta_time)
        @logger.debug("[MessageSystem] update() called, queue size: #{@message_queue.size}")
        process_message_queue
      end

      def render(renderer)
        @manager.render(renderer, menu: menu)
      end

      # The open full-screen menu (#240), as lines of text.
      def screen_lines
        @manager.panel.screen_lines(menu)
      end

      # --- Interaction/State Methods ---
      # The open menu (fight, loot, inventory, item actions), or nil (#239, #240).
      def menu
        @menu_stack.top
      end

      # Whether a menu is open. The game loop reads keys for it, not the map.
      def selection_mode?
        !menu.nil?
      end

      def valid_menu_option?(key)
        menu&.keys&.include?(key) || false
      end

      # i or m on the map (#240): the inventory as a full screen, on All with
      # no search.
      def open_inventory
        @screen_view = FRESH_SCREEN_VIEW
        show_inventory
      end

      # p or Ctrl-P, ? and o on the map (#240, #243): the message history,
      # help or settings.
      # @param screen [Symbol] :history, :help or :settings
      def open_screen(screen)
        @screen_view = FRESH_SCREEN_VIEW
        case screen
        when :help then @menu_stack.open(HistoryMenu.help_menu)
        when :settings then @menu_stack.open(SettingsMenu.settings_menu(Vanilla::Settings.current))
        else show_history
        end
      end

      # t (#244): the whole situation as one line in the log
      def add_status_summary
        add_message(Vanilla::Messages::StatusSummary.text(@world), category: :status)
        process_message_queue
      end

      # The first launch (#243): how do you want to play?
      def open_presets
        @menu_stack.open(SettingsMenu.presets_menu)
      end

      # Whether the player is typing a search. Then q is a letter, not Quit.
      def typing?
        SEARCHABLE_SCREENS.include?(menu&.id) && @screen_view[:typing]
      end

      # A key pressed while a menu on the stack is open: move the focus,
      # choose, or Esc. A menu the player must answer ignores Esc.
      def handle_menu_key(key)
        return if menu&.id == :inventory && handle_inventory_key(key)
        return if menu&.id == :history && handle_history_key(key)

        lettered = menu&.lettered?
        option = case key
                 when *focus_keys(FOCUS_UP_KEYS, lettered) then @menu_stack.move_focus(-1)
                 when *focus_keys(FOCUS_DOWN_KEYS, lettered) then @menu_stack.move_focus(1)
                 when *ENTER_KEYS then @menu_stack.choose_focused
                 when ESCAPE_KEY then @menu_stack.cancel
                 else @menu_stack.choose(key)
                 end
        act_on(option) if option.is_a?(UI::Option)
      end

      # What a chosen option on the menu stack does. The menu is already
      # closed, so a choice that can't happen leaves no menu behind (#208).
      def act_on(option)
        @logger.info("[MessageSystem] Chose #{option.action} from the menu")
        case option.action
        when :attack then handle_attack_monster_callback
        when :run_away then handle_run_away_callback
        when :pick_up_loot then handle_pickup_loot_callback
        when :leave_loot then handle_ignore_loot_callback
        when :select_item then open_item_actions(option.target)
        when :use_item, :drop_item, :toggle_equip then handle_item_action_callback(option.action, option.target)
        when :change_setting then change_setting(option.target)
        when :choose_preset then apply_settings(Vanilla::Settings::PRESETS.fetch(option.target)[:settings])
        end
        process_message_queue
      end

      def handle_attack_monster_callback
        return unless @last_collision_data

        player = @world.get_entity(@last_collision_data[:entity_id])
        monster = @world.get_entity(@last_collision_data[:other_entity_id])
        
        # Check if entities still exist (monster might have died)
        unless player && monster
          @logger.warn("[MessageSystem] Cannot attack: player or monster no longer exists. Clearing collision data.")
          @last_collision_data = nil
          return
        end

        # A bump leaves the two on neighbouring cells (#229). Check they still are.
        unless adjacent?(player, monster)
          @logger.warn("[MessageSystem] Cannot attack: player and monster are no longer next to each other. Clearing collision data.")
          @last_collision_data = nil
          return
        end

        # Create and execute attack command immediately
        attack_command = Vanilla::Commands::AttackCommand.new(player, monster)
        attack_command.execute(@world)
        @logger.info("[MessageSystem] Executed AttackCommand immediately for player #{player.id} -> monster #{monster.id}")
        
        # Process events immediately so combat messages appear
        # Use send to access private method
        @world.send(:process_events) if @world.respond_to?(:process_events, true)
        
        # Update message system to process any queued messages
        update(nil)
      end

      def handle_run_away_callback
        return unless @last_collision_data

        player = @world.get_entity(@last_collision_data[:entity_id])
        monster = @world.get_entity(@last_collision_data[:other_entity_id])

        # Check if entities still exist
        unless player && monster
          @logger.warn("[MessageSystem] Cannot run away: player or monster no longer exists. Clearing collision data.")
          @last_collision_data = nil
          return
        end

        # Create and queue run away command
        run_away_command = Vanilla::Commands::RunAwayCommand.new(player, monster)
        @world.queue_command(run_away_command)
        @logger.info("[MessageSystem] Queued RunAwayCommand for player #{player.id} from monster #{monster.id}")
      end

      # --- Event Handling ---
      def handle_event(event_type, data)
        case event_type
        when :entity_moved
          # Steps are not news: they stay in the log file, not the panel (#236).
          @logger.debug("[MessageSystem] Entity #{data[:entity_id]} moved to #{data[:new_position]}")
        when :monster_spawned
          spawned = Words.sentence_start(Words.with_article(@world.get_entity(data[:monster_id])&.name))
          add_message("monster.spawned", metadata: { monster: spawned, x: data[:position][:row], y: data[:position][:column] },
                                         importance: :normal)
        when :monster_despawned
          # The kill message already says it died (#236).
          @logger.debug("[MessageSystem] Monster #{data[:monster_id]} despawned")
        when :entities_collided
          @logger.debug("[MessageSystem] Handling entities_collided event: entity_id=#{data[:entity_id]}, other_entity_id=#{data[:other_entity_id]}")
          entity = @world.get_entity(data[:entity_id])
          other = @world.get_entity(data[:other_entity_id])
          @logger.debug("[MessageSystem] Entity: #{entity&.id}, tags: #{entity&.tags&.inspect}, Other: #{other&.id}, tags: #{other&.tags&.inspect}")
          player, monster = player_monster_pair(entity, other)
          if player && monster
            @logger.info("[MessageSystem] Player-monster collision detected, adding combat message")
            # Normalise collision data so the attack/run-away callbacks always read
            # the player as the actor and the monster as the target, regardless of
            # which entity moved into the other.
            @last_collision_data = {
              entity_id: player.id,
              other_entity_id: monster.id,
              position: data[:position]
            }
            add_message("combat.collision",
              metadata: { enemy: Words.with_article(monster.name), x: data[:position][:row], y: data[:position][:column] },
              importance: :high,
              category: :combat)
            process_message_queue
            # Bump to attack (#243, Proposal 014 D2): no Fight/Run menu
            if Vanilla::Settings.current.bump_to_attack
              handle_attack_monster_callback
            else
              open_fight_menu(monster)
            end
          elsif entity&.has_tag?(:player) && other&.has_tag?(:stairs)
            add_message("level.stairs_found", importance: :normal)
            process_message_queue
          else
            @logger.debug("[MessageSystem] Collision not handled: entity tags don't match player-monster or player-stairs")
          end
        when :level_transition_requested
          add_message("level.stairs_found", importance: :normal)
        when :level_transitioned
          add_message("level.descended", metadata: { level: data[:difficulty] }, importance: :high)
        when :item_picked_up
          add_message("item.picked_up", metadata: { item: data[:item_name] || "item" }, importance: :normal)
        when :combat_attack
          handle_combat_attack(data)
        when :combat_damage
          handle_combat_damage(data)
        when :combat_miss
          handle_combat_miss(data)
        when :combat_death
          handle_combat_death(data)
        when :player_died then handle_player_died(data)
        when :hunger_status_changed then add_message("hunger.#{data[:to]}", importance: :warning, category: :system)
        when :level_up then handle_level_up(data)
        when :combat_flee_success
          handle_flee_success(data)
        when :combat_flee_failed
          handle_flee_failed(data)
        when :loot_dropped
          handle_loot_dropped(data)
        when :turn_ended then check_danger
        when :poisoned, :poison_damage, :poison_ended, :gold_stolen, :armor_corroded then handle_trait(event_type, data)
        end
      end

      # --- Message Logging Helpers ---
      def log_message(key, options = {})
        @manager.log_translated(key, **options)
      end

      def log_success(key, metadata = {})
        @manager.log_success(key, metadata)
      end

      def log_warning(key, metadata = {})
        @manager.log_warning(key, metadata)
      end

      def log_critical(key, metadata = {})
        @manager.log_critical(key, metadata)
      end

      def get_recent_messages(limit = 10)
        @manager.get_recent_messages(limit)
      end

      def add_message(key, metadata: {}, importance: :normal, options: [], category: :system)
        message = { key: key, metadata: metadata, importance: importance, options: options, category: category, timestamp: Time.now }
        @message_queue << message
        @logger.debug("[MessageSystem] Added message to queue: #{key}, queue size now: #{@message_queue.size}")
        trim_message_queue if @message_queue.size > MAX_MESSAGES
      end

      # Check if we're currently in combat mode (combat collision active)
      def in_combat_mode?
        !@last_collision_data.nil? || menu&.must_choose? || false
      end
      
      # Handle item action (use, drop)
      def handle_item_action_callback(action, item_id)
        player = @world.get_entity_by_name('Player')
        item = player_inventory&.items&.find { |i| i.id == item_id }
        return unless item

        case action
        when :use_item
          handle_use_item(player, item)
        when :drop_item
          handle_drop_item(player, item)
        when :toggle_equip
          handle_toggle_equip(player, item)
        end
      end

      # Equip or unequip an item (#180): EquipItemCommand does the work and ends the turn.
      def handle_toggle_equip(player, item)
        return unless Vanilla::Commands::EquipItemCommand.new(player, item).execute(@world)

        key = Vanilla::Messages::InventoryMenu.equipped?(item) ? "inventory.item_equipped" : "inventory.item_unequipped"
        add_message(key, metadata: { item: item_label(item) }, importance: :normal, category: :system)
        close_item_menu
      end
      
      # Use an item (#164): UseItemCommand does the work and ends the turn.
      def handle_use_item(player, item)
        used = Vanilla::Commands::UseItemCommand.new(player, item).execute(@world)
        key = used ? "inventory.item_used" : "inventory.cannot_use"
        add_message(key, metadata: { item: item_label(item) }, importance: used ? :normal : :warning, category: :system)
        close_item_menu
      end

      # Drop an item (#164): DropItemCommand does the work and ends the turn.
      def handle_drop_item(player, item)
        return unless Vanilla::Commands::DropItemCommand.new(player, item).execute(@world)

        add_message("inventory.item_dropped", metadata: { item: item_label(item) }, importance: :normal, category: :system)
        close_item_menu
      end

      # --- Private Implementation Details ---
      private

      # After an item action the result shows in the log, on the map.
      def close_item_menu
        process_message_queue
        @menu_stack.clear
      end

      # The item actions screen, above the inventory, so Esc goes back to it.
      def open_item_actions(item_id)
        item = player_inventory&.items&.find { |i| i.id == item_id }
        return unless item

        show_inventory(focus_item_id: item_id)
        @menu_stack.push(InventoryMenu.actions_menu(item))
      end

      # The inventory in its current section and search. replace: swap the
      # open inventory for the new view without reopening it.
      def show_inventory(focus_item_id: nil, replace: false)
        inventory = player_inventory
        return unless inventory

        inventory_menu = InventoryMenu.inventory_menu(inventory, **@screen_view.slice(:section, :query, :typing))
        focus = inventory_menu.options.index { |option| option.target == focus_item_id } || 0
        inventory_menu = inventory_menu.with(focus: focus)
        replace ? @menu_stack.replace_top(inventory_menu) : @menu_stack.open(inventory_menu)
      end

      # Sections, search and typing in the inventory. Returns true when it used
      # the key; other keys go to the usual menu handling.
      def handle_inventory_key(key)
        return type_search_key(key) if @screen_view[:typing]

        case key
        when SECTION_LEFT_KEY then change_view(section: step_section(-1))
        when SECTION_RIGHT_KEY then change_view(section: step_section(1))
        when SEARCH_KEY then change_view(typing: true, section: 0) # search covers every item
        else return clear_search_key(key)
        end
        true
      end

      # Scrolling and search in the message history. Returns true when it used
      # the key.
      def handle_history_key(key)
        return type_search_key(key) if @screen_view[:typing]

        case key
        when SCROLL_OLDER_KEY then scroll_history(1)
        when SCROLL_NEWER_KEY then scroll_history(-1)
        when PAGE_OLDER_KEY then scroll_history(HistoryMenu::PAGE)
        when PAGE_NEWER_KEY then scroll_history(-HistoryMenu::PAGE)
        when SEARCH_KEY then change_view(typing: true)
        else return clear_search_key(key)
        end
        true
      end

      # The first Esc clears a search; with no search, Esc goes back as usual.
      def clear_search_key(key)
        return false unless key == ESCAPE_KEY && !@screen_view[:query].empty?

        change_view(query: '', scroll: 0)
        true
      end

      def scroll_history(delta)
        limit = HistoryMenu.max_scroll(history_messages, @screen_view[:query])
        change_view(scroll: (@screen_view[:scroll] + delta).clamp(0, limit))
      end

      def show_history(replace: false)
        history_menu = HistoryMenu.history_menu(history_messages, **@screen_view)
        replace ? @menu_stack.replace_top(history_menu) : @menu_stack.open(history_menu)
      end

      # Oldest first, as the history screen lists them
      def history_messages
        @manager.get_recent_messages(Vanilla::Messages::MessageManager::HISTORY_SIZE).reverse
      end

      # While typing: letters add to the search, Backspace takes one back,
      # Enter keeps it, Esc clears it.
      def type_search_key(key)
        query = @screen_view[:query]
        case key
        when *ENTER_KEYS then change_view(typing: false)
        when ESCAPE_KEY then change_view(typing: false, query: '')
        when *BACKSPACE_KEYS then change_view(query: query[0...-1], scroll: 0)
        else change_view(query: query + key, scroll: 0) if key.match?(/\A[[:print:]]\z/)
        end
        true
      end

      # Update the open screen's view and redraw it in place.
      def change_view(**changes)
        @screen_view = @screen_view.merge(changes)
        menu&.id == :history ? show_history(replace: true) : show_inventory(replace: true)
      end

      def step_section(delta)
        (@screen_view[:section] + delta) % InventoryMenu::SECTIONS.size
      end

      def player_inventory
        @world.get_entity_by_name('Player')&.get_component(:inventory)
      end

      # Lettered lists use j and k as letters: only the arrows move there.
      def focus_keys(keys, lettered)
        lettered ? keys.grep(/\A\e/) : keys
      end

      def item_label(item)
        item.get_component(:item)&.name || item.name || "item"
      end

      # "10 gold and a dagger"
      # ["10 gold", "a dagger"]
      def loot_parts(gold, items)
        parts = []
        parts << "#{gold} gold" if gold.positive?
        parts + items.map { |item| Words.with_article(item_label(item)) }
      end

      def process_message_queue
        return if @message_queue.empty?

        @logger.debug("[MessageSystem] Processing #{@message_queue.size} messages from queue")
        @message_queue.each do |msg|
          @logger.debug("[MessageSystem] Processing message: #{msg[:key]}, category: #{msg[:category]}")
          @manager.log_translated(msg[:key], importance: msg[:importance], category: msg[:category] || :system, options: msg[:options], **msg[:metadata])
        end
        @message_queue.clear
      end

      def trim_message_queue
        @message_queue.sort_by! { |msg| [msg[:timestamp], importance_value(msg[:importance])] }
        @message_queue = @message_queue.last(MAX_MESSAGES)
      end

      def importance_value(importance)
        { critical: 3, high: 2, normal: 1, low: 0 }[importance] || 0
      end

      def handle_combat_attack(data)
        # Combat attack event is logged, but we wait for damage/miss to show message
        # This is handled in handle_combat_damage or handle_combat_miss
      end

      def handle_combat_miss(data)
        attacker = @world.get_entity(data[:attacker_id])
        target = @world.get_entity(data[:target_id])
        return unless attacker && target

        if attacker&.has_tag?(:player)
          # Player missed
          add_message("combat.player_miss", metadata: { enemy: Words.noun(target.name) }, importance: :normal, category: :combat)
          process_message_queue # Process immediately so message appears during combat
        elsif target&.has_tag?(:player)
          # Enemy missed player
          add_message("combat.enemy_miss", metadata: { enemy: Words.noun(attacker.name) }, importance: :normal, category: :combat)
          process_message_queue # Process immediately so message appears during combat
        end
      end

      def handle_combat_damage(data)
        target = @world.get_entity(data[:target_id])
        source = data[:source_id] ? @world.get_entity(data[:source_id]) : nil
        return unless target

        attacker = source || @world.get_entity(data[:attacker_id]) rescue nil
        damage = data[:damage] || 0

        if attacker&.has_tag?(:player)
          # Player attacked something
          add_message("combat.player_hit", metadata: { enemy: Words.noun(target.name), damage: damage }, importance: :normal, category: :combat)
          process_message_queue # Process immediately so message appears during combat
        elsif target&.has_tag?(:player)
          # Player was attacked
          # The attacker may already be gone from the world (#249)
          attacker_name = attacker&.name || data[:source_name]
          add_message("combat.enemy_hit", metadata: { enemy: Words.noun(attacker_name), damage: damage }, importance: :high, category: :combat)
          process_message_queue # Process immediately so message appears during combat
        end
      end

      # Monster traits (#189). Only what happens to the player is logged.
      def handle_trait(event_type, data)
        return unless @world.get_entity(data[:entity_id])&.has_tag?(:player)

        end_fight if event_type == :gold_stolen
        key, metadata = trait_message(event_type, data)
        add_message(key, metadata: metadata, importance: :high, category: :combat)
        process_message_queue
      end

      # The thief broke off the fight: the Fight/Run question is settled.
      def end_fight
        @last_collision_data = nil
        @menu_stack.clear if menu&.must_choose?
      end

      def trait_message(event_type, data)
        case event_type
        when :poisoned then ['status.poisoned', { enemy: Words.noun(data[:source_name]) }]
        when :poison_damage then ['status.poison_damage', { damage: data[:damage] }]
        when :poison_ended then ['status.poison_ended', {}]
        when :gold_stolen then ['combat.gold_stolen', { enemy: Words.noun(data[:thief_name]), amount: data[:amount] }]
        when :armor_corroded
          ['combat.armor_corroded',
           { enemy: Words.noun(data[:source_name]), item: Words.noun(data[:item_name]), defense: data[:defense] }]
        end
      end

      def handle_combat_death(data)
        # Entity may have been removed from world, so we need to check if it exists
        # or use the data we have
        entity = @world.get_entity(data[:entity_id])
        killer = data[:killer_id] ? @world.get_entity(data[:killer_id]) : nil

        # Get entity name before it's removed, or use a default
        entity_name = entity&.name || data[:entity_name] || "enemy"

        # Clear collision data if the dead entity was involved in the last collision
        if @last_collision_data &&
           (@last_collision_data[:entity_id] == data[:entity_id] ||
            @last_collision_data[:other_entity_id] == data[:entity_id])
          @logger.debug("[MessageSystem] Clearing collision data because entity #{data[:entity_id]} died")
          @last_collision_data = nil
          # The question is settled: no Fight/Run menu for a dead monster
          @menu_stack.clear if menu&.must_choose?
        end

        if killer&.has_tag?(:player)
          add_message("combat.player_kill", metadata: { enemy: Words.noun(entity_name) }, importance: :high, category: :combat)
          process_message_queue
        end
        # A player death is announced by handle_player_died, which knows the cause.
      end

      def handle_player_died(data)
        @menu_stack.clear
        key, metadata = Vanilla::Messages::DeathMessage.for(data)
        add_message(key, metadata: metadata, importance: :critical, category: :combat)
        process_message_queue
      end

      # Only the player's level-ups are worth a line in the log (#183).
      def handle_level_up(data)
        return unless @world.get_entity(data[:entity_id])&.has_tag?(:player)

        add_message("progression.level_up", metadata: { level: data[:level] }, importance: :success, category: :system)
      end

      def handle_flee_success(data)
        # Clear collision data and options since player fled
        @last_collision_data = nil
        add_message("combat.flee_success", importance: :normal, category: :combat)
        process_message_queue
      end

      # Gold goes straight into the purse (Proposal 014, D4). Items open a menu
      # titled with what dropped; Esc leaves them.
      def handle_loot_dropped(data)
        loot = data[:loot] || {}
        gold = loot[:gold].to_i
        items = loot[:items] || []
        @logger.info("[MessageSystem] Loot dropped - gold: #{gold}, items: #{items.size} (#{items.map { |i| i.name || i.id }.join(', ')})")

        take_gold(gold) if gold.positive?
        return if items.empty?

        @last_loot_data = { items: items, position: data[:position] }
        process_message_queue
        open_loot_menu(data[:monster_name], items)
      end

      def handle_pickup_loot_callback
        return unless @last_loot_data

        items = @last_loot_data[:items]
        @last_loot_data = nil
        player = @world.get_entity_by_name('Player')
        inventory = player&.get_component(:inventory)
        return @logger.warn("[MessageSystem] Player has no inventory; cannot pick up loot") unless inventory

        added = items.select do |item|
          @world.add_entity(item) unless @world.get_entity(item.id)
          inventory.add(item).tap { |ok| @logger.warn("[MessageSystem] Inventory full; left #{item.name}") unless ok }
        end
        return if added.empty?

        add_message("loot.picked_up", metadata: { items: Words.list(loot_parts(0, added)) }, importance: :normal, category: :system)
        @logger.info("[MessageSystem] Player picked up loot: #{added.map(&:name).join(', ')}")
      end

      def handle_ignore_loot_callback
        return unless @last_loot_data

        @last_loot_data = nil
        add_message("loot.ignored", importance: :normal, category: :system)
        @logger.info("[MessageSystem] Player ignored loot")
      end

      def handle_flee_failed(data)
        monster = @world.get_entity(data[:monster_id])
        add_message("combat.flee_failed", metadata: { enemy: Words.noun(monster&.name) }, importance: :high, category: :combat)
        process_message_queue
      end

      # One step of a setting, saved at once; the screen stays on it (#243)
      def change_setting(key)
        settings = Vanilla::Settings.current
        apply_settings(settings.with(key => settings.next_value(key)))
        @menu_stack.open(SettingsMenu.settings_menu(Vanilla::Settings.current, key))
      end

      # Use these settings from now on, save them, and switch the theme.
      def apply_settings(settings)
        Vanilla::ServiceRegistry.register(:settings, settings)
        path = Vanilla::ServiceRegistry.get(:settings_path)
        settings.save(path) if path
        theme = Vanilla::Theme.select(env: ENV, no_color: Vanilla::ServiceRegistry.get(:no_color) || false,
                                      name: settings.theme)
        Vanilla::ServiceRegistry.register(:theme, theme)
      end

      # Pause on danger (#243, COGA 4.9.1): after a turn, stop for a key when
      # HP first falls to a quarter or below, or a monster comes into view.
      def check_danger
        reason = [low_health_reason, new_monster_reason].compact.first
        return unless reason && Vanilla::Settings.current.pause_on_danger && menu.nil?

        go_on = UI::Option.new(key: '1', label: I18n.t('menu.option.go_on'), action: :resume)
        @menu_stack.open(UI::Menu.new(title: reason, options: [go_on], cancel: go_on.with(key: 'esc', label: 'go on')))
      end

      def low_health_reason
        health = @world.get_entity_by_name('Player')&.get_component(:health)
        return unless health

        share = health.current_health.fdiv(health.max_health)
        crossed = share <= LOW_HEALTH_SHARE && @last_health_share > LOW_HEALTH_SHARE
        @last_health_share = share
        I18n.t('menu.title.pause_health', current: health.current_health, max: health.max_health) if crossed
      end

      # Monsters the player can see now that they couldn't see last turn
      def new_monster_reason
        visible = visible_monsters
        new_monster = visible.find { |monster| !@seen_monster_ids.include?(monster.id) }
        @seen_monster_ids = visible.map(&:id)
        return unless new_monster

        I18n.t('menu.title.pause_monster', monster: Words.sentence_start(Words.with_article(new_monster.name)))
      end

      def visible_monsters
        visibility = @world.get_entity_by_name('Player')&.get_component(:visibility)
        return [] unless visibility

        @world.query_entities([:position]).select do |entity|
          position = entity.get_component(:position)
          entity.has_tag?(:monster) && visibility.tile_visible?(position.row, position.column)
        end
      end

      # "You pick up 10 gold. You have 10 gold."
      def take_gold(amount)
        player = @world.get_entity_by_name('Player')
        return unless player

        player.add_component(Vanilla::Components::CurrencyComponent.new(0, :gold)) unless player.has_component?(:currency)
        currency = player.get_component(:currency)
        currency.value += amount
        add_message("loot.picked_up_gold", metadata: { items: "#{amount} gold", total: currency.value },
                                           importance: :normal, category: :system)
      end

      # "Fight the orc?" with Attack and Run away. No Esc: the player must choose.
      def open_fight_menu(monster)
        options = [
          UI::Option.new(key: '1', label: I18n.t('menu.option.attack'), detail: nil, action: :attack),
          UI::Option.new(key: '2', label: I18n.t('menu.option.run_away'), detail: nil, action: :run_away)
        ]
        @menu_stack.open(UI::Menu.new(title: I18n.t('menu.title.fight', enemy: Words.noun(monster.name)),
                                      options: options, focus: 0, cancel: nil))
      end

      # "The goblin dropped an apple and a mace", with Pick up and Leave. Esc leaves.
      def open_loot_menu(monster_name, items)
        leave = UI::Option.new(key: 'esc', label: I18n.t('menu.option.leave_loot').downcase, detail: nil, action: :leave_loot)
        options = [
          UI::Option.new(key: '1', label: I18n.t('menu.option.pickup_loot'), detail: nil, action: :pick_up_loot),
          leave.with(key: '2', label: I18n.t('menu.option.leave_loot'))
        ]
        title = I18n.t('menu.title.loot', enemy: Words.noun(monster_name), loot: Words.list(loot_parts(0, items)))
        @menu_stack.open(UI::Menu.new(title: title, options: options, focus: 0, cancel: leave))
      end

      # Whether two entities stand on neighbouring cells (or the same one).
      def adjacent?(first, second)
        a = first.get_component(:position)
        b = second.get_component(:position)
        return false unless a && b

        (a.row - b.row).abs + (a.column - b.column).abs <= 1
      end

      # Identify the player and monster in a colliding pair, regardless of which
      # one moved into the other. A player walking into a monster and a monster
      # hunting into the player both produce the same combat menu.
      # @return [Array(Entity, Entity)] [player, monster], or [nil, nil] if the
      #   pair isn't a player and a monster.
      def player_monster_pair(first, second)
        return [first, second] if first&.has_tag?(:player) && second&.has_tag?(:monster)
        return [second, first] if second&.has_tag?(:player) && first&.has_tag?(:monster)

        [nil, nil]
      end
    end
  end
end
