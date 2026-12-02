# Gem improvement backlog (Slack OIDC, forks, competitors)

## Participants

- Andrei Makarov (@amkisko).

## Decisions

- Keep the product identity model: AuthHash from access token + `openid.connect.userInfo`, fail closed on bad userInfo, `uid` = `team_id-user_id`, `info[:email]` only when `email_verified` is true, CSRF `state` on, `script_name` in `callback_url`.
- Do not merge rootlyhq strategy code. Treat that fork as a problem signal (Enterprise / Grid + `team`), not as a patch source.
- Do not invert `generate_uid`, do not decode `id_token` without JWKS verification, do not reintroduce `user_scope` / `team_domain` authorize options, do not document `provider_ignores_state` for development.
- Raise OIDC hardness (nonce, JWKS-verified `id_token`, optional PKCE) only through an RFC and opt-in defaults that keep today's AuthHash contract for existing hosts.
- Prefer staying on `omniauth-oauth2` unless an RFC shows wrapping `omniauth_openid_connect` is smaller and safer than adding nonce/JWKS here.
- Document Grid/Enterprise `team` request param and SIWS scope isolation in README without a gem cut if that is the only change.
- Treat Slack first-party samples (Node/Python/Java) as proof that unverified JWT decode is common practice, not as a reason to ship it; if this gem exposes `id_token` claims, require JWKS verify or keep opaque.
- Take `nonce`, `team`, refresh docs, and sample-shaped smoke scripts from other languages; do not weaken fail-closed userInfo or compound `uid` to match thinner SDKs.

## Effects

Fact-check of the fork and competitor notes (observed this session):

- GitHub lists two forks of `amkisko/omniauth-slack-openid.rb`: `rootlyhq/omniauth-slack-openid.rb` (created 2024-01-05, last push 2026-11-11) and `kwent/omniauth-slack-openid.rb` (created and pushed 2026-10-02). Only rootly carries divergent strategy code.
- `kwent` authored rootly PR #1 the same day the `kwent` fork appeared. That fork is a PR workspace mirror, not an independent strategy line.
- Rootly `lib/omniauth/strategies/slack_openid.rb` (fetched raw from `main`) still has: `generate_uid` as `user_id-team_id`; `info` email without `email_verified`; `callback_url` without `script_name`; `AUTH_OPTIONS` including `user_scope` and `team_domain`; `JWT.decode(..., nil, false)` fallback gated by `data[:team_id]` (symbol key, ActiveSupport-shaped) while Slack returns string claim keys. No `jwt` require/gemspec in that file path. Confirmed: do not copy.
- Rootly PR #1 (merged 2026-10-02) states Enterprise Grid org OAuth can HTTP 500 when `team` is empty on `.enterprise.slack.com/oauth`, and that forwarding `?team=T...` fixes the authorize hop. Upstream already forwards `team` (and `scope`) since 2.0.0. Remaining gap is documentation and Enterprise identity when workspace `team_id` is absent or ambiguous.
- Official SIWS userInfo docs always show `https://slack.com/team_id`. Live OIDC discovery endpoints match this gem (`authorize`, `token`, `userInfo`, `jwks_uri`). Node Slack SDK `OpenIDConnectUserInfoResponse` types mark `team_id` and `enterprise_id` / `enterprise_name` / `enterprise_domain` as optional. docs.slack.dev SIWS prose does not document enterprise claims; org lookup via `auth.test` / `users.info` is the documented path. Verdict: "userInfo omits team_id on Enterprise" is plausible but unverified here; "enterprise_* may appear in schema" is supported by SDK types; durable org id still needs a verified enrichment design, not rootly's unverified JWT read.
- `icoretech/omniauth-slack2` (strategy source read this session): default `pkce: true`, auto `nonce`, JWKS RS256 `id_token` verify with `skip_jwt`, richer `info`, puts verified `id_info` in `extra`. Gaps vs this gem: `uid` is `sub` only (no team compound); no fail-closed on userInfo `ok` / missing team/user ids; PKCE default is risky for confidential web apps because Slack PKCE is a one-way public-client app setting.
- `spinel-coop/omniauth-sign-in-with-slack` (sunchaserio redirect): thin `omniauth_openid_connect` wrapper with discovery, `issuer`, `allow_authorize_params: %w[team]`, `script_name` in redirect. Shows an alternate architecture, not a drop-in AuthHash match for this gem's `extra.data` / `generate_uid` contract.
- Live discovery this session (via docs fetch of well-known): `response_modes_supported: ["query"]` while some SIWS doc examples still show `form_post`. `grant_types_supported` lists only `authorization_code` while `openid.connect.token` also accepts `refresh_token`. Token method documents `code_verifier` (PKCE). SIWS guide documents `nonce` and token rotation.

