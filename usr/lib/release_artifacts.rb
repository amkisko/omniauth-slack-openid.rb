# frozen_string_literal: true

require "digest"
require "fileutils"
require "rubygems/package"

module ReleaseArtifacts
  GEM_NAME = "omniauth-slack-openid"
  GEMSPEC = "#{GEM_NAME}.gemspec"

  module_function

  def build(directory, version)
    FileUtils.mkdir_p(directory)
    source = Gem::Specification.load(GEMSPEC)
    abort "Could not load #{GEMSPEC}" unless source

    path = paths(directory, version).fetch("ruby")
    Gem::Package.build(source, false, false, path)
    read(directory, version)
  end

  def paths(directory, version)
    {"ruby" => File.join(directory, "#{GEM_NAME}-#{version}.gem")}
  end

  def read(directory, version)
    paths(directory, version).map { |platform, path| artifact_for(path, platform, version) }
  rescue Gem::Package::FormatError, Errno::ENOENT => error
    abort error.message
  end

  def artifact_for(path, platform, version)
    spec = Gem::Package.new(path).spec
    unless spec.name == GEM_NAME && spec.version.to_s == version && spec.platform.to_s == platform
      abort "Unexpected gem identity in #{path}"
    end

    {platform: platform, path: path, sha: Digest::SHA256.file(path).hexdigest}
  end

  def pending_uploads(artifacts, published_digests)
    artifacts.reject do |artifact|
      platform = artifact.fetch(:platform)
      next false unless published_digests.key?(platform)

      if published_digests.fetch(platform) != artifact.fetch(:sha)
        abort "RubyGems already has different bytes for platform #{platform}"
      end
      true
    end
  end

  def wait_for_confirmation!(artifacts, digests_proc, attempts: nil, interval: nil)
    attempts = Integer(ENV.fetch("RELEASE_CONFIRM_ATTEMPTS", "12")) if attempts.nil?
    interval = Float(ENV.fetch("RELEASE_CONFIRM_INTERVAL", "2")) if interval.nil?
    attempts.times do |index|
      return true if pending_uploads(artifacts, digests_proc.call).empty?

      sleep(interval) if index < attempts - 1
    end
    false
  end
end
