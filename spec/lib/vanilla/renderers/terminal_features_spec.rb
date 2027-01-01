# frozen_string_literal: true

require 'spec_helper'
require 'pty'

# #241 (Proposal 014, Part 7): ask the terminal what it supports, with a
# device attributes query last so every terminal answers something.
RSpec.describe Vanilla::Renderers::TerminalFeatures do
  let(:pty) { PTY.open }
  let(:terminal) { pty.first }
  let(:game_side) { pty.last }
  let(:output) { StringIO.new }
  let(:device_attributes) { "\e[?62;22c" }

  after { pty.each(&:close) }

  def detect
    described_class.detect(input: game_side, output: output)
  end

  it 'asks about the kitty keyboard protocol and SGR mouse, then device attributes' do
    terminal.write(device_attributes)
    detect

    expect(output.string).to eq("\e[?u\e[?1006$p\e[c")
  end

  it 'finds both when the terminal answers for both' do
    terminal.write("\e[?0u\e[?1006;2$y#{device_attributes}")

    expect(detect).to have_attributes(kitty_keyboard?: true, mouse?: true)
  end

  it 'finds neither when the terminal only answers device attributes' do
    terminal.write(device_attributes)

    expect(detect).to have_attributes(kitty_keyboard?: false, mouse?: false)
  end

  it 'takes mode 1006 reported as not recognised (0) as no mouse' do
    terminal.write("\e[?1006;0$y#{device_attributes}")

    expect(detect.mouse?).to be(false)
  end

  it 'gives up after a short wait when the terminal says nothing' do
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    features = detect

    expect(features).to have_attributes(kitty_keyboard?: false, mouse?: false)
    expect(Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).to be < 1
  end

  it 'asks nothing when the input is not a terminal' do
    features = described_class.detect(input: StringIO.new, output: output)

    expect(output.string).to eq('')
    expect(features).to have_attributes(kitty_keyboard?: false, mouse?: false)
  end
end
