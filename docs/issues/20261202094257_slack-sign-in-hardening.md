# Slack sign-in engineering audit and pressure measurements

## Participants

- Andrei Makarov (@amkisko).

## Decisions

- Scope the measurements to one Rack authorization request and callback per login. The callback makes one token request and one userInfo request. Both use Faraday's in-process test adapter. Network bytes and energy are outside the local probe. The public discovery check ran separately.
- Isolate one change per trial against the same strategy source from revision `6e57fd6`. Keep the AuthHash representation, userInfo identity model, and compound UID.
- Use allocations as the primary resource gate. Tighten the local 2,500-login trial ceiling to 12,590,000 objects, below every stress sample. Use the stress maximum times 1.15 for the timing and process-lifetime RSS guardrails. Keep the fixture size at 468 bytes and provider calls at two per login. No workstation timing thresholds enter CI.
- Run 100 warmup logins in each process. Use five processes per load for baseline and stress, three per isolated optimization, and five per build for a final alternating comparison. RSS is the child's process-lifetime peak from Python `os.wait4` on macOS, in bytes.
- Run `bundle exec ruby -Ilib usr/reports/siws_pressure.rb --self-test` to calibrate. The known authorize and callback p95 values were 7 and 19, with aggregate 56. In the 10-login direct check the p95 values were 276 and 777 microseconds, wall time was 7,663 microseconds and CPU time was 7,583 microseconds. The stage and aggregate meters report distinct values.
- Reproduce with `bundle exec ruby -Ilib usr/reports/siws_pressure.rb 500` and `bundle exec ruby -Ilib usr/reports/siws_pressure.rb 2500`. The process wrapper was `python3 tmp/siws-pressure/sample.py LABEL LOAD SAMPLES [LIB]`. It runs `bundle exec ruby -I LIB -I lib usr/reports/siws_pressure.rb LOAD` in a fresh process for each sample. Put an alternate strategy in `LIB/omniauth/strategies/slack_openid.rb` to repeat one change without modifying the checkout.

## Effects

### Initial audit and verification

1. Rack routing and external protocol. OmniAuth's default `callback_path` already contains `SCRIPT_NAME`. The authorize redirect and token exchange each contained the mount twice before the fix. Both now use the single registered path. The Rack test exercises both phases.
2. Boundary validation. Rack parses nested parameters as collections. The strategy now uses non-empty string request overrides, retaining the configured workspace and scopes for collections. The provider must supply non-blank string identifiers. The Rack test showed that a numeric provider identifier reached AuthHash before the fix and now returns `invalid_credentials`.
3. Trace and identification. The callback surface delivers the workspace-bound UID, profile, and access credentials to the host. The request `team` is a workspace hint. The host owns account lookup, tenancy, token storage, and retention. The smoke CLI takes a pasted URL through a hidden terminal prompt and holds credentials in process memory. The fixture checks the token exchange, refresh, redacted output, and refusal of a mismatched destination. Live consent and terminal behavior remain for a maintainer with a configured Slack app.
4. Provider drift. The discovery report matched the live issuer, authorize, token, userInfo, and JWKS URLs and found an RSA signing key. Fixture tests cover endpoint drift and missing keys. Its workflow runs weekly and on demand. Discovery and key reads use no Slack credentials.
5. Release surface. Added a 12,288-byte CI ceiling for the compressed RubyGem and a separate build wall-time measurement. Three local builds each produced 9,216 bytes at the starting revision and 10,752 bytes after the change. The final package includes the expanded README. The selected ceiling leaves 1,536 bytes of headroom. Times were 0.22, 0.14, 0.13 seconds at the starting revision and 0.13 seconds in each final sample. These were local arm64 macOS builds with Ruby 4.0.2 on 2026-12-02 at 07:50:48-07:50:49 UTC. The CI runner has its own sample series.
6. Scope exclusions. The gem has no front-end code, installed client, persistent data store, queue, service telemetry, or learned component. Host-side session retention and Slack-side live latency were outside the fixture.

Pressure measurements ran on arm64 macOS with Ruby 4.0.2 from `2026-12-02T07:44:16.488829+00:00` to `2026-12-02T07:49:48.523494+00:00`. The RSS series covers process boot, fixture and measured flow. The wall and CPU totals cover the measured flow.

### Local ceilings at 2,500 logins

