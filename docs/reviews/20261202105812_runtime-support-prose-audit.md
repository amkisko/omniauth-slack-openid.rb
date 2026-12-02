# Runtime support prose and claims audit

Scope: README Supported runtimes, CHANGELOG Unreleased, `docs/issues/20261202105116_runtime-support-policy.md`, `docs/changelogs/20261202105116_runtime-support-policy.md`.

## Participants

- Andrei Makarov (@amkisko).

## Decisions

- Run claims and writing-prose checks on the runtime-support texts. Prefer correcting claims, removing home-directory and machine-absolute paths, and keeping product CHANGELOG on consumer-visible outcomes.
- Leave Spinel out of scope wording as AOT / not an OmniAuth host.

## Effects

Contrary pass first, then constructive ledger. Publication-blocking and material fixes applied in two passes.

Publication-blocking:

1. Issue Effects named `~/.rbenv/...` and `/Library/Developer/...` paths. Outcome: unsupported under docs-conventions (no home-directory or machine-specific paths in `docs/`). Action: rewrote to "local rbenv versions tree" and "Command Line Tools MacOSX26.sdk".
2. Product CHANGELOG listed maintainer `usr/reports/runtime_support.rb` and internal Struct `keyword_init`. Outcome: partially supported as engineering fact, wrong audience for `CHANGELOG.md`. Action: left those in the engineering changelog and issue; Unreleased keeps the runtime policy only.

Material qualifications:

3. "Dependency-chain minimum (~3.2)" without locked versions. Outcome: partially supported. Action: froze `faraday` 2.14.3 (`>= 3.0`) and `multi_xml` 0.9.1 (`>= 3.2`) from this checkout's resolved gems.
4. Soft rationale "stays clear across implementations". Outcome: unsupported as checkable claim. Action: "matches the call sites".
5. Changelog used HTML `&lt;`. Outcome: fails plain-prose preference. Action: "Ruby older than 3.4".
6. README packed Spinel into the same "Not supported" clause as old Ruby. Outcome: partially supported (Spinel is not a Ruby version floor). Action: separate sentence that Spinel AOT is not an OmniAuth host.

Accepted / supported after check:

7. CI-tested MRI 3.4 and 4.0. Source: `.github/workflows/test.yml`. Outcome: supported.
8. Smoke exit 0 and engine/version strings for MRI, JRuby, TruffleRuby. Source: session commands recorded in the issue Effects. Outcome: supported.
9. Spinel is a Ruby AOT compiler. Source: https://github.com/matz/spinel. Outcome: supported.
10. Host `tapi` / `arm64e.x1` linker failures are SDK/CLT mismatches, not gem defects. Outcome: supported as session observation; no `docs/dependencies/` note.

Second pass: split the long floor decision, align CHANGELOG best-effort wording with README.

## Next

- No further prose fixes pending for this scope.

## Source

- docs/issues/20261202105116_runtime-support-policy.md
- docs/changelogs/20261202105116_runtime-support-policy.md
- README.md
- CHANGELOG.md
- .github/workflows/test.yml
- https://github.com/matz/spinel
