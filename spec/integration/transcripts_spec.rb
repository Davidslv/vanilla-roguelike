# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# Linear transcripts (#244, Proposal 014 Testing): what screen reader mode
# prints for a run of keys, compared with a file in spec/fixtures/transcripts/.
# A change means re-recording on purpose and reading the diff:
#
#   UPDATE_TRANSCRIPTS=1 bundle exec rspec spec/integration/transcripts_spec.rb
RSpec.describe 'Screen reader transcripts', type: :integration do # rubocop:disable RSpec/DescribeClass -- whole runs, not one class
  runs = {
    # Walk to the orc, move the focus down and back, attack, then t
    'fight' => [192_443_229_114_273_934_045_147_824_572_330_136_675, ['jkjkjkllllljkl', "\e[B", "\e[A", '1', 't']],
    # Kill the goblin, take the loot, open the inventory, move down, open the Mace, back, close
    'inventory' => [298_552_098_027_957_014_844_115_317_445_844_451_772, ['jjjjjjjlhklllll11i', "\e[B", "\r", "\e", "\e"]]
  }

  after { Vanilla::ServiceRegistry.clear }

  runs.each do |name, (seed, key_groups)|
    it "prints the #{name} run as recorded" do
      game = HeadlessGame.new(seed: seed, linear: true)
      game.start
      key_groups.each { |group| group.start_with?("\e") || group == "\r" ? game.press(group) : group.each_char { |key| game.press(key) } }
      actual = "#{game.transcript.delete("\r")}\n"
      game.cleanup

      path = File.expand_path("../fixtures/transcripts/#{name}.txt", __dir__)
      File.write(path, actual) if ENV['UPDATE_TRANSCRIPTS']
      expect(actual).to eq(File.read(path))
    end
  end
end