- `allocated_objects` 12,590,000
- `cpu_us` 2,159,381
- `peak_rss_bytes` 57,579,930
- `authorize_p95_us` 431
- `callback_p95_us` 960
- `wall_us` 2,167,051

Isolated optimize and prove cycles. Pass or miss refers to the tightened allocation gate and the sibling guardrails. Contract checks also govern acceptance.

1. Freeze static string literals. Primary series was allocations. Gate passed. Keep.
2. Read the parsed request parameters once. Primary series was authorize p95. Gate missed. Keep with the request value guard. The latency change did not clear the noise floor.
3. Bind the memoized userInfo value once while building extra. Primary series was callback p95. Gate missed. Discard. The timing ranges overlap.
4. Bind the memoized userInfo value once while building info. Primary series was callback p95. Gate missed. Discard. The timing ranges overlap.
5. Read the two identifiers with values_at. Primary series was allocations. Gate missed. Discard. It adds an array per callback.
6. Construct the profile struct positionally. Primary series was allocations. Gate missed. Discard. It couples the fields to their order and the reduction misses the allocation target.
7. Disable userInfo key normalization. Primary series was allocations. Gate passed. Discard. This changes the observable raw_info key and value representation.
8. Disable token response key normalization. Primary series was allocations. Gate passed. Discard. This changes token parsing behavior.
9. Validate the provider identifier type before testing presence. Primary series was allocations. Gate missed. Keep with the non-blank check as a correctness fix. The trial misses the allocation target.
10. Reuse a map of string request keys to symbols. Primary series was allocations. Gate missed. Discard. The reduction misses the target and adds another allowlist.

Raw sample vectors below are in acquisition order within each row. Each semicolon separates one process.

```text
label: allocations CPU_us peak_RSS_bytes authorize_p95_us callback_p95_us wall_us
baseline: 2524475 380132 49283072 311 886 382361; 2524462 400833 50331648 343 1066 410407; 2524475 375384 50069504 280 837 376708; 2524471 357410 49823744 235 791 359025; 2524457 356262 50216960 240 771 357518
stress: 12622881 1868277 49872896 362 833 1875157; 12622231 1868155 49856512 289 831 1872643; 12622297 1877722 49397760 374 828 1884392; 12622179 1842003 50069504 252 825 1846817; 12622236 1867853 49577984 254 834 1871324
01-frozen-literals: 12547280 1772253 49725440 230 765 1778464; 12548047 1893663 49528832 357 816 1898778; 12547526 1905301 50085888 340 851 1920341
02-request-params-once: 12622881 1826294 49643520 339 786 1832346; 12622881 1886488 50085888 338 800 1892847; 12622194 1869617 50151424 265 841 1874642
03-extra-read-once: 12622045 1797300 50053120 240 795 1804540; 12621987 1885098 50282496 259 852 1892140; 12622201 1816339 50053120 227 794 1818428
04-info-read-once: 12622189 1778899 50151424 224 767 1783292; 12622197 1794020 50085888 227 774 1797753; 12622012 1837332 50315264 236 823 1840851
05-identity-values-at: 12629719 1850781 50216960 233 817 1852826; 12629689 1807638 50020352 229 780 1809813; 12629713 1757040 50020352 218 757 1760572
06-positional-struct: 12619751 1748272 49692672 214 726 1751168; 12619899 1831900 49889280 328 789 1835384; 12620381 1841625 49938432 321 761 1843951
07-userinfo-plain-hash: 8354338 1542115 49627136 233 652 1546135; 8354346 1518271 49790976 220 633 1522029; 8354343 1501289 49971200 216 620 1504441
08-token-plain-hash: 9546771 1662013 49922048 252 729 1664023; 9546730 1637075 49872896 246 706 1639071; 9546729 1609266 49659904 239 673 1612768
09-identity-string-guard: 12622187 1799017 50036736 231 782 1806448; 12622196 1816414 50200576 240 794 1820244; 12622179 1814783 50069504 229 799 1816599
10-wire-key-lookup: 12617537 1820613 49528832 322 777 1824281; 12616990 1809025 49840128 230 768 1817515; 12617583 1825976 49610752 332 762 1829139
paired-base: 12622881 1790159 49840128 311 763 1792649; 12622194 1682321 50298880 208 720 1684918; 12622256 1712150 49938432 209 724 1715403; 12622195 1704159 50331648 209 734 1707844; 12622182 1695597 50298880 203 734 1698589
paired-final: 12537427 1761310 49807360 235 770 1763301; 12537421 1695630 49692672 204 705 1698575; 12537422 1760252 49397760 234 758 1762275; 12537416 1803247 49659904 247 808 1805789; 12537419 1768887 49840128 239 766 1773157
```

