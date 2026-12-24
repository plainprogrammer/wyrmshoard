require "rails_helper"
require "open3"

# Nothing the app ships reads encrypted credentials or a master key (spec 103 AC-1.1, AC-3.4), so the production image boots
# from `SECRET_KEY_BASE` alone (issue #442). The scan reads files, not behaviour: the boot itself is proved by
# spec/backup_boot_spec.rb and by bin/image-smoke.
RSpec.describe "No encrypted credentials", type: :config do # rubocop:disable RSpec/DescribeClass -- verifies files, not a class
  # What a read of credentials or a key file looks like. `creds` is Rails' newer accessor; `encrypts`,
  # EncryptedConfiguration, EncryptedFile and `Rails.application.encrypted(...)` (which defaults to config/master.key) are
  # the other ways in.
  def pattern = /credentials|require_master_key|master[_.]key|EncryptedConfiguration|EncryptedFile|\bencrypts\b|\bencrypted\(|\bcreds\b/i

  # The development setup copies config/master.key into worktrees (spec 103 decision 3): the one named exception.
  def exceptions = %w[lib/wyrms_hoard/worktree_setup.rb]

  # A comment starts with `#` (in any file this scans), except in YAML or ERB when the line holds an ERB tag: Rails renders ERB over the whole file
  # before it reads the YAML, so a commented-out `<%= ... credentials ... %>` still runs (config/storage.yml did, until
  # spec 103).
  def comment?(line, path)
    return false unless line.lstrip.start_with?("#")
    return true unless path.end_with?(".yml", ".yaml", ".erb")

    line.exclude?("<%")
  end

  # The lines of `text` that read credentials, as "number: text".
  def offences(text, path)
    text.each_line.with_index(1).filter_map do |line, number|
      "#{number}: #{line.strip}" if pattern.match?(line) && !comment?(line, path)
    end
  end

  def scanned_paths
    out, status = Open3.capture2("git", "ls-files", "--", "app", "config", "config.ru", "Rakefile", "bin/docker-entrypoint", "db", "lib",
      chdir: Rails.root.to_s)
    raise "git ls-files failed" unless status.success?

    out.lines(chomp: true).select do |path|
      next false if exceptions.include?(path)

      path.end_with?(".rb", ".rake", ".ru") || (path.start_with?("app/") && path.end_with?(".erb")) ||
        %w[Rakefile bin/docker-entrypoint].include?(path) ||
        (path.start_with?("config/") && !path.start_with?("config/locales/") && path.end_with?(".yml", ".yaml", ".erb"))
    end
  end

  it "has no line in the app, config, db or lib that reads credentials, a master key or a key file (AC-1.1)", :aggregate_failures do
    paths = scanned_paths
    expect(paths).to include("config/storage.yml", "config/deploy.yml", "config/application.rb", "bin/docker-entrypoint", "config.ru")

    found = paths.to_h { [ it, offences(Rails.root.join(it).read, it) ] }.reject { |_, lines| lines.empty? }
    expect(found).to eq({})
  end

  describe "the scan itself (the negative control)" do
    it "flags a call, a required key and a commented ERB line that still runs", :aggregate_failures do
      expect(offences("Rails.application.credentials.dig(:a)\n", "config/a.rb")).not_to be_empty
      expect(offences("  config.require_master_key = true\n", "config/environments/production.rb")).not_to be_empty
      expect(offences("Rails.application.encrypted(\"config/x.yml.enc\").read\n", "config/a.rb")).not_to be_empty
      expect(offences("ActiveSupport::EncryptedFile.new(a)\n", "lib/a.rb")).not_to be_empty
      expect(offences("#   key: <%= Rails.application.credentials.x %>\n", "config/storage.yml")).not_to be_empty
    end

    it "passes a plain comment, in Ruby and in YAML", :aggregate_failures do
      expect(offences("# Rails.application.credentials.dig(:a)\n", "config/a.rb")).to be_empty
      expect(offences("# Use bin/rails credentials:edit to set the AWS secrets\n", "config/storage.yml")).to be_empty
    end
  end
end
