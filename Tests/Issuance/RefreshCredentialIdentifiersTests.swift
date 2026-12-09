/*
 * Copyright (c) 2023 European Commission
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Added for the GBO wallet; see GBO-CHANGES.md.
import Foundation
import XCTest

@testable import OpenID4VCI

/// A refresh keeps the credential identifiers of the refresh response, or
/// the current ones when the response names none (OpenID4VCI 1.0 section 8.2).
class RefreshCredentialIdentifiersTests: XCTestCase {

  private let configurationId = "eu.europa.ec.eudi.pid_mso_mdoc"

  private let config: OpenId4VCIConfig = .init(
    client: attestionClient,
    authFlowRedirectionURI: URL(string: "urn:ietf:wg:oauth:2.0:oob")!,
    authorizeIssuanceConfig: .favorScopes
  )

  private func issuer(respondingWith mock: String) async throws -> Issuer {
    let resolved = await TestsConstants.createMockCredentialOffer()
    let offer = try XCTUnwrap(resolved, "Unable to resolve credential offer")
    return try Issuer(
      authorizationServerMetadata: offer.authorizationServerMetadata,
      issuerMetadata: offer.credentialIssuerMetadata,
      config: config,
      tokenPoster: Poster(session: NetworkingMock(path: mock, extension: "json"))
    )
  }

  private func request(identifiers: [String]?) throws -> AuthorizedRequest {
    let current: AuthorizationDetailsIdentifiers? = try identifiers.map {
      [try CredentialConfigurationIdentifier(value: configurationId): try $0.map { try CredentialIdentifier(value: $0) }]
    }
    return AuthorizedRequest(
      accessToken: try IssuanceAccessToken(accessToken: "original_access_token", tokenType: .init(value: "DPoP")),
      refreshToken: try IssuanceRefreshToken(refreshToken: "refresh_token_value", expiresIn: 3600),
      credentialIdentifiers: current,
      timeStamp: Date().timeIntervalSinceReferenceDate,
      dPopNonce: nil,
      grantType: .preAuthorizationCode
    )
  }

  private func identifiers(_ request: AuthorizedRequest) -> [String: [String]]? {
    request.credentialIdentifiers.map { identifiers in
      Dictionary(uniqueKeysWithValues: identifiers.map { ($0.key.value, $0.value.map(\.value)) })
    }
  }

  // V1: the identifiers of the refresh response replace the current ones.
  func testRefreshResponseIdentifiersReplaceCurrentOnes() async throws {
    let issuer = try await issuer(respondingWith: "access_token_request_response_no_proof_auth_details")
    let current = try request(identifiers: ["previous_session_identifier"])
    let expected = [configurationId: ["eu.europa.ec.eudi.pid_mso_mdoc_1", "eu.europa.ec.eudi.pid_mso_mdoc_2"]]

    let byClient = try await issuer.refresh(client: config.client, authorizedRequest: current, dPopNonce: nil)
    XCTAssertEqual(identifiers(byClient), expected)

    let byClientId = try await issuer.refresh(clientId: config.client.id, authorizedRequest: current, dPopNonce: nil)
    XCTAssertEqual(identifiers(byClientId), expected)
  }

  // V2: a refresh response without authorization_details keeps the current identifiers.
  func testRefreshResponseWithoutAuthorizationDetailsKeepsCurrentIdentifiers() async throws {
    let issuer = try await issuer(respondingWith: "access_token_request_response")
    let current = try request(identifiers: ["current_identifier"])

    let refreshed = try await issuer.refresh(client: config.client, authorizedRequest: current, dPopNonce: nil)

    XCTAssertEqual(identifiers(refreshed), [configurationId: ["current_identifier"]])
    XCTAssertEqual(refreshed.accessToken.accessToken, "my.access.token")
  }

  // V3: a request without identifiers gets those of the refresh response.
  func testRefreshResponseIdentifiersFillMissingOnes() async throws {
    let issuer = try await issuer(respondingWith: "access_token_request_response_no_proof_auth_details")
    let current = try request(identifiers: nil)

    let refreshed = try await issuer.refresh(client: config.client, authorizedRequest: current, dPopNonce: nil)

    XCTAssertEqual(identifiers(refreshed), [configurationId: ["eu.europa.ec.eudi.pid_mso_mdoc_1", "eu.europa.ec.eudi.pid_mso_mdoc_2"]])
  }

  // V4: authorization_details without usable identifiers count as none.
  func testRefreshResponseWithoutUsableIdentifiersKeepsCurrentOnes() async throws {
    let issuer = try await issuer(respondingWith: "access_token_request_response_empty_identifiers")
    let current = try request(identifiers: ["current_identifier"])

    let refreshed = try await issuer.refresh(client: config.client, authorizedRequest: current, dPopNonce: nil)

    XCTAssertEqual(identifiers(refreshed), [configurationId: ["current_identifier"]])
  }
}
