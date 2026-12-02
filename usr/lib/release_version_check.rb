# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module ReleaseVersionCheck
  YELLOW = "\033[1;33m"
  RED = "\033[1;31m"
  NC = "\033[0m"

  module_function

  def confirmation_accepted?(input)
    return false unless input

    answer = input.chomp
    answer.empty? || answer.casecmp?("y")
  end

  def warn_if_already_released(version:, package_name:, registry: :rubygems)
    warnings = []
    existing_tags = existing_git_tags(version)
    warnings << "git tag exists (#{existing_tags.join(", ")})" unless existing_tags.empty?
    warnings << "#{registry_label(registry)} has version #{version}" if registry_version_exists?(version, package_name, registry)

    return if warnings.empty?

    puts "#{YELLOW}Warning: version #{version} may already be released (#{warnings.join("; ")}).#{NC}"
  end

  # Fail unless CHANGELOG.md has a release heading for this version.
  # Accepts Keep a Changelog and plain forms:
  #   ## 1.2.3
  #   ## 1.2.3 (2026-10-27)
  #   ## [1.2.3]
  #   ## [1.2.3] - 2026-10-27
  # Rejects Unreleased headings, including "## 1.2.3 (Unreleased)".
  def require_changelog_version!(version:, path: "CHANGELOG.md")
    unless File.file?(path)
      abort "#{RED}release requires #{path} with a ## #{version} heading#{NC}"
    end
    unless changelog_includes_version?(version, path: path)
      abort "#{RED}release requires #{path} to include a version heading for #{version} " \
            "(e.g. ## #{version} or ## [#{version}])#{NC}"
    end
  end

  # Body under the version heading until the next ## heading (heading line omitted).
  def changelog_notes_for(version, path: "CHANGELOG.md")
    return nil unless File.file?(path)

    collecting = false
    body = +""
    File.foreach(path, encoding: "UTF-8") do |line|
      if collecting
        break if line.start_with?("## ")

        body << line
        next
      end

      next if line.match?(/Unreleased/i)

      collecting = true if changelog_line_has_version?(line, version)
    end
    return nil unless collecting

    notes = body.strip
    notes.empty? ? nil : "#{notes}\n"
  end

  def require_changelog_notes!(version:, path: "CHANGELOG.md")
    notes = changelog_notes_for(version, path: path)
    return notes if notes

    abort "#{RED}release requires #{path} notes under ## #{version} " \
          "(non-empty body before the next ## heading)#{NC}"
  end

  def changelog_includes_version?(version, path: "CHANGELOG.md")
    return false unless File.file?(path)

    File.foreach(path, encoding: "UTF-8") do |line|
      next if line.match?(/Unreleased/i)
      return true if changelog_line_has_version?(line, version)
    end
    false
  end

  def changelog_line_has_version?(line, version)
    return false if line.match?(/Unreleased/i)

    rest = line[/^\#\#\s+(.*)/, 1]
    return false unless rest

    rest = rest.strip
    if rest.start_with?("[")
      candidate = rest[/\A\[([^\]]+)\]/, 1]
      candidate == version
    else
      rest == version || rest.start_with?("#{version} ", "#{version}(")
    end
  end

  def existing_git_tags(version)
    [version, "v#{version}"].select do |tag|
      system("git", "rev-parse", "--verify", "refs/tags/#{tag}", out: File::NULL, err: File::NULL)
    end
  end

  def registry_version_exists?(version, package_name, registry)
    registry == :rubygems && rubygems_version_exists?(version, package_name)
  end

  def registry_label(registry)
    (registry == :rubygems) ? "RubyGems" : registry.to_s
  end

  def rubygems_version_exists?(version, gem_name)
    response = http_get("https://rubygems.org/api/v1/versions/#{gem_name}.json")
    if response
      return JSON.parse(response).any? { |entry| entry["number"] == version }
    end

    !rubygems_compact_index_digests(version, gem_name).empty?
  rescue JSON::ParserError
    false
  end

  def rubygems_platform_digests(version, gem_name)
    code, body = http_get_response("https://rubygems.org/api/v1/versions/#{gem_name}.json")
    case code
    when 200
      JSON.parse(body).select { |entry| entry["number"] == version }
        .to_h { |entry| [entry.fetch("platform"), entry.fetch("sha")] }
    when 404
      # versions.json can lag a first publish; compact index updates sooner.
      rubygems_compact_index_digests(version, gem_name)
    else
      abort "Could not read published platforms from RubyGems"
    end
  rescue JSON::ParserError, KeyError
    abort "Could not read platform digests from RubyGems"
  end

  def rubygems_compact_index_digests(version, gem_name)
    code, body = http_get_response("https://rubygems.org/info/#{gem_name}")
    return {} if code == 404
    abort "Could not read published platforms from RubyGems" unless code == 200 && body

    parse_compact_index_digests(body, version)
  end

  def parse_compact_index_digests(body, version)
    digests = {}
    body.each_line do |line|
      platform, sha = compact_index_entry(line, version)
      digests[platform] = sha if platform
    end
    digests
  end

  def compact_index_entry(line, version)
    return if line.start_with?("---") || line.strip.empty?

    version_name, metadata = line.split("|", 2)
    return unless metadata

    sha = metadata[/checksum:([a-f0-9]{64})/, 1]
    return unless sha

    [compact_index_platform(version_name.strip, version), sha]
  end

  def compact_index_platform(version_name, version)
    return "ruby" if version_name == version

    prefix = "#{version}-"
    version_name.delete_prefix(prefix) if version_name.start_with?(prefix)
  end

  def http_get(url)
    code, body = http_get_response(url)
    body if code == 200
  end

  def http_get_response(url)
    uri = URI(url)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 5, read_timeout: 5) do |http|
      request = Net::HTTP::Get.new(uri)
      request["User-Agent"] = "release-version-check"
      http.request(request)
    end

    [response.code.to_i, response.body]
  rescue
    [nil, nil]
  end
end
