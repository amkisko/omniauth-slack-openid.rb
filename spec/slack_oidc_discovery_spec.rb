require "spec_helper"
require_relative "../usr/reports/slack_oidc_discovery"

describe SlackOidcDiscovery do
  let(:metadata) {
    {
      "issuer" => "https://slack.com",
      "authorization_endpoint" => "https://slack.com/openid/connect/authorize",
      "token_endpoint" => "https://slack.com/api/openid.connect.token",
      "userinfo_endpoint" => "https://slack.com/api/openid.connect.userInfo",
      "jwks_uri" => "https://slack.com/openid/connect/keys"
    }
  }
  let(:jwks) { {"keys" => [{"kid" => "fixture", "kty" => "RSA", "alg" => "RS256", "n" => "abc", "e" => "AQAB"}]} }
  let(:fetch) {
    ->(uri) {
      {
        "https://slack.com/.well-known/openid-configuration" => metadata,
        "https://slack.com/openid/connect/keys" => jwks
      }.fetch(uri.to_s)
    }
  }

  it "accepts matching discovery and a signing key at the expected origin" do
    expect { described_class.check(fetch: fetch) }.not_to raise_error
  end

  it "reports drift before fetching a changed JWKS destination" do
    metadata["jwks_uri"] = "https://keys.7c3e9a1b/openid/connect/keys"
    expect { described_class.check(fetch: fetch) }.to raise_error(described_class::CheckFailed, /jwks_uri/)
  end

  it "reports a key set without an RSA signing key" do
    jwks.fetch("keys").clear
    expect { described_class.check(fetch: fetch) }.to raise_error(described_class::CheckFailed, /no RSA signing key/)
  end
end
