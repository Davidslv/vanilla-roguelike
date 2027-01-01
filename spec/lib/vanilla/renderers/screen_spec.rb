# frozen_string_literal: true

require 'spec_helper'

# Issue #237 (Proposal 014, Part 7): each frame appears at once, and only the
# rows that changed are rewritten, in place of `clear` and a full reprint.
RSpec.describe Vanilla::Renderers::Screen do
  subject(:screen) { described_class.new(output: terminal) }

  let(:terminal) { StringIO.new }

  def written
    text = terminal.string.dup
    terminal.truncate(0)
    terminal.rewind
    text
  end

  describe '#draw' do
    it 'wraps a frame in the synchronized output codes' do
      screen.draw(%w[one two])

      text = written
      expect(text).to start_with("\e[?2026h")
      expect(text).to end_with("\e[?2026l")
    end

    it 'writes every row of the first frame' do
      screen.draw(%w[one two three])

      text = written
      expect(text).to include("\e[1;1Hone\e[K", "\e[2;1Htwo\e[K", "\e[3;1Hthree\e[K")
    end

    it 'writes only the row that changed in the next frame' do
      screen.draw(%w[one two three])
      written

      screen.draw(%w[one TWO three])

      text = written
      expect(text).to include("\e[2;1HTWO\e[K")
      expect(text).not_to include('one', 'three')
    end

    it 'writes no rows when nothing changed' do
      screen.draw(%w[one two])
      written

      screen.draw(%w[one two])

      expect(written).to eq("\e[?2026h\e[3;1H\e[?2026l")
    end

    it 'blanks rows left over from a taller frame' do
      screen.draw(%w[one two three])
      written

      screen.draw(%w[one two])

      expect(written).to include("\e[3;1H\e[K")
    end

    it 'leaves the cursor under the frame, where later text goes' do
      screen.draw(%w[one two])

      expect(written).to end_with("\e[3;1H\e[?2026l")
    end

    it 'redraws every row after #invalidate' do
      screen.draw(%w[one two])
      written
      screen.invalidate

      screen.draw(%w[one two])

      expect(written).to include("\e[1;1Hone\e[K", "\e[2;1Htwo\e[K")
    end
  end

  describe '#enter and #leave' do
    it 'switches to the alternate screen, clears it and hides the cursor' do
      screen.enter

      expect(written).to eq("\e[?1049h\e[?25l\e[2J")
    end

    it 'resets colours, shows the cursor and returns to the main screen' do
      screen.enter
      written

      screen.leave

      expect(written).to eq("\e[0m\e[?25h\e[?1049l")
    end

    it 'writes nothing on #leave when it never entered' do
      screen.leave

      expect(written).to eq('')
    end

    it 'restores the terminal once, however often #leave is called' do
      screen.enter
      written
      screen.leave
      screen.leave

      expect(written).to eq("\e[0m\e[?25h\e[?1049l")
    end

    it 'redraws every row after entering' do
      screen.draw(%w[one])
      screen.enter
      written

      screen.draw(%w[one])

      expect(written).to include("\e[1;1Hone\e[K")
    end
  end

  # #241: the kitty keyboard protocol and SGR mouse, switched on only when
  # detected, and switched off again on the way out.
  describe 'terminal features' do
    let(:both) { Vanilla::Renderers::TerminalFeatures::Found.new(kitty_keyboard: true, mouse: true) }
    let(:none) { Vanilla::Renderers::TerminalFeatures::Found.new(kitty_keyboard: false, mouse: false) }

    it 'switches on what was found, after entering' do
      screen.enter(features: both)

      expect(written).to eq("\e[?1049h\e[?25l\e[2J\e[>1u\e[?1000h\e[?1006h")
    end

    it 'switches them off before leaving' do
      screen.enter(features: both)
      written
      screen.leave

      expect(written).to eq("\e[0m\e[<u\e[?1006l\e[?1000l\e[?25h\e[?1049l")
    end

    it 'sends nothing extra when nothing was found' do
      screen.enter(features: none)
      screen.leave

      expect(written).to eq("\e[?1049h\e[?25l\e[2J\e[0m\e[?25h\e[?1049l")
    end
  end

  describe '#line' do
    it 'returns a row of the last frame, counting from 0' do
      screen.draw(%w[one two])

      expect(screen.line(1)).to eq('two')
      expect(screen.line(5)).to be_nil
    end
  end

  # Specs swap $stdout after the game is built, so the screen must not keep
  # the one it saw when it was made.
  it 'writes to $stdout as it is at draw time when given no output' do
    screen = described_class.new

    expect { screen.draw(%w[hello]) }.to output(/hello/).to_stdout
  end
end
