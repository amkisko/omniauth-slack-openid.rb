# Rack and rack-protection advisory cluster

## Participants

- Andrei Makarov (@amkisko).

## Dependency

- Packages: `rack` (via `omniauth` / `oauth2`), `rack-protection` (via `omniauth`)
- Locked before: rack 3.2.6, rack-protection 4.2.1
- Locked after: rack 3.2.9, rack-protection 4.2.2
- Lockfiles: `Gemfile.lock`, `gemfiles/ruby.gemfile.lock`, `gemfiles/ruby40.gemfile.lock`

## Symptom

- `bundler-audit` matched rack 3.2.6 to GHSA-2j8w-xcrc-x985, GHSA-5v64-555j-wjxm, GHSA-p8x9-v4hv-2w4g, GHSA-wvg4-6p58-3gh3 (fixed in `>= 3.2.8`).
- Matched rack-protection 4.2.1 to GHSA-pf75-2v58-7mxg, GHSA-r29j-38x9-qr26, GHSA-vvhm-j6m8-64cw (fixed in `>= 4.2.2`).

## Evidence

- Scanner output on all three lockfiles before the bump; clean after `bundle update`.
- This gem does not declare rack or rack-protection directly; they arrive through OmniAuth on the auth middleware boundary.

## Suggested fix

- Upgrade (done): relock through the OmniAuth / oauth2 parents so CI and developer graphs install patched rack lines.

## Trigger

- bundler-audit scanner match during the 2026-12-02 dependency audit.

## Assessment target

- This repository's test and maintainer graphs (lockfiles). Published gem does not pin rack; consumer apps resolve their own rack.

## Advisory

- rack: GHSA-2j8w-xcrc-x985, GHSA-5v64-555j-wjxm, GHSA-p8x9-v4hv-2w4g, GHSA-wvg4-6p58-3gh3
- rack-protection: GHSA-pf75-2v58-7mxg, GHSA-r29j-38x9-qr26, GHSA-vvhm-j6m8-64cw

## Status

- fixed for this repository's lockfiles
- consumer apps: still need their own lockfiles on patched rack; this gem's OmniAuth floor pulls a stack that prefers current omniauth → rack-protection constraints but does not force rack `>= 3.2.8` in the gemspec

## Applicability

- Multipart DoS and Static header_rules: primarily full Rack apps; this library gem's specs mount OmniAuth strategies but do not ship a production Rack server.
- HostAuthorization / CookieTossing / Referer CSRF helpers in rack-protection: relevant when OmniAuth's authenticity stack uses rack-protection in consumer apps.
- Treat CI graphs as affected until bumped; treat published gem execute path as upgraded for the OmniAuth parent, with rack still consumer-resolved.

## Priority

- Highest scanner criticality in the set: High (multipart memory exhaustion; CookieTossing session drop). Fix available and applied locally at low cost.

## Disposition

- upgrade (complete for lockfiles)

## Next

- No further local lockfile work. Consumer hosts should run their own `bundler-audit` after upgrading this gem.

## Source

- https://github.com/rack/rack/security/advisories/GHSA-5v64-555j-wjxm
- https://github.com/sinatra/sinatra/security/advisories/GHSA-pf75-2v58-7mxg
- [docs/reviews/20261202110820_dependency-audit-upgrade.md](../reviews/20261202110820_dependency-audit-upgrade.md)
