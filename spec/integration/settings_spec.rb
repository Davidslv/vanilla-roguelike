# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'
require_relative '../support/headless_game'

# #243 (Proposal 014, Part 5): the o screen, the first-launch presets, and
# the settings the game acts on.
RSpec.describe 'Settings', type: :integration do
  let(:orc_seed) { 192_443_229_114_273_934_045_147_824_572_330_136_675 }
  let(:game) { HeadlessGame.new(seed: orc_seed) }
  let(:dir) { Dir.mktmpdir }
  let(:path) { File.join(dir, 'settings.yml') }
  let(:esc) { "\e" }
  let(:enter) { "\r" }

  before do
    Vanilla::ServiceRegistry.register(:settings_path, path)
    game.start
  end

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
    FileUtils.remove_entry(dir)
  end

  def use(**changes)
    Vanilla::ServiceRegistry.register(:settings, Vanilla::Settings::DEFAULT.with(**changes))
  end

  def press(*keys) = keys.each { |key| game.press(key) }
  def menu = game.message_system.menu
  def screen = game.screen.map { |line| line.gsub(/\e\[[\d;]*m/, '') }
  def settings = Vanilla::Settings.current

  describe 'the o screen' do
    it 'lists every setting with its value, full screen' do
      press('o')

      expect(menu.title).to eq('Settings')
      expect(screen).to include(match(/1  Presentation +visual\z/), match(/2  Speech +off\z/),
                                match(/4  Theme +standard\z/), match(/9  Bump to attack +off\z/))
      expect(screen.grep(/\A\+---\+/)).to be_empty
    end

    it 'steps a setting to its next value, marks it with *, and saves it' do
      press('o', '4')

      expect(settings.theme).to eq('high-contrast')
      expect(screen).to include(match(/4  Theme +high-contrast \*\z/))
      expect(Vanilla::Settings.load(path).theme).to eq('high-contrast')
    end

    it 'switches the theme at once' do
      press('o', '4')

      expect(Vanilla::Theme.current.name).to eq(:high_contrast)
    end

    it 'keeps the focus on the setting just changed' do
      press('o', '4')

      expect(menu.focused_option.key).to eq('4')
    end

    it 'closes with Esc' do
      press('o', esc)

      expect(menu).to be_nil
    end
  end

  describe 'first-launch presets' do
    it 'asks how you want to play, and must be answered' do
      game.message_system.open_presets
      press(esc)

      expect(menu.title).to eq('How do you want to play?')
      expect(menu.options.map(&:key)).to eq(%w[1 2 3 4 5])
    end

    it 'applies and saves the chosen preset' do
      game.message_system.open_presets
      press('4') # Reading

      expect(settings).to have_attributes(verbosity: 'brief', pause_on_danger: true)
      expect(Vanilla::Settings.load(path)).to eq(settings)
      expect(menu).to be_nil
    end
  end

  it 'shows 3 messages, not 5, when verbosity is brief' do
    use(verbosity: 'brief')
    6.times { |index| game.message_system.add_message("Line #{index + 1}.") }
    game.message_system.update(nil)

    expect(screen.grep(/Line \d/).size).to eq(3)
  end

  it 'stops the focus at the ends when menu wrap is off' do
    use(menu_wrap: false)
    press(*'jkjkjkllllljkljkjk'.chars, 'k')

    expect(menu.focused_option.key).to eq('1')
  end

  it 'attacks with no menu when bump to attack is on' do
    use(bump_to_attack: true)
    press(*'jkjkjkllllljkljkjk'.chars)

    expect(menu).to be_nil
    expect(game.events(:combat_attack)).not_to be_empty
  end

  describe 'pause on danger' do
    it 'stops when a monster comes into view, and only 1, Enter or Esc go on' do
      use(pause_on_danger: true)
      press(*'jkjkjklllllj'.chars)

      expect(menu.title).to match(/comes into view/)
      press('l', 'l')
      expect(menu.title).to match(/comes into view/)

      press(enter)
      expect(menu).to be_nil
    end

    it 'stops when HP drops to a quarter or below' do
      use(pause_on_danger: true)
      game.player.get_component(:health).current_health = 20
      press('.')

      expect(menu.title).to eq('Your HP is low: 20/100.')
    end

    it 'never stops when it is off' do
      press(*'jkjkjklllllj'.chars)

      expect(menu).to be_nil
    end
  end
end
