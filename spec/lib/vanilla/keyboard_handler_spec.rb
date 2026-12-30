# frozen_string_literal: true

require 'spec_helper'
require 'pty'

RSpec.describe Vanilla::KeyboardHandler do
  describe '#wait_for_input' do
    # A real pseudo-terminal, so $stdin.raw behaves as it does in play.
    let(:pty) { PTY.open }
    let(:terminal) { pty.first }
    let(:handler) { described_class.new(input: pty.last) }

    after { pty.each(&:close) }

    it 'returns a single key' do
      terminal.write('k')

      expect(handler.wait_for_input).to eq('k')
    end

    it 'returns an arrow key as one escape sequence (#195)' do
      terminal.write("\e[A")

      expect(handler.wait_for_input).to eq("\e[A")
    end

    it 'leaves the next key for the next read' do
      terminal.write("\e[Bq")

      expect([handler.wait_for_input, handler.wait_for_input]).to eq(["\e[B", 'q'])
    end

    it 'returns a lone Escape when nothing follows it' do
      terminal.write("\e")

      expect(handler.wait_for_input).to eq("\e")
    end
  end

  describe '#cleanup' do
    it 'is part of the public interface DisplayHandler depends on' do
      expect(described_class.new).to respond_to(:cleanup)
    end

    it 'is a no-op: $stdin.raw restores terminal mode after each read' do
      expect { described_class.new.cleanup }.not_to raise_error
    end
  end
end
