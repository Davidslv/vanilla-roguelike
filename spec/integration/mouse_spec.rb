# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# #241: clicking a menu option or an inventory line chooses it. The keyboard
# still does everything.
RSpec.describe 'Mouse clicks', type: :integration do # rubocop:disable RSpec/DescribeClass -- flows through InputSystem, MessageSystem and the screen
  let(:game) { HeadlessGame.new(seed: 192_443_229_114_273_934_045_147_824_572_330_136_675) }

  before { game.start }

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  def press(keys) = keys.each_char { |key| game.press(key) }
  def menu = game.message_system.menu

  # An SGR mouse press at the start of the screen row holding `text`.
  # Rows and columns count from 1.
  def click_on(text, release: false)
    row = game.screen.index { |line| line.gsub(/\e\[\d*m/, '').include?(text) }
    raise "#{text.inspect} is not on screen" unless row

    game.screen # the harness's screen holds the last frame, as the real one does
    game.press("\e[<0;5;#{row + 1}#{release ? 'm' : 'M'}")
  end

  it 'chooses a fight option by clicking it' do
    press('jkjkjkllllljkljkjk')
    click_on('2  Run away')

    expect(game.events(:menu_option_chosen).last.data).to include(action: :run_away)
  end

  it 'opens an item by clicking its line in the inventory' do
    press('jkjkjkllllljkljkjk1')
    apple = game.world.systems.find { |system, _| system.is_a?(Vanilla::Systems::LootSystem) }.first.create_apple
    game.world.add_entity(apple)
    game.player.get_component(:inventory).add(apple)
    press('i')
    click_on('a  Apple')

    expect(menu.title).to eq('Apple')
  end

  it 'ignores a release, and a click away from any option' do
    press('jkjkjkllllljkljkjk')
    click_on('Fight the rattlesnake?')
    click_on('1  Attack', release: true)

    expect(menu.title).to eq('Fight the rattlesnake?')
  end

  it 'ignores a click on the map' do
    press('jk')
    position = game.player_position
    click_on('+---+')

    expect(game.player_position).to eq(position)
    expect(menu).to be_nil
  end
end
