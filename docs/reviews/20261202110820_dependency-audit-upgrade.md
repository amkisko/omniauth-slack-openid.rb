# Dependency audit and upgrade to latest safe

## Participants

- Andrei Makarov (@amkisko).

## Decisions

- Depth: full (Pass 0 recon through Pass 4 disposition), then apply upgrades the person asked for.
- Hot-path direct: `omniauth`, `omniauth-oauth2`, `oauth2`, `base64` — upgrade to latest safe registry versions and raise gemspec floors.
- Hot-path transitive: `rack`, `rack-protection`, `faraday`, `jwt`, `hashie`, `snaky_hash` — upgrade with parents where Bundler resolves them; keep `hashie` on 5.x because `snaky_hash` requires `hashie < 6`.
- Dev/test: upgrade `polyrun` to 3.2.0 and adapt `spec/spec_helper.rb` to `Polyrun::RSpecSupport`; keep `rubocop-rspec` at 3.10.2 because `standard` 1.57 pins `rubocop ~> 1.91` while `rubocop-rspec` 3.11 needs `rubocop ~> 1.92`.
- Disposition primary values applied:
  - `omniauth` — upgrade (2.1.4 → 2.4.2; floor `>= 2.3.1`)
  - `omniauth-oauth2` — upgrade (1.9.0 → 1.10.1; floor `>= 1.10.1`)
  - `oauth2` — upgrade (2.0.25 → 2.1.0; floor `>= 2.1.0`)
  - `base64` — keep (already at registry latest 0.3.0)
  - `rack` / `rack-protection` — upgrade (transitive; 3.2.6 → 3.2.9, 4.2.1 → 4.2.2)
  - `polyrun` — upgrade (2.2.9 → 3.2.0; floor `>= 3.2.0`)
  - `hashie` — keep (pinned by `snaky_hash`)
  - `rubocop-rspec` / `rubocop` / `standard` — keep (cluster pin)
  - `appraisal` — keep (latest still 2.5.0)
- Upgrade impact classification: `omniauth` / `omniauth-oauth2` / `oauth2` / `polyrun` were `adapt-needed` (test double / require-path / session helpers); must-adapt done in this tree. `rack` / `rack-protection` `patch-safe` for this gem's execute path.
- Do not reintroduce advisory scanning into `test.yml`; keep on-demand `dependency-audit.yml` and `make audit`.

## Effects

- `bundle exec bundler-audit check --update` then `--no-update` on `Gemfile.lock`, `gemfiles/ruby.gemfile.lock`, and `gemfiles/ruby40.gemfile.lock`: no vulnerabilities found after the bump (before: CVE-2026-63183 / GHSA-m27g-v28p-f9fx on omniauth 2.1.4; four rack GHSAs on 3.2.6; three rack-protection GHSAs on 4.2.1).
- Hot-path libyears (six packages vs registry publish dates): total before ≈ 4.15 y, after ≈ 0.0 y.
- `bundle exec rubocop`: 31 files, no offenses. `bundle exec rbs validate`: exit 0.
- `bundle exec polyrun parallel-rspec --workers 5 --merge-failures -c polyrun.yml`: exit 0 after authorize_params specs set a fixed `redirect_uri` so OmniAuth `full_host` does not need `request.scheme` on unit doubles.
- Upgrade resource compare (base `69c13a4`, head working tree; host arm64 Darwin; probe `usr/reports/resource_smoke.rb` 10_000 `generate_uid` iterations; n=3):
  - CPU seconds median base 0.001309, head 0.001267 (raw base 0.001309/0.001251/0.001312; head 0.001267/0.001197/0.001290). Directional claim not asserted.
  - Retained heap bytes 512 on both.
  - Named package install storage (KB on disk): base sum 2336, head sum 2468 (+132, mostly polyrun 1136 → 1320).
  - Shipped gem bytes: base and head both 11264 (`gem build`).
- Polyrun 3.2.0 native extension needed `SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk` on this host (MacOSX27.2 SDK linker `tapi` / `arm64e.x1` failure). Same workaround as the runtime-support note.

## Next

- hardening episode: engineering-audit then pressure-benchmarking on Sign-in with Slack Rack path (`lib/omniauth/strategies/slack_openid.rb`, `usr/reports/siws_pressure.rb`) after hosts pick up OmniAuth 2.4 / oauth2 2.1.
- Cut a release that carries the new runtime floors and CHANGELOG Unreleased bullets when ready.
- When `standard` allows `rubocop ~> 1.92`, bump `rubocop-rspec` to 3.11.0.

## Source

- [omniauth-slack-openid.gemspec](../../omniauth-slack-openid.gemspec)
- [Gemfile.lock](../../Gemfile.lock)
- [gemfiles/ruby.gemfile.lock](../../gemfiles/ruby.gemfile.lock)
- [gemfiles/ruby40.gemfile.lock](../../gemfiles/ruby40.gemfile.lock)
- [docs/dependencies/20261202110820_omniauth-cve-2026-63183.md](../dependencies/20261202110820_omniauth-cve-2026-63183.md)
- [docs/dependencies/20261202110820_rack-and-rack-protection-advisories.md](../dependencies/20261202110820_rack-and-rack-protection-advisories.md)
- [docs/changelogs/20261202110820_runtime-dependency-floors.md](../changelogs/20261202110820_runtime-dependency-floors.md)
- https://github.com/omniauth/omniauth/security/advisories/GHSA-m27g-v28p-f9fx
- https://github.com/rack/rack/security/advisories
- https://github.com/sinatra/sinatra/security/advisories
