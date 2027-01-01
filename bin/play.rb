#!/usr/bin/env ruby
# frozen_string_literal: true

# Add lib directory to load path
$LOAD_PATH.unshift File.expand_path('../lib', __dir__)

require 'vanilla'
require 'vanilla/game'

# Parse command line arguments

require 'optparse'

# Parse command line arguments
options = {
  seed: Random.new_seed,
  difficulty: 1
}

OptionParser.new do |opts|
  opts.banner = "Usage: #{File.basename($0)} [options]"

  opts.on("--seed=SEED", Integer, "Set random seed") do |seed|
    options[:seed] = seed
  end

  opts.on("--difficulty=LEVEL", Integer, "Set difficulty level (1-5)") do |level|
    if level.between?(1, 5)
      options[:difficulty] = level
    else
      puts "Difficulty must be between 1 and 5, defaulting to 1"
      options[:difficulty] = 1
    end
  end

  opts.on("--dev-mode", "Enable developer mode (disables FOV)") do
    options[:dev_mode] = true
  end

  opts.on("--fov-disabled", "Disable field of view system") do
    options[:fov_disabled] = true
  end

  opts.on("--theme=NAME", "Colour theme: #{Vanilla::Theme::NAMES.keys.join(', ')}") do |name|
    options[:theme] = name
  end

  opts.on("--screen-reader", "Screen reader mode: no map, new lines only (also VANILLA_SCREEN_READER=1)") do
    options[:screen_reader] = true
  end

  opts.on("--speak", "Speak new lines through say, spd-say or espeak-ng") do
    options[:speak] = true
  end

  opts.on("--speech-rate=WPM", Integer, "Speech rate in words per minute (default 175)") do |rate|
    options[:speech_rate] = rate
  end

  opts.on("--no-color", "No colour (also when NO_COLOR is set)") do
    options[:no_color] = true
  end

  opts.on("-h", "--help", "Show this help message") do
    puts opts
    exit
  end
end.parse!

# Create and start the game with ECS architecture
game = Vanilla::Game.new(options)
game.start
