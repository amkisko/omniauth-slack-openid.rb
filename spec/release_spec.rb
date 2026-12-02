# frozen_string_literal: true

require "spec_helper"
require "open3"
require "rubygems/package"
require_relative "../usr/lib/release_version_check"

RSpec.describe "usr/bin/release.rb" do
  let(:bootstrap) do
    <<~RUBY
      require_relative "usr/lib/release_version_check"
      require_relative "usr/lib/release_artifacts"
      module ReleaseVersionCheck
        def self.warn_if_already_released(**); end

        def self.rubygems_platform_digests(*)
          @registry_reads = @registry_reads.to_i + 1
          if ENV["TEST_NEVER_CONFIRM"]
            return {}
          end
          if ENV["TEST_DELAY_CONFIRMATION"]
            # First read is the pre-upload published check; wait starts on the next reads.
            return @registry_reads <= 2 ? {} : {"ruby" => "ruby-digest"}
          end
          if @registry_reads == 1
            ENV["TEST_PUBLISHED_SOURCE_DIGEST"] ? {"ruby" => ENV["TEST_PUBLISHED_SOURCE_DIGEST"]} : {}
          else
            {"ruby" => "ruby-digest"}
          end
        end
      end
      module ReleaseArtifacts
        def self.build(_directory, version)
          [{platform: "ruby", path: "omniauth-slack-openid-" + version + ".gem", sha: "ruby-digest"}]
        end
      end
      Kernel.prepend(Module.new do
        def system(*command)
          puts "EXEC:\#{command.last}"
          true
        end

        def `(command)
          ""
        end

        def sleep(seconds)
          puts "SLEEP:\#{seconds}"
        end
      end)
      load "usr/bin/release.rb"
    RUBY
  end

  it "refuses to publish when standard input ends without an answer" do
    output, error, status = Open3.capture3(Gem.ruby, "-e", bootstrap, stdin_data: "")

    aggregate_failures do
      expect(status.exitstatus).to eq(1), error
      expect(output).not_to include("EXEC:gem push")
    end
  end

  it "accepts the displayed default after an explicit Enter" do
    output, error, status = Open3.capture3(Gem.ruby, "-e", bootstrap, stdin_data: "\n")

    aggregate_failures do
      expect(status).to be_success, error
      expect(output).to include("EXEC:gem push")
      expect(output.lines.grep(/EXEC:gem push/).size).to eq(1)
      expect(output).to include("EXEC:gh release create")
      expect(output).to include("--notes-file tmp/github-release-notes.md")
      expect(output).to include("--title")
      expect(output).not_to include("--generate-notes")
    end
  end

  it "skips upload when the published digest already matches" do
    environment = {"TEST_PUBLISHED_SOURCE_DIGEST" => "ruby-digest"}
    output, error, status = Open3.capture3(environment, Gem.ruby, "-e", bootstrap, stdin_data: "\n")

    expect(status).to be_success, error
    expect(output).not_to include("EXEC:gem push")
    expect(output).to include("EXEC:gh release create")
  end

  it "stops before uploading when a published digest differs" do
    environment = {"TEST_PUBLISHED_SOURCE_DIGEST" => "different-digest"}
    output, error, status = Open3.capture3(environment, Gem.ruby, "-e", bootstrap, stdin_data: "\n")

    expect(status.exitstatus).to eq(1)
    expect(error).to include("RubyGems already has different bytes for platform ruby")
    expect(output).not_to include("EXEC:gem push")
  end

  it "waits for RubyGems to list the package after upload" do
    environment = {"TEST_DELAY_CONFIRMATION" => "1", "RELEASE_CONFIRM_INTERVAL" => "0"}
    output, error, status = Open3.capture3(environment, Gem.ruby, "-e", bootstrap, stdin_data: "\n")

    aggregate_failures do
      expect(status).to be_success, error
      expect(output.lines.grep(/EXEC:gem push/).size).to eq(1)
      expect(output).to include("SLEEP:0")
      expect(output).to include("EXEC:gh release create")
      expect(output).not_to include("has not confirmed the package")
    end
  end

  it "aborts when RubyGems never confirms the package" do
    environment = {
      "TEST_NEVER_CONFIRM" => "1",
      "RELEASE_CONFIRM_ATTEMPTS" => "2",
      "RELEASE_CONFIRM_INTERVAL" => "0"
    }
    output, error, status = Open3.capture3(environment, Gem.ruby, "-e", bootstrap, stdin_data: "\n")

    aggregate_failures do
      expect(status.exitstatus).to eq(1)
      expect(error).to include("RubyGems has not confirmed the package")
      expect(output).to include("SLEEP:0")
      expect(output).not_to include("EXEC:git tag")
    end
  end

  it "builds an installable gem without running the release" do
    require "tmpdir"

    Dir.mktmpdir do |directory|
      output, error, status = Open3.capture3(Gem.ruby, "usr/bin/release.rb", "--build-only", "--output", directory)
      expect(status).to be_success, "#{output}\n#{error}"

      archives = Dir[File.join(directory, "*.gem")].map { |file| Gem::Package.new(file) }
      expect(archives.size).to eq(1)
      archive = archives.fetch(0)
      expect(archive.spec.name).to eq("omniauth-slack-openid")
      expect(archive.spec.version.to_s).to eq(OmniAuth::SlackOpenid::VERSION)
      expect(archive.spec.platform.to_s).to eq("ruby")
    end
  end
end
