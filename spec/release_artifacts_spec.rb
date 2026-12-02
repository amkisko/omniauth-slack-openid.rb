# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require_relative "../usr/lib/release_artifacts"

RSpec.describe ReleaseArtifacts do
  describe ".pending_uploads" do
    let(:artifact) { {platform: "ruby", path: "pkg.gem", sha: "abc"} }

    it "keeps unpublished platforms" do
      expect(described_class.pending_uploads([artifact], {})).to eq([artifact])
    end

    it "drops platforms whose published digest matches" do
      expect(described_class.pending_uploads([artifact], "ruby" => "abc")).to eq([])
    end

    it "aborts when a published digest differs" do
      expect {
        described_class.pending_uploads([artifact], "ruby" => "different")
      }.to raise_error(SystemExit) { |error| expect(error.status).to eq(1) }
    end
  end

  describe ".wait_for_confirmation!" do
    it "returns true once pending uploads are empty" do
      reads = 0
      digests = lambda {
        reads += 1
        (reads == 1) ? {} : {"ruby" => "abc"}
      }
      artifact = {platform: "ruby", path: "pkg.gem", sha: "abc"}

      expect(described_class.wait_for_confirmation!(
        [artifact],
        digests,
        attempts: 3,
        interval: 0
      )).to be(true)
    end

    it "returns false when confirmation never arrives" do
      artifact = {platform: "ruby", path: "pkg.gem", sha: "abc"}

      expect(described_class.wait_for_confirmation!(
        [artifact],
        -> { {} },
        attempts: 2,
        interval: 0
      )).to be(false)
    end
  end

  describe ".build" do
    it "writes a ruby platform gem with a matching digest" do
      Dir.mktmpdir do |directory|
        version = OmniAuth::SlackOpenid::VERSION
        artifacts = described_class.build(directory, version)

        expect(artifacts.size).to eq(1)
        artifact = artifacts.fetch(0)
        expect(artifact.fetch(:platform)).to eq("ruby")
        expect(File.file?(artifact.fetch(:path))).to be(true)
        expect(artifact.fetch(:sha)).to match(/\A[a-f0-9]{64}\z/)
      end
    end
  end
end
