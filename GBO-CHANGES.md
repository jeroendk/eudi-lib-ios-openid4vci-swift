# GBO wallet integration

Keeps the credential identifiers of a refresh response. `Issuer.refresh`
used to drop the `authorization_details` of the token response and keep the
identifiers of the first token. An issuer that issues new identifiers on
every refresh then refuses the next credential request, and a wallet that
lost its identifiers falls back to `credential_configuration_id`, which
OpenID4VCI 1.0 section 8.2 forbids once the token response named
identifiers.

A refresh response that names identifiers now replaces the current ones; a
response without usable identifiers keeps them.

Changed files:

- `Sources/Issuers/Issuer.swift`: both `refresh` variants pass the
  identifiers of the response on.
- `Sources/Entities/Issuance/AuthorizedRequest.swift`: `replacing` with
  credential identifiers.
- `Tests/Issuance/RefreshCredentialIdentifiersTests.swift` and
  `Sources/Resources/responses/access_token_request_response_empty_identifiers.json`:
  tests.

Upstream base: `v0.55.7` (`02e4778`). `gbo/main` contains these changes.
The fork version is `0.55.7001`.
