#!/usr/bin/env ruby
# frozen_string_literal: true

# Checks that a pull request closes an open issue the maintainer has accepted.
# Run by .github/workflows/pr-issue.yml on every pull request.
#
# Work starts with an issue: it is discussed there, and the maintainer adds
# the `accepted` label when it is ready to be built. The PR then says
# "Closes #N". PRs from the repository owner and from bots skip the check.
#
# In CI it reads the event from GITHUB_EVENT_PATH and the API token from
# GITHUB_TOKEN, and writes the result to GITHUB_STEP_SUMMARY.

require 'json'
require 'net/http'

# Decides whether a pull request may be reviewed.
class PrIssueCheck
  ACCEPTED_LABEL = 'accepted'
  CLOSING = /\b(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?)\s*:?\s+#(\d+)/i
  EXEMPT_ASSOCIATIONS = %w[OWNER].freeze
  HOW_TO = <<~TEXT.strip
    Every pull request needs an issue first, so the change is agreed before anyone writes code.
    1. Open an issue, or find one: https://github.com/Davidslv/vanilla-roguelike/issues
    2. Discuss it there. The maintainer adds the `accepted` label when it is ready to build.
    3. Put `Closes #N` in this PR's description. The check runs again when you edit it.
  TEXT

  Result = Data.define(:pass?, :message)

  # @return [Array<Integer>] issue numbers named with a closing keyword
  def self.referenced_issues(body)
    body.to_s.gsub(/<!--.*?-->/m, '').scan(CLOSING).flatten.map(&:to_i).uniq
  end

  # @param fetch_issue [#call] number -> GitHub issue hash, or nil if missing
  def initialize(body:, author:, author_association:, fetch_issue:)
    @body = body
    @author = author
    @association = author_association
    @fetch_issue = fetch_issue
  end

  def result
    return Result.new(pass?: true, message: "Skipped: #{@author} is exempt.") if exempt?

    numbers = self.class.referenced_issues(@body)
    return failure("This PR doesn't close an issue. Add `Closes #N`, or open an issue first.") if numbers.empty?

    problems = numbers.map { |number| problem_with(number) }
    passed = numbers.zip(problems).find { |_number, problem| problem.nil? }
    return Result.new(pass?: true, message: "Closes ##{passed.first}, an open, accepted issue.") if passed

    failure(problems.join("\n"))
  end

  private

  def exempt?
    EXEMPT_ASSOCIATIONS.include?(@association) || @author.to_s.end_with?('[bot]')
  end

  def problem_with(number)
    issue = @fetch_issue.call(number)
    return "##{number} doesn't exist." unless issue
    return "##{number} is a pull request, not an issue." if issue.key?('pull_request')
    return "##{number} is closed. Link an open issue." unless issue['state'] == 'open'
    return "##{number} isn't accepted yet. Wait for the `#{ACCEPTED_LABEL}` label." unless accepted?(issue)

    nil
  end

  def accepted?(issue)
    issue.fetch('labels', []).any? { |label| label['name'] == ACCEPTED_LABEL }
  end

  def failure(problem)
    Result.new(pass?: false, message: "#{problem}\n\n#{HOW_TO}")
  end
end

# Reads issues from the GitHub REST API.
class GitHubIssues
  def initialize(repo:, token:)
    @repo = repo
    @token = token
  end

  def call(number)
    uri = URI("https://api.github.com/repos/#{@repo}/issues/#{number}")
    request = Net::HTTP::Get.new(uri, 'Authorization' => "Bearer #{@token}", 'Accept' => 'application/vnd.github+json')
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(request) }
    return nil if response.is_a?(Net::HTTPNotFound)

    response.value # raises on other errors, so an outage fails loudly
    JSON.parse(response.body)
  end
end

if $PROGRAM_NAME == __FILE__
  event = JSON.parse(File.read(ENV.fetch('GITHUB_EVENT_PATH')))
  pr = event.fetch('pull_request')
  issues = GitHubIssues.new(repo: ENV.fetch('GITHUB_REPOSITORY'), token: ENV.fetch('GITHUB_TOKEN'))
  result = PrIssueCheck.new(body: pr['body'], author: pr.dig('user', 'login'),
                            author_association: pr['author_association'], fetch_issue: issues).result

  summary = ENV.fetch('GITHUB_STEP_SUMMARY', nil)
  File.write(summary, "## Linked issue\n\n#{result.message}\n", mode: 'a') if summary
  puts result.message
  exit(result.pass? ? 0 : 1)
end
