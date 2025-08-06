//
//  TokenResponse.swift
//  SSOConnect
//
//  Created by Daniele Niccolini on 27/06/25.
//

public struct TokenResponse: Codable, Sendable {
    let id_token: String?
    let access_token: String
    let expires_in: Int
    let refresh_token: String?
    let refresh_expires_in: Int?
}
