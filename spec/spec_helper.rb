polyrun_cov_measure =
  ENV["POLYRUN_COVERAGE_DISABLE"] != "1" &&
  %w[1 true yes].include?(ENV["POLYRUN_COVERAGE"]&.to_s&.downcase)

if polyrun_cov_measure
  require "coverage"
  branch = %w[1 true yes].include?(ENV["POLYRUN_COVERAGE_BRANCHES"]&.to_s&.downcase)
  ::Coverage.start(lines: true, branches: branch)
end

if polyrun_cov_measure
  require "polyrun/coverage/rails"
  Polyrun::Coverage::Rails.start!(root: File.expand_path("..", __dir__))
end

$LOAD_PATH.unshift File.expand_path("../../lib", __FILE__)
require "omniauth-slack-openid"

Dir[File.expand_path("support/**/*.rb", __dir__)].each { |f| require_relative f }

RSpec.configure do |config|
end
require "polyrun/rspec_support"
Polyrun::RSpecSupport.install_sharded_formatter_compat!
Polyrun::RSpecSupport.install_failure_fragments!
Polyrun::RSpecSupport.install_worker_ping!
Polyrun::RSpecSupport.install_example_debug!
Polyrun::RSpecSupport.install_example_rails_logging!
Polyrun::RSpecSupport.install_example_timeout!
if %w[1 true yes].include?(ENV["POLYRUN_SPEC_QUALITY"]&.to_s&.downcase)
  Polyrun::RSpecSupport.install_spec_quality!
end
