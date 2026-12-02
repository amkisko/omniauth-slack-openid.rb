# CHANGELOG

## Unreleased

- Require OmniAuth 2.3.1 or newer (host checks for Sign-in with Slack callbacks)
- Require omniauth-oauth2 1.10.1 or newer and oauth2 2.1.0 or newer

## 2.0.2 (2026-12-02)

- Fix Sign-in with Slack when the app is mounted under a path prefix
- Keep configured workspace and scopes when a sign-in request supplies nested parameters
- Reject non-string or blank workspace and user identifiers from Slack userInfo
- Document supported runtimes: CI-tested CRuby/MRI 3.4 and 4.0; best-effort JRuby, TruffleRuby, and other implementations that can install the runtime dependencies and run OmniAuth/Rack; Ruby older than 3.4 and Spinel AOT not supported
- Document workspace selection, scope isolation, PKCE, and token rotation for Sign-in with Slack hosts

## 2.0.1 (2026-07-19)

- Omit `info[:email]` unless Slack reports `email_verified: true` (unverified email stays on `extra`)
- Document userInfo-based identity (no `id_token` JWT validation) and keep CSRF state checks enabled in examples
- Commit Ruby 4.0 appraisal lockfile; Dependabot watches `gemfiles/`
- Cover non-Hash userInfo, request `scope`, and AuthHash build from userInfo; split strategy specs by concern
- Raise Polyrun coverage floor to 100% line coverage on tracked lib files

## 2.0.0 (2026-07-19)

- BREAKING: Require Ruby 3.4 or newer
- BREAKING: Fail authentication when Slack userInfo returns an error or omits team/user ids
- BREAKING: Raise `ArgumentError` from `generate_uid` when team or user id is blank
- Pass Slack `team` (and `scope`) through authorize params for workspace-scoped sign-in

## 1.2.0 (2023-08-30)

- Switch info payload helper from `Data` to `Struct`

## 1.1.0 (2023-08-30)

- Require Ruby 2.5 or newer

## 1.0.2 (2023-08-29)

- Update gem packaging configuration

## 1.0.1 (2023-08-28)

- Update gem description

## 1.0.0 (2023-08-28)

- Initial release
