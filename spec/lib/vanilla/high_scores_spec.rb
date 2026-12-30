# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'

# Issue #193: score = gold + 50 per depth, top 10 kept on disk.
RSpec.describe Vanilla::HighScores do
  let(:dir) { Dir.mktmpdir }
  let(:path) { File.join(dir, 'nested', 'scores.json') }
  let(:table) { described_class.new(path: path) }

  after { FileUtils.remove_entry(dir) }

  def entry(gold:, depth:, seed: 1)
    { gold: gold, depth: depth, turns: 10, seed: seed }
  end

  describe '.score' do
    it 'is gold plus 50 per depth reached' do
      expect(described_class.score(gold: 37, depth: 3)).to eq(187)
    end
  end

  describe '#add' do
    it 'saves the entry with its score' do
      table.add(entry(gold: 10, depth: 2))

      saved = described_class.new(path: path).entries
      expect(saved.size).to eq(1)
      expect(saved.first).to include(score: 110, gold: 10, depth: 2, seed: 1)
    end

    it 'orders entries by score, highest first' do
      [[5, 1], [100, 4], [20, 2]].each { |gold, depth| table.add(entry(gold: gold, depth: depth)) }

      expect(described_class.new(path: path).entries.map { |e| e[:score] }).to eq([300, 120, 55])
    end

    it 'keeps an earlier entry ahead of a later one with the same score' do
      table.add(entry(gold: 50, depth: 1, seed: 1))
      table.add(entry(gold: 0, depth: 2, seed: 2))

      expect(table.entries.map { |e| e[:seed] }).to eq([1, 2])
    end

    it 'keeps only the top 10' do
      12.times { |i| table.add(entry(gold: i, depth: 1, seed: i)) }

      seeds = described_class.new(path: path).entries.map { |e| e[:seed] }
      expect(seeds.size).to eq(10)
      expect(seeds).not_to include(0, 1)
    end

    it 'returns the rank, or nil when the score does not make the table' do
      10.times { table.add(entry(gold: 100, depth: 1)) }

      expect(table.add(entry(gold: 500, depth: 1))).to eq(1)
      expect(table.add(entry(gold: 0, depth: 1))).to be_nil
    end
  end

  it 'starts empty when the file is missing or unreadable' do
    expect(table.entries).to eq([])

    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, 'not json')
    expect(described_class.new(path: path).entries).to eq([])
  end
end
