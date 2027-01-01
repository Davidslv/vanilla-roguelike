# frozen_string_literal: true

require 'spec_helper'

# #241: a mouse click names a row; the option key is read from what is drawn there.
RSpec.describe Vanilla::UI do
  describe '.option_key_in' do
    it 'reads the key from a focused box line, in reverse video' do
      expect(described_class.option_key_in("| \e[7m> 1  Attack    \e[0m|")).to eq('1')
    end

    it 'reads the key from a box line without focus' do
      expect(described_class.option_key_in('|   2  Run away      |')).to eq('2')
    end

    it 'reads the key from a full-screen line' do
      expect(described_class.option_key_in('   b  Mace')).to eq('b')
    end

    it 'finds no key on a map row, a title or an empty row' do
      ['|   |       |   |', '+-- Fight the orc? ---+', '', nil].each do |line|
        expect(described_class.option_key_in(line)).to be_nil
      end
    end
  end
end
