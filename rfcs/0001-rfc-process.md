# RFC 0001: RFC process

- Type: Procedural
- Status: Draft
- Created: 2026-12-02
- Author: Codex

## Summary

Use numbered RFCs to review public protocol, configuration, and AuthHash contracts before changing them.

## Motivation

Host applications persist Slack UIDs and depend on callback and credential behavior. A design review needs to describe how those applications migrate and how the strategy handles failure.

## Guide-level explanation

Claim the next free number by adding `ids/NNNN` with the slug on one line. Copy `0000-template.md` to `NNNN-slug.md`, fill the applicable sections, and cite the RFC number in implementation pull requests. A bugfix that restores documented behavior can proceed with regression coverage.

## Reference-level explanation

- Use Standards Track for product contracts, Informational for analysis, Historical for a record of past design, and Procedural for project rules.
- A draft records open design questions. Use Proposed when inviting review and allow two weeks for feedback. Stable records an accepted contract.
- Retain a number after retirement. Resolve competing claims by moving the later draft to a free number.
- Before a protocol RFC becomes Stable, record acceptance criteria and an executable check or provider fixture for each new behavior. Keep versions in release notes.

## Unresolved questions

Which maintainers should review changes that affect persistent account identifiers?
