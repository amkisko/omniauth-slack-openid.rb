# RFC 0003: Opt-in ID token verification

- Type: Standards Track
- Status: Draft
- Created: 2026-12-02
- Author: Codex

## Summary

Offer opt-in ID token verification alongside the current userInfo identity model. Bind each verified token to the sign-in attempt with a nonce and to the final userInfo response with its subject.

## Motivation

UserInfo supplies the existing workspace identity over an authenticated provider request. Hosts that also consume ID token claims need a verified issuer, audience, freshness, and session binding.

## Guide-level explanation

A proposed `verify_id_token: true` option enables the verification checks. On success, the host receives the current workspace UID and a verified claim set under `extra[:id_info]`. Existing host settings continue to use userInfo identity. PKCE remains controlled by the app setting.

## Reference-level explanation

- Generate a nonce with a cryptographically secure random source. Store it with the pending state and expiry in the initiating Rack session. Use one pending attempt per strategy, matching the current state behavior.
- Consume the pending attempt on callback and fail closed on missing, expired, or mismatched state or nonce. Treat nonce generation as the first implementation step and enable the complete option only after token verification is in place.
- Use Slack's fixed issuer and key set URL. Select by key ID and allow only the approved signing algorithm. Verify signature, issuer, audience, authorized party as applicable, expiration, issue time, and nonce using a maintained verifier. Check `at_hash` when supplied.
- Require the verified subject to match the subject in userInfo. Require valid workspace and user IDs before delivering AuthHash. The verified token cannot supply missing userInfo identifiers.
- Bound key-set fetches, cache expiry, and key-rotation refresh. Use TLS and explicit connect and read timeouts. Reject invalid claims, unavailable keys, and unverifiable tokens through normal callback failure handling.
- Exclude raw tokens, nonce, and claims from error messages. Expose claims only after the complete verification succeeds.

## Drawbacks

Verification adds crypto work and can require a network request on key cache misses. Key rotation and provider outages can fail sign-in for opted-in hosts.

## Rationale and alternatives

Compare extending `omniauth-oauth2` with a maintained JWT verifier against wrapping `omniauth_openid_connect`. The current lockfiles already include a JWT library through OAuth2. Any direct dependency decision must account for supported versions and the shipped dependency graph.

Prototype both paths against the same Rack fixtures. Check the Devise AuthHash shape, mounted callbacks, refresh credentials, state and nonce handling, key rotation, and provider drift. Measure installed graph bytes and local callback latency. Prefer the smaller maintenance surface that passes the compatibility and verification checks.

## Prior art

- [OpenID Connect Core](https://openid.net/specs/openid-connect-core-1_0.html)
- [Slack discovery](https://slack.com/.well-known/openid-configuration)
- [omniauth_openid_connect](https://github.com/omniauth/omniauth_openid_connect)
- [omniauth-slack2](https://github.com/icoretech/omniauth-slack2)

## Unresolved questions

- Which candidate preserves the existing strategy contract with the smallest implementation and dependency cost?
- What expiry and clock skew bounds follow from Slack captures and operators' sign-in latency?
- Which verified claims does the host need to retain, and how should a host configure the key cache?
