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

    # #240: Page Up and Page Down are four bytes, "\e[5~" and "\e[6~".
    it 'returns Page Up and Page Down whole' do
      terminal.write("\e[5~\e[6~")

      expect([handler.wait_for_input, handler.wait_for_input]).to eq(["\e[5~", "\e[6~"])
    end

    # #241: with the kitty keyboard protocol on, some keys arrive as CSI u.
    describe 'kitty keyboard protocol keys' do
      it 'turns CSI 27 u back into Esc' do
        terminal.write("\e[27u")

        expect(handler.wait_for_input).to eq("\e")
      end

      it 'turns Ctrl-C and Ctrl-P back into their control characters' do
        terminal.write("\e[99;5u\e[112;5u")

        expect([handler.wait_for_input, handler.wait_for_input]).to eq(["\u0003", "\u0010"])
      end

      it 'turns a plain key back into itself' do
        terminal.write("\e[106u")

        expect(handler.wait_for_input).to eq('j')
      end
    end

    # #241: an SGR mouse report, kept whole for InputSystem.
    it 'returns a mouse click whole' do
      terminal.write("\e[<0;12;30M")

      expect(handler.wait_for_input).to eq("\e[<0;12;30M")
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
