# RFC 0002: Enterprise workspace identity

- Type: Standards Track
- Status: Draft
- Created: 2026-12-02
- Author: Codex

## Summary

Preserve the workspace-based UID for Slack Enterprise Grid. Gather provider evidence for sign-ins whose userInfo response lacks a workspace ID before proposing a second identity namespace.

## Motivation

Hosts may persist `team_id-user_id` as an account key. An Enterprise Grid user can be associated with multiple workspaces. Replacing a workspace ID with an organization ID could change account matching, and the workspace selected in the request only expresses a preference.

## Guide-level explanation

A host can set `team:` or supply `?team=T...` on the sign-in POST to select a workspace. It checks access against the workspace Slack returns. A profile containing a valid team and user ID keeps the same UID and AuthHash. A response without a usable workspace ID fails sign-in under the existing contract.

## Reference-level explanation

- Use the userInfo response for workspace and user IDs. Match existing accounts by the existing compound UID.
- If evidence supports organization identities, a future revision must specify a separate namespace, opt-in configuration, and a migration that cannot link an existing workspace account implicitly.
- Verify an organization ID using the same token and subject as sign-in before considering it for identity. Establish which enrichment endpoint the SIWS token can call and what it binds.
- If typed enterprise metadata is added, verify the wire field names and types. Test compatibility for existing serialized `extra[:data]` structs and update RBS alongside any public shape.

## Drawbacks

A user whose provider returns no workspace ID cannot sign in until a compatible identity contract exists. Enrichment would add a provider call and a failure mode to the callback.

## Rationale and alternatives

A compound organization and user identifier might suit organization-scoped accounts, but it requires proof of scope and a migration. Token-backed `auth.test` is a candidate for enrichment. Verify its response and scope before relying on it. Keep ID token claims opaque unless RFC 0003 verification succeeds.

## Prior art

- The [Slack userInfo reference](https://docs.slack.dev/reference/methods/openid.connect.userInfo/) shows a workspace ID.
- The [Slack Node SDK type](https://docs.slack.dev/tools/node-slack-sdk/reference/web-api/type-aliases/OpenIDConnectUserInfoResponse/) lists optional enterprise fields. The schema alone does not establish when Slack sends them.
- [Slack auth.test](https://docs.slack.dev/reference/methods/auth.test/) documents the token identity operation.

## Unresolved questions

- Collect a Slack-confirmed or redacted SIWS capture for a user in at least two workspaces. Compare sign-ins with and without `team`, including a valid sign-in whose userInfo lacks a workspace ID if Slack can produce one.
- Record field presence, types, and equality across calls. Keep organization, workspace, user, profile, and token values out of the evidence.
- Determine whether a host needs a typed enterprise field or a distinct identity. Establish the compatibility proof before implementation.
