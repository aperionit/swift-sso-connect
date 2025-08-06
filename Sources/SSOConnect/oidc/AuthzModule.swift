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
public protocol AuthzModule {

    /**
    Gateway to request authorization access.
    
    :param: completionHandler A block object to be executed when the request operation finishes.
    */
    func requestAccess(completionHandler: @escaping (AnyObject?, NSError?) -> Void)

    /**
    Request an authorization code.
    
    :param: completionHandler A block object to be executed when the request operation finishes.
    */
    func requestAuthorizationCode(completionHandler: @escaping (AnyObject?, NSError?) -> Void)

    /**
    Exchange an authorization code for an access token.
    
    :param: completionHandler A block object to be executed when the request operation finishes.
    */
    func exchangeAuthorizationCodeForAccessToken(code: String, completionHandler: @escaping (AnyObject?, NSError?) -> Void)
    
    /**
    Request to refresh an access token.
    
    :param: completionHandler A block object to be executed when the request operation finishes.
    */
    func refreshAccessToken(completionHandler: @escaping (AnyObject?, NSError?) -> Void)
    
    /**
    Request to revoke access.
    
    :param: completionHandler A block object to be executed when the request operation finishes.
    */
    func revokeAccess(completionHandler: @escaping (AnyObject?, NSError?) -> Void)
    
    /**
    Return any authorization fields.
    
   :returns:  a dictionary filled with the authorization fields.
    */
    func authorizationFields() -> [String: String]?
    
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
    func exchangeAuthorizationCodeForAccessToken(code: String, verifier: String?, completionHandler: @escaping (AnyObject?, NSError?) -> Void)
}
