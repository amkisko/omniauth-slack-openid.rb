# omniauth-slack-openid.rb

[![Gem Version](https://badge.fury.io/rb/omniauth-slack-openid.svg)](https://badge.fury.io/rb/omniauth-slack-openid) [![Test Status](https://github.com/amkisko/omniauth-slack-openid.rb/actions/workflows/test.yml/badge.svg)](https://github.com/amkisko/omniauth-slack-openid.rb/actions/workflows/test.yml) [![codecov](https://codecov.io/gh/amkisko/omniauth-slack-openid.rb/graph/badge.svg?token=HIOT78D47F)](https://app.codecov.io/github/amkisko/omniauth-slack-openid.rb)

An OmniAuth strategy for implementing Sign-in with Slack using OpenID Connect.

[Slack's Sign in with Slack guide](https://docs.slack.dev/authentication/sign-in-with-slack/)

## Identity model

This strategy exchanges the OAuth authorization code for an access token and loads the session identity from Slack's `openid.connect.userInfo` endpoint. Slack must supply a non-blank string for both the workspace and the user ID. The AuthHash UID has the form `team_id-user_id`.

The strategy leaves `id_token` opaque and provides no ID token verification. Slack's [Node](https://github.com/slackapi/node-slack-sdk/blob/main/examples/openid-connect/app.js), [Python](https://github.com/slackapi/python-slack-sdk/blob/main/integration_tests/samples/openid_connect/sanic_example.py), and [Java](https://docs.slack.dev/tools/java-slack-sdk/guides/sign-in-with-slack/) examples decode it without verifying its signature against Slack's public keys. Applications that need ID token claims for authentication must use a verifier.

`info[:email]` is set when Slack reports `email_verified: true`. Unverified addresses stay on `extra[:data].email` and `extra[:raw_info]` for display or support flows.

## Install

Using Bundler:
```sh
bundle add omniauth-slack-openid
```

Using RubyGems:
```sh
gem install omniauth-slack-openid
```

## Supported runtimes

- CI-tested: CRuby/MRI 3.4 and 4.0.
- Best-effort (no CI matrix): JRuby, TruffleRuby, and other Ruby implementations that can install this gem's runtime dependencies and run OmniAuth/Rack.
- Not supported: Ruby older than 3.4. [Spinel](https://github.com/matz/spinel) AOT is not an OmniAuth host for this gem.

## Gemfile

```ruby
gem 'omniauth-slack-openid'
```

## Usage with Devise

Create Slack app and configure OAuth & Permissions to have the following Redirect URLs:
- `https://myapp.rails.fi:3000/user/auth/slack_openid/callback`

Load `SLACK_CLIENT_ID` and `SLACK_CLIENT_SECRET` into the application environment from your credential store.

Add the following to your `config/initializers/devise.rb`:

```ruby
  config.omniauth(
    :slack_openid,
    ENV.fetch("SLACK_CLIENT_ID"),
    ENV.fetch("SLACK_CLIENT_SECRET"),
    {
      scope: "openid email profile",
      redirect_uri: Rails.env.development? ? "https://myapp.rails.fi:3000/user/auth/slack_openid/callback" : nil
    }
  )
```

Keep OmniAuth's state checks enabled and use the registered callback URL for both authorization and token exchange. Prefer a fixed `redirect_uri` (as in the example) or set `OmniAuth.config.full_host` / `OmniAuth.config.allowed_hosts` so forged Host headers cannot shape the Slack callback URL.

### Scopes and workspaces

Request `openid` and optionally `email` and `profile`. Slack's guide uses spaces. The official SDK examples also use comma-separated scopes such as `openid,email,profile`. Request bot and other Slack API scopes in a separate OAuth flow.

Set `team: "T0123456789"` in the strategy options to suggest a workspace, including a workspace in Enterprise Grid. A `?team=T0123456789` query parameter on the sign-in POST can override the default for that request. Enforce workspace access using the workspace ID returned by Slack and your application's access policy.

### PKCE and token rotation

Set `pkce: true` only if you have enabled PKCE for the Slack app. Enabling it in Slack marks the app as a public client. Reversing that setting requires Slack support. See [Slack's PKCE guide](https://docs.slack.dev/authentication/using-pkce/).

For expiring tokens, read `expires_at` and the supplied `refresh_token` from `auth.credentials`. If your application needs access beyond sign-in, store the credentials securely, refresh through `openid.connect.token` with `grant_type=refresh_token`, and save the replacement pair together. The host application owns token rotation. See [Slack's Sign in with Slack rotation instructions](https://docs.slack.dev/authentication/sign-in-with-slack/#token-rotation). For direct API calls, [slack-ruby-client](https://github.com/slack-ruby/slack-ruby-client) offers `openid_connect_token` and `openid_connect_userInfo`.

## Generating uid

The gem provides `generate_uid`, which joins `team_id` and `user_id`. Call it with your own parameters when you need the same compound id:

```ruby
def resolve_user_session(team_id, user_id)
  uid = OmniAuth::Strategies::SlackOpenid.generate_uid(team_id, user_id)
  UserSession.find_by(uid: uid, provider: "slack-openid")
end
```

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/amkisko/omniauth-slack-openid.rb

Run `bundle exec ruby -Ilib usr/reports/slack_oidc_discovery.rb` to compare the live discovery endpoints and public key set with the strategy defaults.

Run `bundle exec ruby -Ilib usr/reports/runtime_support.rb` to print the engine and version and load the strategy. Maintainers may run the same command on JRuby or TruffleRuby when checking best-effort support.

For a manual sign-in smoke check, register a local `rails.fi` callback with Slack and load `SLACK_CLIENT_ID`, `SLACK_CLIENT_SECRET`, `SLACK_REDIRECT_URI`, and optionally `SLACK_TEAM` into your environment. Run `bundle exec ruby -Ilib usr/scripts/slack_oidc_smoke.rb`, open the printed URL, approve the request, then paste the full callback URL from the address bar into the hidden prompt. The CLI completes the callback locally and prints a redacted AuthHash summary. Add `--refresh` to rotate the smoke account's token and check that it returns the same Slack identity.

## Publishing

Maintainers cut a release from a clean worktree with:

```sh
make release
```

That path installs appraisals, runs lint and covered polyrun specs per appraisal, checks changelog notes, builds the gem under `tmp/release`, asks for confirmation, waits for RubyGems to list the package, then tags and creates the GitHub release. Use `make release-build` for a local artifact only, or `ruby usr/bin/release.rb --artifacts DIR` to finish a partial publish.

## Links

- [GitHub](https://github.com/amkisko/omniauth-slack-openid.rb)
- [GitLab](https://gitlab.com/amkisko/omniauth-slack-openid.rb)
- [RubyGems](https://rubygems.org/gems/omniauth-slack-openid)
- [Versions Atom](https://rubygems.org/gems/omniauth-slack-openid/versions.atom) (feed id `5816970036548`)
- [libraries.io](https://libraries.io/rubygems/omniauth-slack-openid)
- [Deps.dev](https://deps.dev/rubygems/omniauth-slack-openid)
- [SonarCloud](https://sonarcloud.io/project/overview?id=amkisko_omniauth-slack-openid.rb)
- [Snyk](https://snyk.io/test/github/amkisko/omniauth-slack-openid.rb)
- [Codecov](https://app.codecov.io/github/amkisko/omniauth-slack-openid.rb)
- [OpenSSF Scorecard](https://scorecard.dev/viewer/?uri=github.com/amkisko/omniauth-slack-openid.rb)

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).

## Sponsors

Sponsored by [Kisko Labs](https://www.kiskolabs.com).

<a href="https://www.kiskolabs.com">
  <img src="kisko.svg" width="200" alt="Sponsored by Kisko Labs" />
</a>
