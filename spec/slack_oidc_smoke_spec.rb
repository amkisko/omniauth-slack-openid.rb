require "spec_helper"
require "stringio"
require_relative "../usr/scripts/slack_oidc_smoke"

describe SlackOidcSmoke do
  let(:redirect) { "https://smoke.rails.fi/auth/slack_openid/callback" }
  let(:output) { StringIO.new }
  let(:input) { instance_double(IO) }
  let(:profile_tokens) { [] }
  let(:grants) { [] }
  let(:provider) {
    Faraday::Adapter::Test::Stubs.new do |stub|
      stub.post("/api/openid.connect.token") do |request|
        grant = Rack::Utils.parse_query(request.body).fetch("grant_type")
        grants << grant
        token = {"authorization_code" => "original-token", "refresh_token" => "rotated-token"}.fetch(grant)
        [200, {"content-type" => "application/json"},
          JSON.generate(ok: true, access_token: token, refresh_token: "fixture-refresh", expires_in: 3600)]
      end
      stub.get("/api/openid.connect.userInfo") do |request|
        profile_tokens << request.request_headers["Authorization"]
        [200, {"content-type" => "application/json"}, JSON.generate(
          "ok" => true, "https://slack.com/team_id" => "T123", "https://slack.com/user_id" => "U123",
          "email" => "test@rails.fi", "email_verified" => true
        )]
      end
    end
  }
  let(:smoke) {
    build_connection = ->(stack) {
      stack.request(:url_encoded)
      stack.adapter(:test, provider)
    }
    described_class.new(client_id: "fixture-client", client_secret: "fixture-secret", redirect_uri: redirect,
      team: "T123", client_options: {connection_build: build_connection})
  }

  before do
    allow(OmniAuth.config).to receive(:request_validation_phase).and_return(nil)
    allow(OmniAuth.config).to receive(:logger).and_return(Logger.new(File::NULL))
  end

  it "runs the state-bound callback and refresh with a redacted result" do
    allow(input).to receive(:noecho) do
      authorize_url = URI(output.string.lines.fetch(1))
      params = Rack::Utils.parse_query(authorize_url.query)
      expect(params).to include("team" => "T123", "redirect_uri" => redirect)
      expect(params.fetch("nonce")).not_to be_empty
      "#{redirect}?code=fixture-code&state=#{params.fetch("state")}"
    end

    smoke.run(input: input, output: output, refresh: true)

    expect(grants).to eq(%w[authorization_code refresh_token])
    expect(profile_tokens).to eq(["Bearer original-token", "Bearer rotated-token"])
    report = output.string.lines.last
    expect(JSON.parse(report)).to include("uid" => "[redacted]", "refresh_checked" => true)
    expect(report).not_to include("fixture-refresh", "rotated-token", "test@rails.fi", "T123", "U123")
  end

  it "refuses a pasted callback for a different local destination before exchanging the code" do
    allow(input).to receive(:noecho).and_return("https://other.rails.fi/auth/slack_openid/callback")

    expect { smoke.run(input: input, output: output) }.to raise_error(
      described_class::CheckFailed, /must match the registered local destination/
    )
    expect(grants).to be_empty
  end
end
