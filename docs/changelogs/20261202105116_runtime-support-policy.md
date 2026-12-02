# Runtime support policy

Intent: Record which Ruby engines this gem claims, keep the install floor at 3.4, and give maintainers a manual smoke without a CI matrix.

## Participants

- Andrei Makarov (@amkisko).

## Decisions

- Keep `required_ruby_version >= 3.4` and MRI 3.4/4.0 CI.
- Document JRuby/TruffleRuby as best-effort; document Ruby older than 3.4 and Spinel AOT as not supported.
- Set `INFO_DATA` `keyword_init: true`; add `usr/reports/runtime_support.rb`.

## Effects

- README lists CI-tested, best-effort, and not-supported runtimes.
- `CHANGELOG.md` `2.0.2` notes the runtime policy for consumers.
- Maintainer smoke exited 0 on CRuby/MRI 4.0.2, JRuby 10.1.3.0, and TruffleRuby 40.0.0 (TruffleRuby native gems needed MacOSX26 `SDKROOT` on this host).

## Source

- [Runtime support policy issue](../issues/20261202105116_runtime-support-policy.md)
