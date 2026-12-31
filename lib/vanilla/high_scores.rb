# frozen_string_literal: true

require 'fileutils'
require 'json'

module Vanilla
  # The top ten runs, saved as JSON (#193). Score is gold plus 50 per depth
  # reached.
  class HighScores
    MAX_ENTRIES = 10
    POINTS_PER_DEPTH = 50
    DEFAULT_PATH = File.join(Dir.home, '.vanilla', 'scores.json')

    # @return [Integer]
    def self.score(gold:, depth:)
      gold + (POINTS_PER_DEPTH * depth)
    end

    # @param path [String] the JSON file to read and write
    def initialize(path: DEFAULT_PATH)
      @path = path
      @logger = Vanilla::Logger.instance
    end

    # @return [Array<Hash>] highest score first
    def entries
      @entries ||= load
    end

    # Records a run and saves the table.
    # @param run [Hash] :gold, :depth, :turns, :seed
    # @return [Integer, nil] the run's rank (1 is best), or nil if it missed the table
    def add(run)
      entry = run.merge(score: self.class.score(gold: run[:gold], depth: run[:depth]), date: Time.now.strftime('%Y-%m-%d'))
      ranked = (entries + [entry]).each_with_index.sort_by { |e, index| [-e[:score].to_i, index] }.map(&:first)
      @entries = ranked.first(MAX_ENTRIES)
      save
      index = @entries.index { |e| e.equal?(entry) }
      index && (index + 1)
    end

    private

    def load
      return [] unless File.exist?(@path)

      JSON.parse(File.read(@path), symbolize_names: true)
    rescue JSON::ParserError => e
      @logger.error("[HighScores] Ignoring unreadable #{@path}: #{e.message}")
      []
    end

    def save
      FileUtils.mkdir_p(File.dirname(@path))
      File.write(@path, JSON.pretty_generate(@entries))
    end
  end
end
