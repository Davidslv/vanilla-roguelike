#!/usr/bin/env ruby
# frozen_string_literal: true

# Records a real game session for a pull request: a GIF, the asciicast it was
# made from, and the game's log, all from one seed and one key script. Run it
# once on main and once on your branch to get the before and after.
#
# Usage:
#   bundle exec ruby scripts/record_session.rb --seed=N --keys=SCRIPT --label=after
#   bundle exec ruby scripts/record_session.rb --seed=N --keys=SCRIPT --label=before --ref=origin/main
#
# Options:
#   --seed=N          seed to play (required)
#   --keys=SCRIPT     one character per key press, e.g. "jjll1". Escapes:
#                     \e (Esc), \r (Enter); names: <up> <down> <left> <right>
#                     <pgup> <pgdn>; <click:COLUMN,ROW> for a left click (#241)
#   --label=NAME      file name for the outputs (default: session)
#   --ref=GIT_REF     play the game as it is at this ref, from a temporary
#                     git worktree, e.g. origin/main for the "before"
#   --out=DIR         where to write the outputs (default: tmp/evidence)
#   --delay=SECONDS   pause after each key press (default: 0.6)
#   --size=COLSxROWS  terminal size (default: 72x40)
#   --no-gif          skip the GIF (it needs agg: https://github.com/asciinema/agg)
#   --game-args=ARGS  more options for bin/play.rb, e.g. "--theme=mono" (#242)
#   --env=NAME=VALUE  an environment variable for the game, e.g. COLORTERM=truecolor
#
# Writes DIR/NAME.cast, DIR/NAME.log and DIR/NAME.gif, then prints markdown
# to paste into the PR description. The run ends by pressing q.

require 'fileutils'
require 'io/console'
require 'json'
require 'optparse'
require 'pty'
require 'tmpdir'

