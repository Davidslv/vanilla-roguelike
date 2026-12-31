# frozen_string_literal: true

module Vanilla
  # Experience and level rules (#182, Proposal 013).
  #
  # ExperienceComponent only stores level and total XP. The rules live here,
  # so ProgressionSystem and the HUD read the same thresholds.
  module Progression
    # Rogue's doubling thresholds: 10 XP leaves level 1, 20 leaves level 2,
    # 40 leaves level 3, and so on. XP is a running total, never reset.
    FIRST_THRESHOLD = 10

    # What each new level gives (#183). Defense rises on even levels only.
    HP_PER_LEVEL = 10
    ATTACK_PER_LEVEL = 1
    DEFENSE_PER_EVEN_LEVEL = 1

    module_function

    # @param level [Integer] the current level
    # @return [Integer] the total XP needed to reach the next level
    def xp_for_next_level(level)
      FIRST_THRESHOLD * (2**(level - 1))
    end

    # @param level [Integer] the level just reached
    # @return [Integer] defense gained on reaching it
    def defense_gain(level)
      level.even? ? DEFENSE_PER_EVEN_LEVEL : 0
    end
  end
end
