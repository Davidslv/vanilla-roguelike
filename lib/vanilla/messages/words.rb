# frozen_string_literal: true

module Vanilla
  module Messages
    # Small helpers that turn names into words a sentence can use (#236):
    # "Orc" becomes "the orc" or "an orc". Kept apart from the locale so the
    # rules are tested once and every message gets them the same way.
    module Words
      FALLBACK_NOUN = 'monster'
      VOWEL = /\A[aeiou]/i

      module_function

      # "Orc" -> "orc"
      def noun(name)
        name.to_s.empty? ? FALLBACK_NOUN : name.to_s.downcase
      end

      # "Orc" -> "an orc", "Goblin" -> "a goblin"
      def with_article(name)
        word = noun(name)
        "#{word.match?(VOWEL) ? 'an' : 'a'} #{word}"
      end

      # "an orc" -> "An orc"
      def sentence_start(text)
        text.sub(/\A./, &:upcase)
      end

      # ["10 gold", "a dagger"] -> "10 gold and a dagger"
      def list(things)
        return things.first.to_s if things.size <= 1

        "#{things[0..-2].join(', ')} and #{things.last}"
      end
    end
  end
end