# Plays bin/play.rb in a pseudo-terminal with scripted keys and keeps what it
# printed and logged.
class SessionRecorder
  ARROWS = { 'up' => "\e[A", 'down' => "\e[B", 'right' => "\e[C", 'left' => "\e[D",
             'pgup' => "\e[5~", 'pgdn' => "\e[6~" }.freeze
  ESCAPES = { 'e' => "\e", 'r' => "\r", '\\' => '\\' }.freeze
  BOOT_SECONDS = 3.0
  HOLD_SECONDS = 2.0
  QUIT_SECONDS = 1.5
  READ_CHUNK = 65_536
  REPO = File.expand_path('..', __dir__)

  # @param script [String] e.g. 'jj<up>\r'
  # @return [Array<String>] one entry per key press
  # "click:5,30" -> an SGR mouse press of the left button at column 5, row 30
  def self.click(name)
    column, row = name.delete_prefix('click:').split(',')
    "\e[<0;#{column};#{row}M"
  end

  def self.parse_keys(script)
    script.scan(/<(up|down|left|right|pgup|pgdn|click:\d+,\d+)>|\\(.)|(.)/m).map do |arrow, escaped, plain|
      next click(arrow) if arrow&.start_with?('click:')
      next ARROWS.fetch(arrow) if arrow
      next ESCAPES.fetch(escaped) { raise ArgumentError, "unknown escape \\#{escaped}" } if escaped

      plain
    end
  end

  # @param game [Hash] args: more options for bin/play.rb; env: more
  #   environment variables for it (#242)
  def initialize(seed:, keys:, label: 'session', out_dir: 'tmp/evidence', ref: nil, delay: 0.6, size: [72, 40], gif: true,
                 game: {})
    @seed = seed
    @game_args = game.fetch(:args, [])
    @extra_env = game.fetch(:env, {})
    @keys = keys
    @label = label
    @out_dir = out_dir
    @ref = ref
    @delay = delay
    @cols, @rows = size
    @gif = gif
  end

  def record
    FileUtils.mkdir_p(@out_dir)
    with_game_dir do |game_dir|
      log_dir = "evidence-#{@label}-#{Process.pid}"
      events = play(game_dir, log_dir)
      write_cast(events)
      keep_log(File.join(game_dir, 'logs', log_dir))
    end
    make_gif if @gif
    path(:cast)
  end

  # Markdown for the PR description.
  def summary
    <<~MARKDOWN
      **#{@label}**#{" (#{@ref})" if @ref}
      - Command: `bundle exec ruby scripts/record_session.rb --seed=#{@seed} --keys='#{@keys}' --label=#{@label}#{" --ref=#{@ref}" if @ref}`
      - Seed: `--seed=#{@seed}`
      - Keys: `#{@keys}`
      - GIF: #{path(:gif)} (drag it into the PR description)
      - Log: #{path(:log)} (paste the relevant lines in a `<details>` block)
    MARKDOWN
  end

  private

  # An empty settings file: the defaults, and no first-launch presets to
  # swallow the key script (#243). The player's own settings are never read.
  def default_settings_dir
    @default_settings_dir ||= Dir.mktmpdir('vanilla-record-config').tap do |dir|
      FileUtils.mkdir_p(File.join(dir, 'vanilla'))
      File.write(File.join(dir, 'vanilla', 'settings.yml'), '')
    end
  end

  def path(ext)
    File.join(@out_dir, "#{@label}.#{ext}")
  end

  def with_game_dir(&)
    return yield(REPO) unless @ref

    Dir.mktmpdir('vanilla-ref') do |tmp|
      dir = File.join(tmp, 'game')
      system('git', '-C', REPO, 'worktree', 'add', '--detach', '--quiet', dir, @ref, exception: true)
      begin
        yield dir
      ensure
        system('git', '-C', REPO, 'worktree', 'remove', '--force', dir)
      end
    end
  end

  def play(game_dir, log_dir)
    env = { 'TERM' => 'xterm-256color', 'COLUMNS' => @cols.to_s, 'LINES' => @rows.to_s,
            'VANILLA_LOG_DIR' => log_dir, 'BUNDLE_GEMFILE' => File.join(game_dir, 'Gemfile'),
            'XDG_CONFIG_HOME' => default_settings_dir }.merge(@extra_env)
    reader, writer, pid = PTY.spawn(env, 'bundle', 'exec', 'ruby', 'bin/play.rb', "--seed=#{@seed}", *@game_args,
                                    chdir: game_dir)
    reader.winsize = [@rows, @cols]
    events = []
    started = Time.now
    drain(reader, events, started, BOOT_SECONDS)
    self.class.parse_keys(@keys).each do |key|
      press(writer, key)
      drain(reader, events, started, @delay)
    end
    drain(reader, events, started, HOLD_SECONDS)
    press(writer, 'q')
    drain(reader, events, started, QUIT_SECONDS)
    events
  ensure
    stop(pid)
  end

  def press(writer, key)
    writer.write(key)
    writer.flush
  rescue Errno::EIO
    nil # the game has already exited
  end

  def drain(reader, events, started, seconds)
    deadline = Time.now + seconds
    while (left = deadline - Time.now).positive?
      next unless reader.wait_readable(left)

      chunk = reader.read_nonblock(READ_CHUNK, exception: false)
      break if chunk.nil?
      next if chunk == :wait_readable

      events << [(Time.now - started).round(3), 'o', chunk.force_encoding('UTF-8').scrub]
    end
  rescue Errno::EIO
    nil # the pseudo-terminal closed when the game exited
  end

  def stop(pid)
    return unless pid

    Process.kill('TERM', pid)
    Process.wait(pid)
  rescue Errno::ESRCH, Errno::ECHILD
    nil
  end

  def write_cast(events)
    File.open(path(:cast), 'w') do |file|
      file.puts({ version: 2, width: @cols, height: @rows, env: { TERM: 'xterm-256color' } }.to_json)
      events.each { |event| file.puts(event.to_json) }
    end
  end

  def keep_log(log_dir)
    log = Dir.glob(File.join(log_dir, '*.log')).max_by { |file| File.mtime(file) }
    FileUtils.cp(log, path(:log)) if log
    FileUtils.rm_rf(log_dir)
  end

  def make_gif
    return warn('agg not found, skipping the GIF. Install it: brew install agg') unless system('which agg > /dev/null')

    system('agg', '--quiet', path(:cast), path(:gif), exception: true)
  end
end

if $PROGRAM_NAME == __FILE__
  options = { label: 'session', out_dir: 'tmp/evidence', delay: 0.6, size: [72, 40], gif: true }
  OptionParser.new do |opts|
    opts.banner = 'Usage: bundle exec ruby scripts/record_session.rb --seed=N --keys=SCRIPT [options]'
    opts.on('--seed=N', Integer) { |value| options[:seed] = value }
    opts.on('--keys=SCRIPT') { |value| options[:keys] = value }
    opts.on('--label=NAME') { |value| options[:label] = value }
    opts.on('--ref=GIT_REF') { |value| options[:ref] = value }
    opts.on('--out=DIR') { |value| options[:out_dir] = value }
    opts.on('--delay=SECONDS', Float) { |value| options[:delay] = value }
    opts.on('--size=COLSxROWS') { |value| options[:size] = value.split('x').map(&:to_i) }
    opts.on('--no-gif') { options[:gif] = false }
    opts.on('--game-args=ARGS') { |value| (options[:game] ||= {})[:args] = value.split }
    opts.on('--env=NAME=VALUE') { |value| ((options[:game] ||= {})[:env] ||= {}).store(*value.split('=', 2)) }
  end.parse!
  abort('--seed and --keys are required. See the top of this file.') unless options[:seed] && options[:keys]

  recorder = SessionRecorder.new(**options)
  recorder.record
  puts recorder.summary
end
