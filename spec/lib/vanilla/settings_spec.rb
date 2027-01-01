# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'

# #243 (Proposal 014, Part 5): settings saved to a file, and presets for the
# first launch.
RSpec.describe Vanilla::Settings do
  let(:dir) { Dir.mktmpdir }
  let(:path) { File.join(dir, 'vanilla', 'settings.yml') }

  after { FileUtils.remove_entry(dir) }

  it 'starts from the standard defaults' do
    expect(described_class::DEFAULT.to_h).to eq(presentation: 'visual', speech: false, speech_rate: 175, theme: 'standard', verbosity: 'normal', menu_wrap: true, mouse: true,
                                                pause_on_danger: false, bump_to_attack: false)
  end

  describe '.load and #save' do
    it 'has nothing to load on the first launch' do
      expect(described_class.load(path)).to be_nil
    end

    it 'saves to YAML and loads the same settings back' do
      settings = described_class::DEFAULT.with(theme: 'mono', pause_on_danger: true)
      settings.save(path)

      expect(YAML.safe_load_file(path)).to include('theme' => 'mono', 'pause_on_danger' => true)
      expect(described_class.load(path)).to eq(settings)
    end

    it 'uses the default for a value it does not know, and ignores unknown keys' do
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, { 'theme' => 'neon', 'verbosity' => 'brief', 'volume' => 11 }.to_yaml)

      expect(described_class.load(path)).to eq(described_class::DEFAULT.with(verbosity: 'brief'))
    end

    it 'treats an empty file as the defaults' do
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, '')

      expect(described_class.load(path)).to eq(described_class::DEFAULT)
    end
  end

  describe '.default_path' do
    it 'uses XDG_CONFIG_HOME when it is set' do
      expect(described_class.default_path('XDG_CONFIG_HOME' => '/x')).to eq('/x/vanilla/settings.yml')
    end

    it 'uses ~/.config otherwise' do
      expect(described_class.default_path({})).to eq(File.join(Dir.home, '.config', 'vanilla', 'settings.yml'))
    end
  end

  describe 'presets' do
    def preset(name) = described_class::PRESETS.fetch(name)[:settings]

    it 'Standard is the defaults' do
      expect(preset(:standard)).to eq(described_class::DEFAULT)
    end

    it 'Low vision uses the high-contrast theme' do
      expect(preset(:low_vision).theme).to eq('high-contrast')
    end

    it 'Reading shows fewer messages and pauses on danger' do
      expect(preset(:reading)).to have_attributes(verbosity: 'brief', pause_on_danger: true)
    end

    it 'Colour-blind uses the colour-blind theme' do
      expect(preset(:colour_blind).theme).to eq('colour-blind')
    end
  end

  describe '#next_value and #changed?' do
    it 'steps a setting through its choices, wrapping' do
      settings = described_class::DEFAULT

      expect(settings.next_value(:theme)).to eq('high-contrast')
      expect(settings.with(theme: 'mono').next_value(:theme)).to eq('standard')
      expect(settings.next_value(:pause_on_danger)).to be(true)
    end

    it 'says which settings differ from the defaults' do
      settings = described_class::DEFAULT.with(mouse: false)

      expect(settings.changed?(:mouse)).to be(true)
      expect(settings.changed?(:theme)).to be(false)
    end
  end
end
