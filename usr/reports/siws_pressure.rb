require "json"
require "logger"
require "rack/mock"
require "omniauth-slack-openid"

module SiwsPressure
  CALLBACK_PATH = "/auth/slack_openid/callback"
  AUTHORIZE_URL = "https://rails.fi/auth/slack_openid"
  JSON_HEADERS = {"content-type" => "application/json"}.freeze

  def self.p95(samples)
    samples.sort.fetch((samples.size * 0.95).ceil - 1)
  end

  def self.measure_stage(samples, clock)
    started = clock.call
    yield.tap { samples << clock.call - started }
  end

  def self.self_test
    stages = {authorize: [], callback: []}
    ticks = [0, 4, 4, 17, 30, 37, 37, 56].each
    2.times { stages.each_value { |samples| measure_stage(samples, ticks.method(:next)) {} } }
    actual = stages.transform_values { |samples| p95(samples) }
    raise "Stage calibration failed" unless actual == {authorize: 7, callback: 19}
    puts JSON.generate(actual.merge(aggregate: 56))
  end

  class Flow
    attr_reader :provider_calls, :fixture_bytes

    def initialize # rubocop:disable Metrics/AbcSize
      @provider_calls = 0
      token = JSON.generate(ok: true, access_token: "fixture-token", token_type: "Bearer",
        expires_in: 3600, refresh_token: "fixture-refresh")
      user_info = JSON.generate({
        "ok" => true,
        "sub" => "U123",
        "https://slack.com/team_id" => "T123",
        "https://slack.com/user_id" => "U123",
        "https://slack.com/team_name" => "Fixture",
        "https://slack.com/team_domain" => "fixture",
        "email" => "user@rails.fi",
        "email_verified" => true,
        "name" => "Fixture User",
        "picture" => "https://slack.7c3e9a1b/profile.png",
        "given_name" => "Fixture",
        "family_name" => "User",
        "locale" => "en-US"
      })
      @fixture_bytes = token.bytesize + user_info.bytesize
      stubs = Faraday::Adapter::Test::Stubs.new do |stub|
        stub.post("/api/openid.connect.token") { response(token) }
        stub.get("/api/openid.connect.userInfo") { response(user_info) }
      end
      build_connection = ->(stack) {
        stack.request(:url_encoded)
        stack.adapter(:test, stubs)
      }
      endpoint = ->(env) {
        auth = env.fetch("omniauth.auth")
        raise "Unexpected AuthHash" unless auth.uid == "T123-U123" && auth.info.email == "user@rails.fi"
        [204, {}, []]
      }
      @strategy = OmniAuth::Strategies::SlackOpenid.new(endpoint, "fixture-client", "fixture-secret",
        scope: "openid email profile", client_options: {connection_build: build_connection})
    end

    def authorize(session)
      @strategy.call(Rack::MockRequest.env_for(AUTHORIZE_URL, :method => "POST", "rack.session" => session))
    end

    def callback(session, redirect)
      status, headers = redirect
      raise "Expected an authorize redirect" unless status == 302

      state = Rack::Utils.parse_query(URI(headers.fetch("location")).query).fetch("state")
      url = "https://rails.fi#{CALLBACK_PATH}?code=fixture-code&state=#{state}"
      status, callback_headers = @strategy.call(Rack::MockRequest.env_for(url, "rack.session" => session))
      raise "Expected a successful callback, got #{status} (#{callback_headers["location"]})" unless status == 204
    end

    private def response(body)
      @provider_calls += 1
      [200, JSON_HEADERS, body]
    end
  end

  def self.run(iterations) # rubocop:disable Metrics/AbcSize
    OmniAuth.config.logger = Logger.new(File::NULL)
    OmniAuth.config.request_validation_phase = nil
    flow = Flow.new
    100.times do
      session = {}
      flow.callback(session, flow.authorize(session))
    end

    stages = {authorize: [], callback: []}
    clock = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC, :microsecond) }
    GC.start
    before_calls = flow.provider_calls
    before_objects = GC.stat(:total_allocated_objects)
    started_wall = clock.call
    started_cpu = Process.clock_gettime(Process::CLOCK_PROCESS_CPUTIME_ID, :microsecond)
    iterations.times do
      session = {}
      redirect = measure_stage(stages.fetch(:authorize), clock) { flow.authorize(session) }
      measure_stage(stages.fetch(:callback), clock) { flow.callback(session, redirect) }
    end
    cpu = Process.clock_gettime(Process::CLOCK_PROCESS_CPUTIME_ID, :microsecond) - started_cpu
    wall = clock.call - started_wall
    objects = GC.stat(:total_allocated_objects) - before_objects
    provider_calls = flow.provider_calls - before_calls
    raise "Expected one token and one userInfo call per flow" unless provider_calls == iterations * 2

    puts JSON.generate(iterations: iterations, authorize_p95_us: p95(stages.fetch(:authorize)),
      callback_p95_us: p95(stages.fetch(:callback)), wall_us: wall, cpu_us: cpu, allocated_objects: objects,
      fixture_bytes: flow.fixture_bytes, provider_calls: provider_calls)
  end
end

if ARGV == ["--self-test"]
  SiwsPressure.self_test
else
  iterations = Integer(ARGV.fetch(0, "1000"))
  abort "Iterations must be positive" unless iterations.positive?
  SiwsPressure.run(iterations)
end
