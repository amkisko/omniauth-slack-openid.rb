require "spec_helper"

describe OmniAuth::Strategies::SlackOpenid, :slack_openid do
  describe "#authorize_params" do
    # Fixed redirect_uri keeps authorize_params off OmniAuth full_host / request.scheme
    # (omniauth >= 2.2 builds callback hosts from the request unless redirect_uri is set).
    let(:options) {
      {
        redirect_uri: "https://rails.fi/auth/slack_openid/callback"
      }
    }

    before do
      OmniAuth.config.test_mode = true
      allow(strategy).to receive(:session).and_return({})
    end

    after do
      OmniAuth.config.test_mode = false
    end

    it "passes team from strategy options" do
      strategy = described_class.new(
        dummy_rack_app,
        team: "TOPTION",
        redirect_uri: "https://rails.fi/auth/slack_openid/callback"
      )
      allow(strategy).to receive(:session).and_return({})
      allow(strategy).to receive(:request).and_return(instance_double(Rack::Request, params: {}))
      expect(strategy.authorize_params[:team]).to eq("TOPTION")
    end

    it "passes team from the authorize request" do
      allow(strategy).to receive(:request).and_return(
        instance_double(Rack::Request, params: {"team" => "TREQUEST"})
      )
      expect(strategy.authorize_params[:team]).to eq("TREQUEST")
    end

    it "passes scope from the authorize request" do
      allow(strategy).to receive(:request).and_return(
        instance_double(Rack::Request, params: {"scope" => "openid,email"})
      )
      expect(strategy.authorize_params[:scope]).to eq("openid,email")
    end
  end
end
