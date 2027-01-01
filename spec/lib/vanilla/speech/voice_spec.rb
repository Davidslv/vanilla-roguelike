# frozen_string_literal: true

require 'spec_helper'

# #245 (Proposal 014, Part 4): the first voice found, with the rate passed
# through in each program's own terms.
RSpec.describe Vanilla::Speech::Voice do
  # Records what would be run, instead of running it.
  let(:spawner) do
    Class.new do
      attr_reader :runs, :killed

      def initialize = (@runs = []) && (@killed = [])
      def spawn(*command, **) = (@runs << command) && @runs.size
      def kill(pid) = @killed << pid
    end.new
  end

  def found(*programs)
    described_class.find(available: ->(program) { programs.include?(program) }, spawner: spawner)
  end

  it 'uses say first, then spd-say, then espeak-ng' do
    expect(found('say', 'espeak-ng').program).to eq('say')
    expect(found('espeak-ng', 'spd-say').program).to eq('spd-say')
    expect(found('espeak-ng').program).to eq('espeak-ng')
  end

  it 'finds no voice when none is installed, and says nothing' do
    voice = found

    expect(voice.program).to be_nil
    voice.speak('Hello.', rate: 175)
    expect(spawner.runs).to be_empty
  end

  it 'passes the rate in words per minute to say and espeak-ng' do
    found('say').speak('Hello.', rate: 220)
    found('espeak-ng').speak('Hello.', rate: 220)

    expect(spawner.runs).to eq([['say', '-r', '220', 'Hello.'], ['espeak-ng', '-s', '220', 'Hello.']])
  end

  it 'turns words per minute into spd-say -100 to 100' do
    voice = found('spd-say')
    voice.speak('Hello.', rate: 175)
    voice.speak('Fast.', rate: 600)

    expect(spawner.runs.values_at(0, 2)).to eq([['spd-say', '-r', '0', 'Hello.'], ['spd-say', '-r', '100', 'Fast.']])
  end

  it 'stops what it was saying before it speaks again' do
    voice = found('say')
    voice.speak('One.', rate: 175)
    voice.speak('Two.', rate: 175)

    expect(spawner.killed).to eq([1])
  end

  it 'cancels Speech Dispatcher with spd-say -C, since killing the client leaves it talking' do
    voice = found('spd-say')
    voice.speak('One.', rate: 175)
    voice.stop

    expect(spawner.runs.last).to eq(['spd-say', '-C'])
  end
end
