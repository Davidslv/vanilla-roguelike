# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# Apples took one slot each: three apples showed as three lines (#276).
# They stack like potions, and eating one takes one from the stack.
RSpec.describe 'Apple stacking', type: :integration do # rubocop:disable RSpec/DescribeClass -- plays the real inventory screen
  let(:game) { HeadlessGame.new(seed: 3) }

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  before do
    game.start
    game.flush_pending_events
    3.times { give_apple }
  end

  def give_apple
    loot_system = game.world.systems.find { |s, _| s.is_a?(Vanilla::Systems::LootSystem) }.first
    apple = loot_system.create_apple
    game.world.add_entity(apple)
    game.player.get_component(:inventory).add(apple)
  end

  def inventory = game.player.get_component(:inventory)
  def food_left = game.player.get_component(:nutrition).food_left
  def screen_text = game.screen.join("\n").gsub(/\e\[\d*m/, '')

  def eat_apple
    %w[i a 1].each { |key| game.press(key) }
  end

  it 'keeps three apples in one slot' do
    expect(inventory.items.size).to eq(1)
    expect(inventory.items.first.get_component(:item).stack_size).to eq(3)
  end

  it 'shows the stack as one line with its count' do
    game.press('i')

    expect(screen_text).to match(/a  Apple\s+x3/)
    expect(screen_text).not_to include('b  Apple')
  end

  it 'takes one apple from the stack for each one eaten' do
    game.player.get_component(:nutrition).food_left = 10

    eat_apple
    expect(inventory.items.first.get_component(:item).stack_size).to eq(2)

    eat_apple
    eat_apple
    expect(inventory.items).to be_empty
    # Each apple feeds; eating takes a turn, and each turn uses one food.
    expect(food_left).to eq(10 + (3 * Vanilla::Hunger::APPLE_FOOD) - game.turn)
  end
end
