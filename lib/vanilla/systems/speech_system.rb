# frozen_string_literal: true

require_relative 'system'

module Vanilla
  module Systems
    # Self-voicing (#245, Proposal 014 Part 4), for players who want speech
    # without setting up a screen reader. It speaks the lines screen reader
    # mode prints, whichever presentation is on:
    #
    # - danger first (lines marked !)
    # - an unchanged status at most every 10 seconds (XAG 106)
    # - any key stops it, and r repeats the last thing said (XAG 106)
    # - earcons through the terminal bell: one for a menu, two for a screen
    #
    # Registered at priority 5.5, after MessageSystem, but it speaks at the end
    # of the frame (Game#render calls #speak_new): a menu opened by this
    # frame's events is spoken with the rest, not a key press later.
    class SpeechSystem < System
      DANGER = /: ! /
      STATUS = /\Astatus: /
      STATUS_REPEAT_SECONDS = 10
      BELL = "\a"

      # @param voice [Speech::Voice] what speaks
      # @param clock [#call] seconds, for the status repeat limit
      # @param bell [IO, nil] where the earcons go; nil means $stdout
      def initialize(world, voice:, clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }, bell: nil)
        super(world)
        @voice = voice
        @clock = clock
        @bell = bell
        @lines = Vanilla::Renderers::LinearPresenter.new
        @last_utterance = nil
        @last_status = nil
        @world.subscribe(:menu_opened, self)
        Vanilla::ServiceRegistry.register(:speech, self)
      end

      # Speech waits for the end of the frame; see #speak_new.
      def update(_delta_time); end

      # Say what is new since the last frame, danger first.
      def speak_new
        lines = @lines.lines(@world, Vanilla::ServiceRegistry.get(:message_system))
        return unless speaking?

        utterance = order(drop_repeated_status(lines))
        say(utterance.join("\n")) unless utterance.empty?
      end

      # A key was pressed: stop talking.
      def interrupt
        @voice.stop
      end

      # r: say the last thing again
      def repeat
        say(@last_utterance) if speaking? && @last_utterance
      end

      def handle_event(event_type, data)
        return unless event_type == :menu_opened && speaking?

        earcon(data[:view] == :screen ? 2 : 1)
      end

      private

      def speaking?
        Vanilla::Settings.current.speech
      end

      def say(text)
        @last_utterance = text
        @voice.speak(text, rate: Vanilla::Settings.current.speech_rate)
      end

      # Danger lines first, the rest in the order they happened
      def order(lines)
        danger, rest = lines.partition { |line| line.match?(DANGER) }
        danger + rest
      end

      def drop_repeated_status(lines)
        lines.reject do |line|
          next false unless line.match?(STATUS)

          repeated = @last_status && @last_status[:text] == line &&
                     @clock.call - @last_status[:at] < STATUS_REPEAT_SECONDS
          @last_status = { text: line, at: @clock.call } unless repeated
          repeated
        end
      end

      def earcon(count)
        bell = @bell || $stdout
        bell.write(BELL * count)
        bell.flush
      end
    end
  end
end
