# frozen_string_literal: true

require 'spec_helper'
require_relative '../../scripts/check_pr_issue'

RSpec.describe PrIssueCheck do
  def issue(number, state: 'open', labels: ['accepted'], pull_request: false)
    { 'number' => number, 'state' => state, 'labels' => labels.map { |name| { 'name' => name } } }
      .tap { |data| data['pull_request'] = {} if pull_request }
  end

  def check(body:, issues: {}, author: 'someone', association: 'CONTRIBUTOR')
    described_class.new(body: body, author: author, author_association: association,
                        fetch_issue: ->(number) { issues[number] })
  end

  describe '.referenced_issues' do
    it 'finds every closing keyword GitHub understands' do
      body = "Closes #1\nfixes #2, Resolves #3. close #4 fixed #5 resolved #6"
      expect(described_class.referenced_issues(body)).to eq([1, 2, 3, 4, 5, 6])
    end

    it 'ignores a bare mention, which would not close the issue' do
      expect(described_class.referenced_issues('Related to #7')).to eq([])
    end

    it 'ignores references inside HTML comments, such as the template hint' do
      expect(described_class.referenced_issues('<!-- Closes #N or Closes #8 -->')).to eq([])
    end
  end

  describe '#result' do
    it 'passes a PR that closes an open, accepted issue' do
      result = check(body: 'Closes #10', issues: { 10 => issue(10) }).result
      expect(result).to have_attributes(pass?: true)
    end

    it 'fails a PR that closes no issue, and says what to do' do
      result = check(body: 'A fix').result
      expect(result).to have_attributes(pass?: false, message: a_string_including('Closes #', 'open an issue'))
    end

    it 'fails when the issue is closed' do
      result = check(body: 'Closes #10', issues: { 10 => issue(10, state: 'closed') }).result
      expect(result).to have_attributes(pass?: false, message: a_string_including('#10', 'closed'))
    end

    it 'fails when the issue has not been accepted yet' do
      result = check(body: 'Closes #10', issues: { 10 => issue(10, labels: ['bug']) }).result
      expect(result).to have_attributes(pass?: false, message: a_string_including('#10', 'accepted'))
    end

    it 'fails when the number is a pull request, not an issue' do
      result = check(body: 'Closes #10', issues: { 10 => issue(10, pull_request: true) }).result
      expect(result).to have_attributes(pass?: false, message: a_string_including('pull request'))
    end

    it 'fails when the issue does not exist' do
      expect(check(body: 'Closes #99').result).to have_attributes(pass?: false, message: a_string_including('#99'))
    end

    it 'passes when one of several issues qualifies' do
      issues = { 1 => issue(1, state: 'closed'), 2 => issue(2) }
      expect(check(body: 'Closes #1, closes #2', issues: issues).result).to have_attributes(pass?: true)
    end

    it 'skips the check for the repository owner' do
      expect(check(body: 'No issue', association: 'OWNER').result).to have_attributes(pass?: true)
    end

    it 'skips the check for bots such as Dependabot' do
      expect(check(body: '', author: 'dependabot[bot]').result).to have_attributes(pass?: true)
    end
  end
end
