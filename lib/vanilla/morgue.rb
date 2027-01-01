# frozen_string_literal: true

require 'fileutils'
require_relative 'messages/words'

module Vanilla
  # Writes a plain-text record of a run when the player dies (#192):
  # morgue/<timestamp>-seed<seed>.txt with the seed, depth, turns, gold,
  # cause of death, inventory and the last messages.
  class Morgue
    DEFAULT_DIR = 'morgue'
    MESSAGE_COUNT = 20
    TIMESTAMP_FORMAT = '%Y%m%d-%H%M%S'

    # @param dir [String] where to write morgue files
    # @param clock [#now] source of the timestamp in the file name
    def initialize(dir: DEFAULT_DIR, clock: Time)
      @dir = dir
      @clock = clock
    end

    # @param world [World] a world whose player has died
    # @param seed [Integer]
    # @param messages [Array<Messages::Message>] newest first, as the log returns them
    # @return [String] the path written
    def write(world:, seed:, messages:)
      FileUtils.mkdir_p(@dir)
      path = File.join(@dir, "#{@clock.now.strftime(TIMESTAMP_FORMAT)}-seed#{seed}.txt")
      File.write(path, report(world, seed, messages))
      path
    end

    private

    def report(world, seed, messages)
      player = world.find_entity_by_tag(:player)
      lines = [
        I18n.t('morgue.title'),
        '',
        I18n.t('morgue.seed', seed: seed),
        I18n.t('morgue.depth', depth: world.game_over&.dig(:floor) || world.current_level&.difficulty),
        I18n.t('morgue.turns', turns: world.turn),
        I18n.t('morgue.gold', gold: player&.get_component(:currency)&.value || 0),
        I18n.t('morgue.cause', cause: cause_text(world.game_over)),
        '',
        I18n.t('morgue.inventory'),
        *item_lines(player),
        '',
        I18n.t('morgue.messages'),
        *messages.first(MESSAGE_COUNT).reverse.map { |message| "- #{message.translated_text}" }
      ]
      "#{lines.join("\n")}\n"
    end

    def cause_text(game_over)
      return I18n.t('morgue.cause_unknown') unless game_over

      case game_over[:cause]
      when :combat then I18n.t('morgue.cause_combat', killer: Messages::Words.with_article(game_over[:killer_name]))
      when :starvation then I18n.t('morgue.cause_starvation')
      when :poison then I18n.t('morgue.cause_poison')
      else game_over[:cause].to_s
      end
    end

    def item_lines(player)
      items = player&.get_component(:inventory)&.items || []
      return [I18n.t('morgue.no_items')] if items.empty?

      items.map { |item| "- #{item_name(item)}" }
    end

    def item_name(item)
      component = item.get_component(:item)
      name = component&.name || item.name
      component&.stackable? && component.stack_size > 1 ? "#{name} (x#{component.stack_size})" : name
    end
  end
end
