# Slack sign-in reliability

## Participants

- Andrei Makarov (@amkisko).

## Decisions

- Use OmniAuth's mounted callback path for both Slack authorization and code exchange.
- Accept non-empty string request overrides for workspace and scopes. Require non-blank string workspace and user identifiers in userInfo.

## Effects

- Fix Slack sign-in when the application is mounted under a path prefix.
- Keep configured workspace and scopes when a sign-in request supplies nested parameters.
- Reject malformed provider identifiers before creating the AuthHash.

## Source

- [Engineering audit, Rack regression, and pressure measurements](../issues/20261202094257_slack-sign-in-hardening.md)
