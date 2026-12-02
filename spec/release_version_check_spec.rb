# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require_relative "../usr/lib/release_version_check"

RSpec.describe ReleaseVersionCheck do
  describe ".confirmation_accepted?" do
    it "accepts an explicit yes or an interactive default" do
      expect(described_class.confirmation_accepted?("y\n")).to be(true)
      expect(described_class.confirmation_accepted?("Y\n")).to be(true)
      expect(described_class.confirmation_accepted?("\n")).to be(true)
    end

    it "rejects EOF and other answers" do
      expect(described_class.confirmation_accepted?(nil)).to be(false)
      expect(described_class.confirmation_accepted?("n\n")).to be(false)
    end
  end

  describe ".changelog_includes_version?" do
    it "accepts plain and Keep a Changelog headings" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "CHANGELOG.md")
        File.write(path, <<~MD)
          # CHANGELOG
          ## 2.0.2 (2026-11-03)
          ## [1.2.3] - 2026-01-01
          ## 9.9.9 (Unreleased)
        MD

        expect(described_class.changelog_includes_version?("2.0.2", path: path)).to be(true)
        expect(described_class.changelog_includes_version?("1.2.3", path: path)).to be(true)
        expect(described_class.changelog_includes_version?("9.9.9", path: path)).to be(false)
        expect(described_class.changelog_includes_version?("0.0.1", path: path)).to be(false)
      end
    end
  end

  describe ".require_changelog_version!" do
    it "aborts when the changelog heading is missing" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "CHANGELOG.md")
        File.write(path, "# CHANGELOG\n## 1.0.0\n")

        expect {
          expect {
            described_class.require_changelog_version!(version: "2.0.2", path: path)
          }.to output(/release requires/).to_stderr
        }.to raise_error(SystemExit)
      end
    end

    it "passes when the changelog heading is present" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "CHANGELOG.md")
        File.write(path, "# CHANGELOG\n## 2.0.2 (2026-11-03)\n")

        expect {
          described_class.require_changelog_version!(version: "2.0.2", path: path)
        }.not_to raise_error
      end
    end
  end

  describe ".require_changelog_notes!" do
    it "returns the body under the version heading" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "CHANGELOG.md")
        File.write(path, <<~MD)
          # CHANGELOG
          ## 2.0.2 (2026-11-03)
          - ship notes
          ## 2.0.1
          - older
        MD

        expect(described_class.require_changelog_notes!(version: "2.0.2", path: path))
          .to eq("- ship notes\n")
      end
    end

    it "aborts when notes are missing" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "CHANGELOG.md")
        File.write(path, "# CHANGELOG\n## 2.0.2\n## 2.0.1\n- older\n")

        expect {
          expect {
            described_class.require_changelog_notes!(version: "2.0.2", path: path)
          }.to output(/release requires/).to_stderr
        }.to raise_error(SystemExit)
      end
    end
  end

  describe ".rubygems_platform_digests" do
    it "treats a missing gem name as no published platforms" do
      allow(described_class).to receive(:http_get_response)
        .with("https://rubygems.org/api/v1/versions/omniauth-slack-openid.json")
        .and_return([404, "This rubygem could not be found.\n"])
      allow(described_class).to receive(:http_get_response)
        .with("https://rubygems.org/info/omniauth-slack-openid")
        .and_return([404, "Not Found"])

      expect(described_class.rubygems_platform_digests("0.0.1", "omniauth-slack-openid")).to eq({})
    end

    it "returns digests for the requested version" do
      body = JSON.generate([
        {"number" => "2.0.1", "platform" => "ruby", "sha" => "abc"},
        {"number" => "2.0.0", "platform" => "ruby", "sha" => "old"}
      ])
      allow(described_class).to receive(:http_get_response)
        .with("https://rubygems.org/api/v1/versions/omniauth-slack-openid.json")
        .and_return([200, body])

      expect(described_class.rubygems_platform_digests("2.0.1", "omniauth-slack-openid")).to eq("ruby" => "abc")
    end

    it "falls back to the compact index when versions.json still returns 404 after publish" do
      allow(described_class).to receive(:http_get_response)
        .with("https://rubygems.org/api/v1/versions/omniauth-slack-openid.json")
        .and_return([404, "This rubygem could not be found.\n"])
      allow(described_class).to receive(:http_get_response)
        .with("https://rubygems.org/info/omniauth-slack-openid")
        .and_return([200, <<~INFO])
          ---
          2.0.1 |checksum:3a37b4b1b29e8993dd1f402bbd595bd088727b06d39881eac15d7899804ac759,ruby:>= 3.4,created_at:2026-12-01T18:10:33Z
        INFO

      expect(described_class.rubygems_platform_digests("2.0.1", "omniauth-slack-openid"))
        .to eq("ruby" => "3a37b4b1b29e8993dd1f402bbd595bd088727b06d39881eac15d7899804ac759")
    end

    it "aborts when RubyGems cannot be reached" do
      allow(described_class).to receive(:http_get_response)
        .and_return([nil, nil])

      expect { described_class.rubygems_platform_digests("2.0.1", "omniauth-slack-openid") }
        .to raise_error(SystemExit) { |error| expect(error.status).to eq(1) }
    end
  end
end
