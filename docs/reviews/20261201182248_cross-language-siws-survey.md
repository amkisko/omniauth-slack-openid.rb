# Cross-language Sign in with Slack survey

## Participants

- Andrei Makarov (@amkisko).

## Decisions

- Treat Slack official SDK samples as the baseline for "what Slack ships", not as the ceiling for Relying Party security.
- Keep this gem's userInfo + fail-closed model; align docs with the fact that Node/Python/Java samples also leave JWT unverified.
- Prefer taking `nonce`, `team`, refresh documentation, and smoke-script shape from other languages; prefer taking JWKS verify from community/certified OIDC, not from Slack sample decode.

## Effects

Surveyed Node example app, Python authorize generator + Sanic sample, Java/Kotlin Bolt SIWS docs and gist, Go and Ruby API clients, plus prior Ruby OmniAuth competitors already in the backlog issue.

Shared official shape: authorize with state (nonce optional), exchange code, decode id_token without JWKS, call userInfo, optionally refresh. Thin API clients (Go, Ruby) stop at token/userInfo methods.

This gem already exceeds samples on userInfo fail-closed and compound uid. Gaps vs languages: no nonce, no verified id_token, no sample-like smoke script, README still light on refresh/team/scope delimiter reality.

## Next

- Fold findings into docs/issues/20261201181944_gem-improvement-backlog.md (done in same session).
- Slice A README updates can cite scope delimiter and JWT sample practice.
- RFC-4 should sequence nonce before JWKS.

## Source

docs/issues/20261201181944_gem-improvement-backlog.md
https://raw.githubusercontent.com/slackapi/node-slack-sdk/main/examples/openid-connect/app.js
https://raw.githubusercontent.com/slackapi/python-slack-sdk/main/slack_sdk/oauth/authorize_url_generator/__init__.py
https://docs.slack.dev/tools/java-slack-sdk/guides/sign-in-with-slack/
https://docs.slack.dev/tools/python-slack-sdk/oauth/
