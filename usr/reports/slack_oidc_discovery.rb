require "json"
require "net/http"
require "omniauth-slack-openid"

module SlackOidcDiscovery
  class CheckFailed < StandardError; end

  STRATEGY = OmniAuth::Strategies::SlackOpenid
  KEY_COMPONENTS = %w[kid n e].freeze

  def self.check(fetch: method(:fetch_json))
    expected = expected_metadata
    metadata = fetch.call(URI.join(expected.fetch("issuer"), "/.well-known/openid-configuration"))
    check_metadata(metadata, expected)
    check_keys(fetch.call(URI(expected.fetch("jwks_uri"))))

    "Slack discovery matches the strategy endpoints and publishes an RSA signing key."
  end

  def self.expected_metadata
    options = STRATEGY.default_options.client_options
    site = options.site
    {
      "issuer" => site,
      "authorization_endpoint" => URI.join(site, options.authorize_url).to_s,
      "token_endpoint" => URI.join(site, options.token_url).to_s,
      "userinfo_endpoint" => URI.join(site, STRATEGY::USER_INFO_PATH).to_s,
      "jwks_uri" => URI.join(site, "/openid/connect/keys").to_s
    }
  end

  def self.check_metadata(metadata, expected)
    raise CheckFailed, "Discovery document must be a JSON object" unless metadata.is_a?(Hash)

    mismatched = expected.keys.reject { |key| metadata[key] == expected[key] }
    unless mismatched.empty?
      raise CheckFailed, "Slack discovery differs in #{mismatched.join(", ")}"
    end
  end

  def self.check_keys(jwks)
    keys = jwks["keys"] if jwks.is_a?(Hash)
    unless keys.is_a?(Array) && keys.any? { |key| signing_key?(key) }
      raise CheckFailed, "Slack JWKS has no RSA signing key for RS256"
    end
  end

  def self.signing_key?(key)
    key.is_a?(Hash) && key["kty"] == "RSA" && [nil, "RS256"].include?(key["alg"]) &&
      [nil, "sig"].include?(key["use"]) &&
      KEY_COMPONENTS.all? { |field| key[field].is_a?(String) && !key[field].empty? }
  end

  def self.fetch_json(uri)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10,
      write_timeout: 5, max_retries: 0) { |http| http.get(uri.request_uri) }
    unless response.is_a?(Net::HTTPSuccess)
      raise CheckFailed, "Slack returned HTTP #{response.code} for #{uri.path}"
    end
    JSON.parse(response.body)
  rescue JSON::ParserError
    raise CheckFailed, "Slack returned invalid JSON for #{uri.path}"
  rescue IOError, SystemCallError, SocketError, Timeout::Error, OpenSSL::SSL::SSLError => error
    raise CheckFailed, "Slack request failed for #{uri.path} (#{error.class})"
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    puts SlackOidcDiscovery.check
  rescue SlackOidcDiscovery::CheckFailed => error
    abort error.message
  end
end
