#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"
require "optparse"
require "shellwords"
require_relative "../lib/release_artifacts"
require_relative "../lib/release_version_check"

APPRAISAL_GEMFILES = %w[ruby ruby40].freeze
VERSION_FILE = "lib/omniauth/slack_openid.rb"

def execute_command(command)
  green = "\033[0;32m"
  red = "\033[1;31m"
  nc = "\033[0m"

  puts "#{green}#{command}#{nc}"
  shell_command = command.include?("|") ? "set -o pipefail; #{command}" : command
  unless system("bash", "-c", shell_command)
    puts "#{red}Command failed: #{command}#{nc}"
    exit 1
  end
end

def read_version(path)
  version = File.read(path)[/VERSION\s*=\s*"([0-9.]+)"/, 1]
  abort "Could not read VERSION from #{path}" unless version

  version
end

root_dir = File.expand_path("../..", __dir__)
output_directory = "tmp/release"
build_only = false
artifact_directory = nil
OptionParser.new do |options|
  options.on("--build-only", "Build the release gem locally") { build_only = true }
  options.on("--output DIR", "Directory for the built gem") { |value| output_directory = File.expand_path(value) }
  options.on("--artifacts DIR", "Publish a previously built gem") { |value| artifact_directory = File.expand_path(value) }
end.parse!
abort "Unexpected release arguments: #{ARGV.join(" ")}" unless ARGV.empty?
abort "Choose --build-only or --artifacts" if build_only && artifact_directory

# rubocop:disable ThreadSafety/DirChdir -- release script must run from repo root regardless of caller cwd
Dir.chdir(root_dir) do
  version = read_version(VERSION_FILE)

  if build_only
    ReleaseArtifacts.build(output_directory, version).each do |artifact|
      puts "#{artifact[:sha]}  #{artifact[:path]}"
    end
    exit 0
  end

  FileUtils.mkdir_p("tmp")

  execute_command("bundle")
  execute_command("bundle exec appraisal generate")
  execute_command("bundle exec appraisal install")
  execute_command("bundle exec rubocop -a 2>&1 | tee tmp/rubocop.log")
  execute_command("bundle exec rbs validate")

  APPRAISAL_GEMFILES.each do |gemfile|
    next if gemfile == "ruby40" && Gem::Version.new(RUBY_VERSION) < Gem::Version.new("4.0.0")

    execute_command(
      "BUNDLE_GEMFILE=gemfiles/#{gemfile}.gemfile " \
      "POLYRUN_COVERAGE=1 POLYRUN_WORKER_OUTPUT_ROUTING=1 POLYRUN_WORKER_OUTPUT_PREFIX=0 " \
      "bundle exec polyrun parallel-rspec --workers 5 --merge-failures -c polyrun.yml " \
      "2>&1 | tee tmp/polyrun-rspec-#{gemfile}.log"
    )
  end

  puts "Tests passed. Checking git status..."

  git_status = `git status --porcelain --untracked-files=all 2>/dev/null`.strip
  unless git_status.empty?
    puts "\033[1;31mgit working directory not clean, please commit your changes first \033[0m"
    puts "\033[1;33mNote: rubocop -a may have modified files. Review and commit changes before releasing.\033[0m"
    exit 1
  end

  gem_name = ReleaseArtifacts::GEM_NAME

  ReleaseVersionCheck.require_changelog_version!(version: version)
  changelog_notes = ReleaseVersionCheck.require_changelog_notes!(version: version)
  ReleaseVersionCheck.warn_if_already_released(version: version, package_name: gem_name, registry: :rubygems)

  artifacts = if artifact_directory
    ReleaseArtifacts.read(artifact_directory, version)
  else
    ReleaseArtifacts.build(output_directory, version)
  end

  puts "Ready to release #{gem_name} #{version}"
  artifacts.each { |artifact| puts "#{artifact[:sha]}  #{artifact[:path]}" }
  print "Continue? [Y/n] "
  unless ReleaseVersionCheck.confirmation_accepted?($stdin.gets)
    puts "Exiting"
    exit 1
  end

  FileUtils.mkdir_p("tmp")
  notes_path = "tmp/github-release-notes.md"
  File.write(notes_path, changelog_notes)

  published = ReleaseVersionCheck.rubygems_platform_digests(version, gem_name)
  ReleaseArtifacts.pending_uploads(artifacts, published).each do |artifact|
    execute_command(Shellwords.join(["gem", "push", artifact.fetch(:path)]))
  end
  # MFA and registry indexing can lag the versions API right after a successful push.
  confirmed = ReleaseArtifacts.wait_for_confirmation!(artifacts, lambda {
    ReleaseVersionCheck.rubygems_platform_digests(version, gem_name)
  })
  unless confirmed
    abort "RubyGems has not confirmed the package. Retry with --artifacts #{artifact_directory || output_directory}"
  end
  execute_command("git tag #{version}")
  execute_command("git push origin HEAD \"refs/tags/#{version}\"")
  execute_command("gh release create #{version} --title #{version} --notes-file #{notes_path}")
end
# rubocop:enable ThreadSafety/DirChdir
