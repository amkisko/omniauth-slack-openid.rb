# Runtime dependency floors and lockfile refresh

## Participants

- Andrei Makarov (@amkisko).

## Decisions

- Raise runtime floors: OmniAuth `>= 2.3.1`, omniauth-oauth2 `>= 1.10.1`, oauth2 `>= 2.1.0`.
- Relock all CI Gemfile.lock files to current safe registry versions for the hot path.
- Adapt authorize_params unit specs with a fixed `redirect_uri` for OmniAuth 2.2+ `full_host` behavior.
- Move Polyrun wiring to `polyrun/rspec_support` for Polyrun 3.x.

## Effects

- Security advisories on omniauth, rack, and rack-protection clear under `bundler-audit` on every lockfile.
- Product CHANGELOG carries the new runtime floors under `## 2.0.2` (folded from Unreleased because `2.0.2` was not yet published).
- Full review record: [docs/reviews/20261202110820_dependency-audit-upgrade.md](../reviews/20261202110820_dependency-audit-upgrade.md).

## Next

- Deliver `2.0.2` with `make release` after prepare checks pass on a clean worktree.

## Source

- [omniauth-slack-openid.gemspec](../../omniauth-slack-openid.gemspec)
- [CHANGELOG.md](../../CHANGELOG.md)