The final build passed every trial ceiling in all five samples. Median allocations decreased from 12,622,195 to 12,537,421 (0.67%). This reduction exceeds allocation spread on the unchanged build. Median CPU time increased from 1,704,159 to 1,761,310 microseconds in the paired run. Local callback p95 ranged from 720 to 763 microseconds at baseline and from 705 to 808 microseconds after the changes.

The two normalization trials identified the largest remaining cost. The installed OAuth2 parser normalizes keys in both responses. The normalized form of `displayName` is `display_name`. Changing that behavior requires a compatibility decision.

### RSS reproduction

Use the following command on macOS to capture three independent samples with process-lifetime RSS. To repeat the baseline or another strategy, replace `lib` in the first line with the alternate library directory.

```bash
python3 - lib 2500 3 <<'PY'
import json
import os
import subprocess
import sys
import tempfile

library, iterations, samples = sys.argv[1:]
command = ["bundle", "exec", "ruby", "-I", library, "-I", "lib",
           "usr/reports/siws_pressure.rb", iterations]
for _ in range(int(samples)):
    with tempfile.TemporaryFile() as output:
        child = subprocess.Popen(command, stdout=output)
        _, status, usage = os.wait4(child.pid, 0)
        child.returncode = os.waitstatus_to_exitcode(status)
        if child.returncode:
            raise SystemExit(child.returncode)
        output.seek(0)
        print(json.dumps(dict(json.load(output), peak_rss_bytes=usage.ru_maxrss)))
PY
```

### Validation commands

- `bundle exec rspec spec/omniauth/strategies/slack_openid/rack_flow_spec.rb` initially reported four failures. The mounted path appeared twice in both phases, Rack collections replaced configured values, and the numeric identifier reached the host callback.
- `POLYRUN_COVERAGE=1 RUBOCOP_CACHE_ROOT="$PWD/tmp/siws-pressure/rubocop-cache" make test` passed. RuboCop inspected 30 files, RBS validated the signatures, and all five Polyrun workers exited zero.
- `bundle exec polyrun report-coverage -i coverage/merged.json --format console` reported 49 of 49 tracked lines covered.
- `bundle exec rspec --format progress` passed with 58 examples and zero failures in each appraisal. The Ruby 3.4.10 process used `BUNDLE_GEMFILE=gemfiles/ruby.gemfile` and a temporary gem directory for rebuilt native extensions. The Ruby 4.0.2 process used `BUNDLE_GEMFILE=gemfiles/ruby40.gemfile`.
- `bundle exec ruby -Ilib usr/reports/slack_oidc_discovery.rb` passed against live Slack.
- `bundle exec ruby -Ilib usr/scripts/slack_oidc_smoke.rb --help` exited zero. The smoke fixtures covered the callback, a refresh, and a mismatched destination.
- `RBENV_VERSION=3.4.10 gem build --output tmp/siws-pressure/ruby34.gem` produced a 10,752-byte package. The workflow size command passed with a 12,288-byte ceiling and exited one with a 10,240-byte ceiling.
- `git diff --check` exited zero.

## Next

- Complete the manual smoke with a configured Slack app. Obtain a redacted Enterprise Grid capture or Slack-confirmed equivalent before deciding the organization identity contract.
- Review RFC 0002 and RFC 0003 before changing Enterprise fields, nonce behavior, or verified ID token handling.

## Source

- [Gem improvement backlog](20261201181944_gem-improvement-backlog.md)
- [Cross-language survey](../reviews/20261201182248_cross-language-siws-survey.md)
- [Slack discovery](https://slack.com/.well-known/openid-configuration)
- [Slack public keys](https://slack.com/openid/connect/keys)
- [Local pressure probe](../../usr/reports/siws_pressure.rb)
- [Enterprise workspace identity](../../rfcs/0002-enterprise-workspace-identity.md)
- [Opt-in ID token verification](../../rfcs/0003-verified-id-tokens.md)
