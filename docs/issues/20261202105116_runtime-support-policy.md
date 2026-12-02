# Runtime support policy (MRI 3.4+, alternate VMs)

## Participants

- Andrei Makarov (@amkisko).

## Decisions

- Keep `required_ruby_version` at `>= 3.4`. Do not lower the floor toward the locked dependency-chain minimum or toward historical MRI such as 1.8.7.
- With the locked runtime graph in this checkout, `faraday` 2.14.3 requires Ruby `>= 3.0` and `multi_xml` 0.9.1 requires Ruby `>= 3.2`. That chain's install floor is `>= 3.2`: stricter than `omniauth` / `oauth2` alone, looser than this gem's declared `>= 3.4`.
- Keep CI on CRuby/MRI 3.4 and 4.0 only. Do not add a JRuby, TruffleRuby, or Spinel matrix.
- Treat JRuby, TruffleRuby, and other Ruby implementations that can install this gem's runtime dependencies and run OmniAuth/Rack as best-effort: no CI proof, no "works on" claim.
- Treat Ruby older than 3.4 as not supported. An installable path for Ruby 1.8.7 would need a separate dependency tree, not this product.
- Treat [matz/spinel](https://github.com/matz/spinel) as out of scope. Spinel is an AOT compiler for a Ruby subset to native code; it is not an OmniAuth/Rack host for this gem.
- Prefer pure-Ruby strategy code with no `RUBY_ENGINE` branches. Make `INFO_DATA` use explicit `keyword_init: true` so keyword construction matches the call sites.
- Ship a read-only `usr/reports/runtime_support.rb` smoke for maintainers to run by hand on alternate engines. Do not wire it into CI.
- Do not open a `docs/dependencies/` note for the host SDK linker failures below; they are Command Line Tools / macOS SDK mismatches, not defects in this gem or in JRuby/TruffleRuby language support.

## Effects

- README states CI-tested, best-effort, and not-supported runtimes.
- `INFO_DATA` construction stays keyword-based with `keyword_init: true`.
- Maintainers can load the strategy and call `generate_uid` through the runtime support report without a new workflow.
- `bundle exec ruby -Ilib usr/reports/runtime_support.rb` exited 0 under CRuby/MRI 4.0.2 (`RUBY_ENGINE=ruby`, `generate_uid=T0RUNTIME-U0RUNTIME`).
- Installed `truffleruby-40.0.0` via `rbenv install`. Installed `jruby-10.1.3.0` from the Maven `jruby-dist` binary tarball into the local rbenv versions tree after `rbenv install jruby-10.1.3.0` failed building native `jruby-launcher` against the MacOSX27.2 SDK (`tapi` / `arm64e.x1` linker errors).
- With runtime gems in a temporary `GEM_HOME`, `RBENV_VERSION=jruby-10.1.3.0 ruby -Ilib usr/reports/runtime_support.rb` exited 0 (`RUBY_ENGINE=jruby`, `RUBY_VERSION=4.0.9`, `generate_uid=T0RUNTIME-U0RUNTIME`).
- The same smoke under TruffleRuby failed when the default SDK was MacOSX27.2 (`bigdecimal` native build, same `tapi` / `arm64e.x1` errors). With `SDKROOT` set to the Command Line Tools MacOSX26.sdk, `RBENV_VERSION=truffleruby-40.0.0 ruby -Ilib usr/reports/runtime_support.rb` exited 0 (`RUBY_ENGINE=truffleruby`, `RUBY_VERSION=4.0.2`, `generate_uid=T0RUNTIME-U0RUNTIME`).

## Next

- Do not expand CI unless a supported consumer requires a named engine gate.
- On future macOS 27 hosts, set `SDKROOT` to a MacOSX26.x SDK when compiling native gems for TruffleRuby, or install JRuby from the binary dist when `jruby-launcher` fails.

## Source

- [omniauth-slack-openid.gemspec](../../omniauth-slack-openid.gemspec)
- [lib/omniauth/strategies/slack_openid.rb](../../lib/omniauth/strategies/slack_openid.rb)
- [.github/workflows/test.yml](../../.github/workflows/test.yml)
- https://github.com/matz/spinel
- [CHANGELOG.md](../../CHANGELOG.md) (2.0.0 Ruby 3.4 floor)
- https://repo1.maven.org/maven2/org/jruby/jruby-dist/10.1.3.0/jruby-dist-10.1.3.0-bin.tar.gz
