# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Progression do
  describe '.xp_for_next_level' do
    { 1 => 10, 2 => 20, 3 => 40, 4 => 80 }.each do |level, total|
      it "needs #{total} total XP to leave level #{level}" do
        expect(described_class.xp_for_next_level(level)).to eq(total)
      end
    end
  end
end
