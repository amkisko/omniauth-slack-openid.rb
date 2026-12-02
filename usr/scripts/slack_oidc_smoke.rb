require "io/console"
require "json"
require "logger"
require "securerandom"
require "rack/mock"
require "omniauth-slack-openid"

class SlackOidcSmoke
  class CheckFailed < StandardError; end

  STRATEGY = OmniAuth::Strategies::SlackOpenid
  REQUEST_PATH = "/auth/slack_openid"

  def initialize(client_id:, client_secret:, redirect_uri:, team: nil, client_options: {})
    @redirect = URI(redirect_uri)
    unless local_redirect?(@redirect) && @redirect.query.nil?
      raise CheckFailed, "Use a registered rails.fi callback URL with a path and no query or fragment."
    end

    logger = Logger.new(File::NULL)
    @strategy = STRATEGY.new(method(:capture_callback), client_id, client_secret,
      scope: "openid email profile", team: team, redirect_uri: redirect_uri, callback_path: @redirect.path,
      authorize_params: {nonce: SecureRandom.hex(24)},
      client_options: {logger: logger, connection_opts: {request: {open_timeout: 5, timeout: 15}}}.merge(client_options))
  end

  def run(input: $stdin, output: $stdout, refresh: false)
    @auth = @access_token = nil
    session = {}
    callback = read_callback(input, output, authorization_url(session))

    status, = @strategy.call(Rack::MockRequest.env_for(callback.to_s, "rack.session" => session))
    raise CheckFailed, "Slack sign-in failed. Check the callback and app configuration." unless status == 204 && @auth

    check_refresh if refresh
    output.puts JSON.generate(redacted_summary(refresh))
  rescue URI::InvalidURIError
    raise CheckFailed, "The callback URL could not be read."
  end

  private

  def redacted_summary(refresh)
    {
      provider: @auth.provider, uid: "[redacted]",
      info: {verified_email_present: !@auth.info.email.nil?},
      credentials: {expires: @auth.credentials.expires, refresh_token_present: !!@auth.credentials.refresh_token},
      refresh_checked: refresh
    }
  end

  def authorization_url(session)
    environment = Rack::MockRequest.env_for("https://rails.fi#{REQUEST_PATH}",
      :method => "POST", "rack.session" => session)
    status, headers = @strategy.call(environment)
    raise CheckFailed, "Could not start Slack sign-in." unless status == 302 && session["omniauth.state"]

    headers.fetch("location")
  end

  def read_callback(input, output, url)
    output.puts "Open this URL in your browser and approve sign-in."
    output.puts url
    output.puts "Paste the full callback URL from the address bar. Input is hidden."
    callback = URI(input.noecho(&:gets).to_s.strip)
    output.puts
    unless local_redirect?(callback) && destination(callback) == destination(@redirect)
      raise CheckFailed, "The callback URL must match the registered local destination."
    end
    callback
  end

  def capture_callback(env)
    @auth = env.fetch("omniauth.auth")
    @access_token = env.fetch("omniauth.strategy").access_token
    [204, {}, []]
  end

  def check_refresh
    raise CheckFailed, "Slack supplied no refresh token." unless @access_token.refresh_token

    refreshed = @access_token.refresh
    profile = refreshed.get(STRATEGY::USER_INFO_PATH).parsed
    unless same_identity?(profile, @auth.extra.data)
      raise CheckFailed, "The refreshed token did not return the same Slack identity."
    end
  end

  def same_identity?(profile, original)
    profile.is_a?(Hash) && profile["ok"] == true &&
      profile["https://slack.com/team_id"] == original.team_id && profile["https://slack.com/user_id"] == original.user_id
  end

  def local_redirect?(uri)
    uri.is_a?(URI::HTTP) && (uri.host == "rails.fi" || uri.host&.end_with?(".rails.fi")) &&
      !uri.path.empty? && uri.path != REQUEST_PATH && uri.userinfo.nil? && uri.fragment.nil?
  end

  def destination(uri)
    [uri.scheme, uri.host, uri.port, uri.path]
  end
end

if $PROGRAM_NAME == __FILE__
  if ARGV == ["--help"]
    puts "Usage: bundle exec ruby -Ilib usr/scripts/slack_oidc_smoke.rb [--refresh]"
    puts "Set SLACK_CLIENT_ID, SLACK_CLIENT_SECRET, SLACK_REDIRECT_URI, and optionally SLACK_TEAM."
    exit
  end

  abort "Use --help for usage." unless ARGV.empty? || ARGV == ["--refresh"]
  abort "Run the smoke check from an interactive terminal." unless $stdin.tty?

  OmniAuth.config.logger = Logger.new(File::NULL)
  # The local CLI creates the POST itself. OmniAuth still verifies callback state.
  OmniAuth.config.request_validation_phase = nil
  begin
    SlackOidcSmoke.new(
      client_id: ENV.fetch("SLACK_CLIENT_ID"),
      client_secret: ENV.fetch("SLACK_CLIENT_SECRET"),
      redirect_uri: ENV.fetch("SLACK_REDIRECT_URI"),
      team: ENV["SLACK_TEAM"]
    ).run(refresh: ARGV == ["--refresh"])
  rescue SlackOidcSmoke::CheckFailed => error
    abort error.message
  rescue KeyError, URI::InvalidURIError, OAuth2::Error, OAuth2::TimeoutError, OAuth2::ConnectionError => error
    abort "Slack smoke check failed (#{error.class})."
  end
end
