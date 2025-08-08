//
//  AuthzModule.swift
//  SSOConnect
//
//  Created by Daniele Niccolini on 27/06/25.
//


import Foundation

/**
The protocol that authorization modules must adhere to.
*/
protocol AyncAuthzModule {

    /**
    Gateway to request authorization access.
    
    :param: completionHandler A block object to be executed when the request operation finishes.
    */
    func requestAccess() async throws -> String

    /**
    Request an authorization code.
    
    :param: completionHandler A block object to be executed when the request operation finishes.
    */
    func requestAuthorizationCode() async throws -> String
    
    /**
    Request to refresh an access token.
    
    :param: completionHandler A block object to be executed when the request operation finishes.
    */
    func refreshAccessToken() async throws -> String
    
    /**
    Request to revoke access.
    
    :param: completionHandler A block object to be executed when the request operation finishes.
    */
    func revokeToken(token: String, type_hint: String) async throws
            
    /**
    Returns a boolean indicating whether authorization has been granted.
    
    :returns: true if authorized, false otherwise.
    */
    func isAuthorized() -> Bool
    
    
    /**
     2.0: verifier added for PKCE protocol compatibility
    Exchange an authorization code for an access token.
    
    :param: completionHandler A block object to be executed when the request operation finishes.
    */
    func exchangeAuthorizationCodeForAccessToken(_ code: String, verifier: String?) async throws -> TokenResponse
}
