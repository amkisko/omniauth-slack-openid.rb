require "omniauth-slack-openid"

module RuntimeSupport
  class CheckFailed < StandardError; end

  STRATEGY = OmniAuth::Strategies::SlackOpenid

  def self.check
    uid = STRATEGY.generate_uid("T0RUNTIME", "U0RUNTIME")
    unless uid == "T0RUNTIME-U0RUNTIME"
      raise CheckFailed, "generate_uid returned #{uid.inspect}"
    end

    unless STRATEGY < OmniAuth::Strategies::OAuth2
      raise CheckFailed, "SlackOpenid must inherit OmniAuth::Strategies::OAuth2"
    end

    [
      "RUBY_ENGINE=#{RUBY_ENGINE}",
      "RUBY_VERSION=#{RUBY_VERSION}",
      "Gem::VERSION=#{Gem::VERSION}",
      "OmniAuth::SlackOpenid::VERSION=#{OmniAuth::SlackOpenid::VERSION}",
      "generate_uid=#{uid}"
    ].join("\n")
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    puts RuntimeSupport.check
  rescue RuntimeSupport::CheckFailed => error
    abort error.message
  end
end
