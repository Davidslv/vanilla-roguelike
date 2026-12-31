# frozen_string_literal: true

require 'spec_helper'
require 'yaml'

# #236 (Proposal 014, Part 8): rules for every message the player reads.
# Sentence case, a full stop, ! or ? at the end, short sentences.
RSpec.describe 'English message wording' do # rubocop:disable RSpec/DescribeClass -- checks config/locales/en.yml, not a class
  let(:message_sections) do
    %w[game monster level combat loot exploration items inventory status hunger progression environment events]
  end
  # Labels, not sentences: no end punctuation needed.
  let(:label_keys) { %w[inventory.items inventory.equipped_suffix] }
  let(:max_words) { 25 }
  let(:average_words) { 15 }
  let(:locale) { YAML.load_file(File.expand_path('../../config/locales/en.yml', __dir__)).fetch('en') }
  let(:messages) do
    message_sections.flat_map { |section| leaves(locale.fetch(section), [section]) }
                    .reject { |key, _text| label_keys.include?(key) || key.start_with?('exploration.room_types') }
  end
  let(:menu_options) { leaves(locale.dig('menu', 'option'), %w[menu option]) }

  def leaves(node, path = [])
    return [[path.join('.'), node]] unless node.is_a?(Hash)

    node.flat_map { |key, value| leaves(value, path + [key]) }
  end

  def words(text) = text.gsub(/%\{\w+\}/, 'x').split.size

  it 'starts every message with a capital letter or a placeholder' do
    expect(messages.reject { |_key, text| text.match?(/\A(%\{|[A-Z])/) }).to be_empty
  end

  # %{effect} is itself a sentence ("You feel better."), so it may end one.
  it 'ends every message with a full stop, ! or ?' do
    expect(messages.reject { |_key, text| text.match?(/([.!?]|%\{effect\})\z/) }).to be_empty
  end

  it 'keeps every message to 25 words or fewer' do
    expect(messages.select { |_key, text| words(text) > max_words }).to be_empty
  end

  it 'keeps messages short on average' do
    average = messages.sum { |_key, text| words(text) }.fdiv(messages.size)
    expect(average).to be <= average_words
  end

  it 'writes menu options in sentence case' do
    title_case = menu_options.select { |_key, text| text.split.drop(1).any? { |word| word.match?(/\A[A-Z][a-z]/) } }
    expect(title_case).to be_empty
  end

  # YAML keeps only the last of two equal keys, so a repeated section hides
  # the first one's messages. "progression" was in the file twice.
  it 'has each section once' do
    sections = File.readlines(File.expand_path('../../config/locales/en.yml', __dir__)).grep(/\A  \w+:\s*\z/)
    expect(sections.tally.select { |_section, count| count > 1 }.keys).to be_empty
  end
end
