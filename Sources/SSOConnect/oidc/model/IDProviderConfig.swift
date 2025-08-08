//
//  IDProviderConfig.swift
//  SSOConnect
//
//  Created by Daniele Niccolini on 08/08/25.
//

import Foundation

struct IDProviderConfig: Codable, Sendable {
    let issuer: String
    let authorizationEndpoint: URL
    let tokenEndpoint: URL
    let userinfoEndpoint: URL?
    let jwksURI: URL
    let revocationEndpoint: URL?
    let responseTypesSupported: [String]?
    let scopesSupported: [String]?

    // Use CodingKeys to map JSON keys to Swift property names
    enum CodingKeys: String, CodingKey {
        case issuer
        case authorizationEndpoint = "authorization_endpoint"
        case tokenEndpoint = "token_endpoint"
        case userinfoEndpoint = "userinfo_endpoint"
        case jwksURI = "jwks_uri"
        case revocationEndpoint = "revocation_endpoint"
        case responseTypesSupported = "response_types_supported"
        case scopesSupported = "scopes_supported"
    }
}
