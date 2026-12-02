require "spec_helper"
require "rack/mock"

describe OmniAuth::Strategies::SlackOpenid, :slack_openid do
  let(:mount) { "/account" }
  let(:request_url) { "https://rails.fi/auth/slack_openid" }
  let(:callback) { "https://rails.fi#{mount}/auth/slack_openid/callback" }
  let(:session) { {} }
  let(:token_body) {
    {ok: true, access_token: "fixture-token", token_type: "Bearer",
     expires_in: 3600, refresh_token: "fixture-refresh"}
  }
  let(:profile) { raw_info }
  let(:token_requests) { [] }
  let(:profile_requests) { [] }
  let(:auth_hashes) { [] }
  let(:provider) {
    Faraday::Adapter::Test::Stubs.new do |stub|
      stub.post("/api/openid.connect.token") do |request|
        token_requests << request.body
        [200, {"content-type" => "application/json"}, JSON.generate(token_body)]
      end
      stub.get("/api/openid.connect.userInfo") do |request|
        profile_requests << request.request_headers["Authorization"]
        [200, {"content-type" => "application/json"}, JSON.generate(profile)]
      end
    end
  }
  let(:app) {
    ->(env) {
      auth_hashes << env.fetch("omniauth.auth")
      [204, {}, []]
    }
  }
  let(:strategy) {
    build_connection = ->(stack) {
      stack.request(:url_encoded)
      stack.adapter(:test, provider)
    }
    described_class.new(app, "fixture-client", "fixture-secret", scope: "openid email profile", team: "TDEFAULT",
      client_options: {connection_build: build_connection})
  }

  before do
    allow(OmniAuth.config).to receive(:request_validation_phase).and_return(nil)
    allow(OmniAuth.config).to receive(:logger).and_return(Logger.new(File::NULL))
  end

  def authorize(query = "", rack_session: session)
    status, headers = strategy.call(Rack::MockRequest.env_for("#{request_url}#{query}",
      :method => "POST", "SCRIPT_NAME" => mount, "rack.session" => rack_session))
    expect(status).to eq(302)
    URI(headers.fetch("location"))
  end

  def finish_sign_in(state)
    strategy.call(Rack::MockRequest.env_for("#{request_url}/callback?code=fixture-code&state=#{state}",
      "SCRIPT_NAME" => mount, "rack.session" => session))
  end

  it "redirects with the mounted callback, request options, and session state" do
    location = authorize("?team=TREQUEST&scope=openid,email")
    expect(location).to have_attributes(host: "slack.com", path: "/openid/connect/authorize")
    params = Rack::Utils.parse_query(location.query)
    expect(params).to include(
      "response_type" => "code",
      "redirect_uri" => callback,
      "scope" => "openid,email",
      "team" => "TREQUEST",
      "state" => session.fetch("omniauth.state")
    )
    expect(params.fetch("state")).not_to be_empty
    next_params = Rack::Utils.parse_query(authorize(rack_session: {}).query)
    expect(next_params).to include("team" => "TDEFAULT", "scope" => "openid email profile")
    expect(next_params.fetch("state")).not_to eq(params.fetch("state"))
  end

  it "keeps configured options when Rack parses non-string request parameters" do
    params = Rack::Utils.parse_query(authorize("?team%5B%5D=TREQUEST&scope%5Bname%5D=openid").query)
    expect(params).to include("team" => "TDEFAULT", "scope" => "openid email profile")
  end

  it "exchanges the code and builds the AuthHash with one userInfo request" do
    authorize
    status, = finish_sign_in(session.fetch("omniauth.state"))
    expect(status).to eq(204)
    expect(Rack::Utils.parse_query(token_requests.fetch(0))).to include(
      "code" => "fixture-code", "redirect_uri" => callback, "grant_type" => "authorization_code"
    )
    expect(profile_requests).to eq(["Bearer fixture-token"])
    auth = auth_hashes.fetch(0)
    expect(auth.uid).to eq("T0R7GR-U0R7JM")
    expect(auth.info.email).to eq(user_email)
    expect(auth.credentials).to include("refresh_token" => "fixture-refresh", "expires" => true)
    expect(auth.credentials.expires_at).to be > Time.now.to_i
    expect(session).not_to have_key("omniauth.state")
  end

  context "when userInfo supplies a JSON value other than a string for an identifier" do
    let(:profile) { raw_info.merge("https://slack.com/team_id" => 123) }

    it "returns an authentication failure before delivering an AuthHash" do
      authorize
      status, headers = finish_sign_in(session.fetch("omniauth.state"))
      expect(status).to eq(302)
      expect(Rack::Utils.parse_query(URI(headers.fetch("location")).query)).to include(
        "message" => "invalid_credentials"
      )
      expect(auth_hashes).to be_empty
    end
  end
end
