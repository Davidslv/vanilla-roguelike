# frozen_string_literal: true

module Vanilla
  module Speech
    # A system voice (#245, Proposal 014 Part 4): macOS say, Speech Dispatcher's
    # spd-say, or espeak-ng, whichever is found first. The rate is in words per
    # minute and passed to each program in its own terms.
    class Voice
      # program => how to pass a rate in words per minute
      PROGRAMS = {
        'say' => ->(rate) { ['-r', rate.to_s] },
        # spd-say takes -100 to 100 around its normal speed, about 175 wpm
        'spd-say' => ->(rate) { ['-r', ((rate - NORMAL_RATE) / 2).clamp(-100, 100).to_s] },
        'espeak-ng' => ->(rate) { ['-s', rate.to_s] }
      }.freeze
      NORMAL_RATE = 175
      # Killing spd-say leaves Speech Dispatcher talking; this cancels it.
      CANCEL_SPEECH_DISPATCHER = ['spd-say', '-C'].freeze

      attr_reader :program

      # @param available [#call] whether a program is installed
      # @param spawner [#spawn, #kill] runs programs (Process, or a fake in specs)
      def self.find(available: ->(program) { system('which', program, out: File::NULL, err: File::NULL) },
                    spawner: ProcessSpawner.new)
        new(PROGRAMS.keys.find { |program| available.call(program) }, spawner)
      end

      def initialize(program, spawner)
        @program = program
        @spawner = spawner
        @pid = nil
      end

      # Say the text, after stopping whatever was being said. No voice: silent.
      def speak(text, rate:)
        return unless @program

        stop
        @pid = @spawner.spawn(@program, *PROGRAMS.fetch(@program).call(rate), text)
      end

      # Any key stops speech (XAG 106: let players interrupt).
      def stop
        return unless @pid

        @program == 'spd-say' ? @spawner.spawn(*CANCEL_SPEECH_DISPATCHER) : @spawner.kill(@pid)
        @pid = nil
      end

      # Runs a voice program in the background, quietly.
      class ProcessSpawner
        def spawn(*command)
          pid = Process.spawn(*command, out: File::NULL, err: File::NULL)
          Process.detach(pid)
          pid
        end

        def kill(pid)
          Process.kill('TERM', pid)
        rescue Errno::ESRCH
          nil # it had already finished
        end
      end
    end
  end
end
