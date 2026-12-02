# Release script polyrun parity

## Participants

- Andrei Makarov (@amkisko).

## Decisions

- Bring local `make release` in line with polyrun's release path for a single-platform gem: repo-root chdir, pipefail, appraisal install, covered polyrun per appraisal, `--build-only` / `--artifacts`, SHA-checked gem artifacts, pending upload skip, and RubyGems confirmation wait before tag and GitHub release.
- Keep `RELEASE_CONFIRM_ATTEMPTS` / `RELEASE_CONFIRM_INTERVAL` as the wait knobs (defaults 12 attempts, 2 seconds).

## Effects

- `usr/bin/release.rb` gained OptionParser modes, appraisal matrix test runs, and registry confirmation before `git tag`.
- Added `usr/lib/release_artifacts.rb` for build, digest read, pending uploads, and confirmation wait.
- `usr/lib/release_version_check.rb` gained compact-index digest fallback for RubyGems lag after push.
- Makefile adds `release-build`; `make test` routes worker output like polyrun.
- Specs cover confirmation, digest conflict, confirmation wait, and `--build-only`.
- Checks: `bundle exec rubocop` on touched release files exit 0; `bundle exec rspec` release specs 24 examples, 0 failures; `ruby usr/bin/release.rb --build-only` wrote `tmp/release/omniauth-slack-openid-2.0.1.gem` with SHA; `polyrun parallel-rspec --workers 5 --merge-failures -c polyrun.yml` exit 0.

## Next

- Commit when ready. Run `make release` only after a clean release cut commit for the next version.

## Source

- `usr/bin/release.rb`
- `usr/lib/release_artifacts.rb`
- `usr/lib/release_version_check.rb`
- polyrun.rb `usr/bin/release.rb` and `usr/lib/release_artifacts.rb`
