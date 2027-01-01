# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'
require_relative '../../scripts/record_session'

RSpec.describe SessionRecorder do
  describe '.parse_keys' do
    it 'turns a key script into key presses, one per character' do
      expect(described_class.parse_keys('jjl1')).to eq(%w[j j l 1])
    end

    it 'reads escapes for keys that are not printable' do
      expect(described_class.parse_keys('j\e\r')).to eq(["j", "\e", "\r"])
    end

    it 'reads arrow keys by name' do
      expect(described_class.parse_keys('<up><down><left><right>')).to eq(["\e[A", "\e[B", "\e[D", "\e[C"])
    end

    it 'reads a left click by column and row (#241)' do
      expect(described_class.parse_keys('<click:5,30>')).to eq(["\e[<0;5;30M"])
    end

    it 'reads Page Up and Page Down by name (#240)' do
      expect(described_class.parse_keys('<pgup><pgdn>')).to eq(["\e[5~", "\e[6~"])
    end
  end

  describe '#summary' do
    it 'writes the markdown a PR description needs to reproduce the run' do
      recorder = described_class.new(seed: 42, keys: 'jjl', label: 'before', out_dir: 'tmp/evidence', ref: 'origin/main')

      expect(recorder.summary).to include('**before**', 'origin/main', '`--seed=42`', '`jjl`',
                                          'tmp/evidence/before.gif', 'tmp/evidence/before.log')
    end
  end

  describe '#record' do
    it 'plays the real game from the seed and keys, and keeps its cast and log' do
      Dir.mktmpdir do |dir|
        recorder = described_class.new(seed: 20_261_003, keys: 'j', label: 'check', out_dir: dir, delay: 0.2, gif: false)
        recorder.record

        cast = File.readlines(File.join(dir, 'check.cast'))
        log = File.read(File.join(dir, 'check.log'))
        expect(JSON.parse(cast.first)).to include('version' => 2)
        expect(cast.size).to be > 2
        expect(log).to include('User pressed key: j')
      end
    end
  end
end
