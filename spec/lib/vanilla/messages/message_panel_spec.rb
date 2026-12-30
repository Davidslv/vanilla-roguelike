# frozen_string_literal: true

require 'spec_helper'
require 'yaml'

# Issue #171: long messages were cut off mid-word at the panel width.
RSpec.describe Vanilla::Messages::MessagePanel do
  let(:log) { Vanilla::Messages::MessageLog.new }
  let(:panel) { described_class.new(0, 0, 60, 5, log) }

  # The longest message text in the locale file, with each placeholder
  # filled by a plausible word.
  let(:longest_message) do
    flatten = lambda do |value|
      value.is_a?(Hash) ? value.values.flat_map(&flatten) : [value.to_s]
    end
    locale = YAML.load_file(File.expand_path('../../../../config/locales/en.yml', __dir__))
    flatten.call(locale.fetch('en')).max_by(&:length).gsub(/%\{\w+\}/, 'Troll')
  end

  def render(selection_mode: false)
    original = $stdout
    $stdout = StringIO.new
    panel.render(nil, selection_mode)
    $stdout.string.lines.map(&:chomp)
  ensure
    $stdout = original
  end

  def content(lines)
    lines[2..-2].map { |line| line[1..-2].strip.delete_prefix('- ') }.join(' ')
  end

  it 'wraps the longest locale message at word boundaries instead of cutting it' do
    log.add(longest_message)
    lines = render

    expect(longest_message.length).to be > 52
    expect(content(lines)).to start_with(longest_message)
  end

  it 'wraps the combat death message so the end is visible' do
    log.add('death.player_dies', enemy: 'Troll')

    expect(content(render)).to include('Your adventure ends here.')
  end

  it 'keeps every line the width of the border' do
    log.add('death.player_dies', enemy: 'Troll')
    log.add(longest_message)
    lines = render(selection_mode: true)

    expect(lines.map(&:length).uniq).to eq([lines.first.length])
  end

  it 'keeps the panel height fixed when messages wrap' do
    3.times { log.add('Short.') }
    short_height = render.size
    3.times { log.add(longest_message) }

    expect(render.size).to eq(short_height)
  end
end