Prior deferred item from `docs/issues/20261103172000_engineering-prose-release-audit.md` remains open: optional verified `id_token`.

Cross-language SIWS implementations (observed this session):

- Pattern across Slack official SDKs: expose `openid.connect.token` / `openid.connect.userInfo` API helpers; leave the Relying Party (authorize URL, state, nonce, JWT verify) to the app or a certified OIDC library. Slack's SIWS guide still recommends OpenID certified packages for boilerplate.
- Node (`slackapi/node-slack-sdk` `examples/openid-connect/app.js`): custom state store with expiry; authorize URL includes `response_type=code`, `state`, `nonce` (demo hardcodes nonce); scopes string `openid,email,profile` (commas); `jwt.decode` without signature verify; demonstrates `grant_type=refresh_token` when `refresh_token` present; then `openid.connect.userInfo`. Bolt JS has no built-in SIWS (issues #1063 / #1932); same example is the official pointer.
- Python (`slack_sdk.oauth.OpenIDConnectAuthorizeUrlGenerator`): builds authorize URL with `response_type=code`, optional `nonce` and `team`, scopes joined with commas; docs say `OAuthStateStore` can also manage nonce. Sanic sample: state consume, `openid_connect_token`, `jwt.decode(..., verify_signature=False)`, then `openid_connect_userInfo`. No JWKS in the official sample.
- Java / Kotlin Bolt (`asOpenIDConnectApp(true)`): install path sends `state` and optional `nonce`; success callback receives token response; official docs decode `id_token` with Auth0 `JWT.decode` (no verify); pull `https://slack.com/team_id` from claims for API client wiring; show refresh via `openidConnectToken` + `grant_type=refresh_token`; then userInfo. Same shape in seratch Kotlin gist.
- Go (`slack-go/slack`): `GetOpenIDConnectToken` and later `GetOpenIDConnectUserInfo` API wrappers only; no authorize-URL helper and no JWT verify in the SDK layer (PR #1242 / changelog).
- Ruby (`slack-ruby-client`): same thin API surface (`openid_connect_token`, `openid_connect_userInfo`) including `code_verifier` / `refresh_token` args. This OmniAuth gem sits above that layer as the Rack/Devise RP.
- Scope delimiter reality: Slack SIWS prose uses spaces; official Node/Python/Java samples and env examples often use commas. Both appear accepted by Slack authorize. Document both; do not treat commas in our README as a bug by themselves.
- JWT reality: Slack's own samples decode without JWKS. Verified JWT is a community / certified-OIDC upgrade (omniauth-slack2, omniauth_openid_connect), not what Slack ships in first-party examples. Our README identity model matches official sample practice; raising verify is still valuable as opt-in.
- Take from other languages: first-class `nonce` on authorize (Python generator, Java install path, Node example); `team` on authorize (Python); refresh-token demo in docs (Node/Java); expire state stores (Node/Python). Do not take unverified JWT-as-identity from those samples; do not take comma-only scopes as a hard requirement.
- Fix/update relative to this gem: we already fail closed on userInfo harder than most official samples; we lack nonce and verified id_token; we lack maintainer smoke that mirrors Node/Python sample apps; we should document refresh as host-owned like the Java rotation example.

Review note: docs/reviews/20261201182248_cross-language-siws-survey.md

## Next

Ranked backlog. Status tags: open, done, drafted, deferred, done-upstream, reject.

P0 docs (no behavior change)

1. done - README: point to `https://docs.slack.dev/authentication/sign-in-with-slack`; note scopes may be space- or comma-separated (Slack prose vs official SDK samples); document Grid/Enterprise `?team=T...` (and option `team:`); document SIWS vs bot scope conflict; document PKCE and token refresh as host/app settings; point hosts that need raw API calls at `slack-ruby-client` `openid_connect_*`.
2. done - README: keep identity-model warning; add that Slack's own Node/Python/Java samples also decode `id_token` without JWKS, while this gem treats userInfo as session identity; compound `uid` stays `team_id-user_id`.

P1 research / contract (RFC before code)

3. drafted - Enterprise identity RFC: when userInfo lacks `https://slack.com/team_id`, what happens to `uid` and `extra`? Candidates: fail closed (today); accept `enterprise_id` + `user_id` compound; optional `auth.test` enrichment for `enterprise_id` while keeping workspace team when present; never unverified JWT fill. Capture multi-workspace Grid ambiguity (which team_id SIWS binds). Need a real Grid capture or Slack-confirmed sample before shipping.
4. drafted - OIDC hardening RFC: send and bind `nonce` (Python/Java/Node all surface it); optional JWKS-verified `id_token` into `extra[:id_info]` beyond Slack sample practice; default verify-on or opt-in; `skip_jwt` only as explicit escape. Keep fail-closed userInfo and compound uid. Prior art: omniauth-slack2 and certified OIDC libs, not Slack sample decode.
5. drafted - Architecture RFC fork: stay on `omniauth-oauth2` + small OIDC additions vs wrap `omniauth_openid_connect` (matches Slack's "use a certified OIDC package" guidance). Decision criteria: dependency weight, OmniAuth/Devise AuthHash stability, testability, discovery drift handling.
6. deferred - PKCE: document host can set `pkce: true` (inherited from omniauth-oauth2) only when the Slack app enables PKCE. Do not default PKCE on for this gem (Slack marks public client; one-way). Reject copying slack2's default-true for a Devise/server gem.

P2 product hardening (after RFC or docs-only where noted)

7. done - Discovery contract report under `usr/reports/`: fetch `/.well-known/openid-configuration` and JWKS; assert endpoints match `client_options`; fail CI or maintainer check on drift. Read-only.
8. done - Maintainer smoke under `usr/scripts/` modeled on Node/Python samples: print authorize URL with state/nonce/team; local callback; token exchange; optional refresh demo; userInfo; redacted AuthHash. Secrets from store/env file, never argv. Human completes consent.
9. open - Map optional enterprise claims into `extra[:data]` when present (`enterprise_id`, `enterprise_name`, `enterprise_domain`) without changing `uid` until RFC-3 decides. Add `date_email_verified` if hosts need it. Keep unverified email off `info`.
10. open - Consider richer non-breaking `info` keys already common elsewhere (`first_name`/`last_name`/`locale`/`email_verified`) only if Devise/OmniAuth consumers benefit; otherwise leave on `extra[:data]`.
11. done - Document credentials under token rotation: omniauth-oauth2 surfaces `refresh_token` / `expires_at` when the token expires; host refreshes via `openid.connect.token` like Node/Java samples. No gem refresh helper unless a consumer asks.
12. done - Spec guard: request authorize params must not mutate shared strategy options (already covered for `team`/`scope`; keep when adding `nonce`). Optional: expire/consume semantics for nonce session key like Python state store guidance.

P3 quality / ops

13. done - Add a focused Rack/request integration example or spec that walks authorize redirect query shape (response_type, scope, state, team, redirect_uri, future nonce) without live Slack.
14. done - Keep RBS in sync when INFO_DATA or options grow; validate in CI (already used).
15. open - Watch Slack changelog for PKCE / SIWS / discovery changes; record dependency-style notes under `docs/dependencies/` only when a real break appears.
16. reject - Compatibility aliases for inverted uid, state-off README, legacy `identity.*`, or OAuth v2 `user_scope` on this strategy.
17. reject - Copying Slack sample `jwt.decode` / `JWT.decode` without verify as an "official" identity path; if `id_token` is exposed, verify or keep it opaque.

Suggested first slices

- Slice A: P0 README only (docs PR), including cross-language scope/JWT notes.
- Slice B: P2 discovery report script + CI hook.
- Slice C: RFC-3 Enterprise identity (research + capture), then RFC-4 OIDC hardening (nonce first, JWKS second).

## Implementation status (2026-12-02)

- The README covers workspace selection, scope isolation, token rotation, PKCE, and the userInfo identity model. The scheduled discovery workflow checks Slack's public endpoints and keys. The interactive smoke script exchanges the code and can exercise refresh using a configured Slack app.
- A Rack regression spec covers the mounted callback, request option isolation, one userInfo call, and refusal of malformed identifiers. The [engineering audit and measurements](20261202094257_slack-sign-in-hardening.md) record the fixes and ten pressure trials.
- [RFC 0002](../../rfcs/0002-enterprise-workspace-identity.md) records the Enterprise Grid evidence needed before changing identity or typed fields. [RFC 0003](../../rfcs/0003-verified-id-tokens.md) drafts nonce binding, JWKS verification, and the architecture comparison. PKCE remains host-controlled. Optional profile fields remain available in raw userInfo when returned.
- Live smoke consent and Enterprise Grid evidence remain open. Track provider changes via the [Slack changelog](https://docs.slack.dev/changelog/) when reviewing discovery failures.

## Source

- https://docs.slack.dev/authentication/sign-in-with-slack
- https://docs.slack.dev/reference/methods/openid.connect.token
- https://docs.slack.dev/reference/methods/openid.connect.userInfo
- https://docs.slack.dev/authentication/using-pkce/
- https://docs.slack.dev/authentication/using-token-rotation/
- https://docs.slack.dev/enterprise/developing-for-enterprise-orgs/
- https://slack.com/.well-known/openid-configuration
- https://docs.slack.dev/tools/node-slack-sdk/reference/web-api/type-aliases/OpenIDConnectUserInfoResponse
- https://docs.slack.dev/tools/java-slack-sdk/guides/sign-in-with-slack/
- https://docs.slack.dev/tools/python-slack-sdk/oauth/
- https://raw.githubusercontent.com/slackapi/node-slack-sdk/main/examples/openid-connect/app.js
- https://raw.githubusercontent.com/slackapi/python-slack-sdk/main/slack_sdk/oauth/authorize_url_generator/__init__.py
- https://github.com/slackapi/python-slack-sdk/blob/main/integration_tests/samples/openid_connect/sanic_example.py
- https://gist.github.com/seratch/1bcbddca9a78c778b60da88ca43c0c32
- https://github.com/slackapi/bolt-js/issues/1063
- https://github.com/slackapi/bolt-js/issues/1932
- https://github.com/slack-go/slack/pull/1242
- https://www.rubydoc.info/gems/slack-ruby-client/Slack/Web/Api/Endpoints/OpenidConnect
- https://github.com/rootlyhq/omniauth-slack-openid.rb
- https://github.com/rootlyhq/omniauth-slack-openid.rb/pull/1
- https://raw.githubusercontent.com/rootlyhq/omniauth-slack-openid.rb/main/lib/omniauth/strategies/slack_openid.rb
- https://github.com/kwent/omniauth-slack-openid.rb
- https://github.com/icoretech/omniauth-slack2
- https://raw.githubusercontent.com/icoretech/omniauth-slack2/master/lib/omniauth/strategies/slack2.rb
- https://github.com/spinel-coop/omniauth-sign-in-with-slack
- https://raw.githubusercontent.com/spinel-coop/omniauth-sign-in-with-slack/main/lib/omniauth/strategies/slack.rb
- docs/issues/20261103172000_engineering-prose-release-audit.md
- docs/reviews/20261201182248_cross-language-siws-survey.md
- lib/omniauth/strategies/slack_openid.rb
- README.md
