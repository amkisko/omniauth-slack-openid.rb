# Release script polyrun parity

## Participants

- Andrei Makarov (@amkisko).

## Decisions

- Align maintainer `make release` with polyrun's release path for this single-platform gem.

## Effects

- `make release` now installs appraisals, runs covered polyrun per appraisal gemfile, builds under `tmp/release` with SHA digests, skips matching uploads, waits for RubyGems confirmation, then tags and creates the GitHub release.
- Added `make release-build` and `ruby usr/bin/release.rb --artifacts DIR` for local artifacts and partial publish recovery.
- RubyGems checks fall back to the compact index when `versions.json` lags after push.

## Next

- Use the new path on the next version cut.

## Source

- docs/issues/20261201182100_release-script-polyrun-parity.md
- usr/bin/release.rb
- usr/lib/release_artifacts.rb
