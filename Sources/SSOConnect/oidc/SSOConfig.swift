//
//  Config.swift
//  SSOConnect
//
//  Created by Daniele Niccolini on 27/06/25.
//

import Foundation
import UIKit

/**
Configuration object to setup an OAuth2 module
*/
open class SSOConfig {
    /**
    Applies the baseURL to the configuration.
    */
    public let providerWellKnowEndpoint: String?
   
    /**
    Applies the logout url to signout from openid service.
    */
    public let logoutURL: String?

    /**
    Applies the "callback URL" once request token issued.
    */
    public let redirectURL: String

    /**
    Applies the "authorization endpoint" to the request token.
    */
    open var authzEndpoint: String?

    /**
    Applies the "access token endpoint" to the exchange code for access token.
    */
    open var tokenEndpoint: String?

    /**
    Endpoint for request to invalidate both accessToken and refreshToken.
    */
    public var revokeTokenEndpoint: String?

    /**
     If true, fetch the user informations after sign-in.
     */
    public var fetchUserInfo: Bool = false
    
    /**
    Endpoint for OpenID Connect to get user information.
    */
    public var userInfoEndpoint: String?

    /**
    Applies the various scopes of the authorization.
    */
    open var scopes: [String]

    var scope: String {
        get {
            // Create a string to concatenate all scopes existing in the _scopes array.
            var scopeString = ""
            for scope in self.scopes {
                scopeString += scope.urlEncode()
                // If the current scope is other than the last one, then add the "+" sign to the string to separate the scopes.
                if (scope != self.scopes.last) {
                    scopeString += "+"
                }
            }
            return scopeString
        }
    }

    /**
    Applies the "client id" obtained with the client registration process.
    */
    public let clientId: String

    /**
    Applies the "client secret" obtained with the client registration process.
    */
    public let clientSecret: String?

    /**
    Applies the "audience" obtained with the client registration process.
    */
    public let audienceId: String?

    /**
    Account id is used with AccountManager to store tokens. AccountId is defined by the end-user
    and can be any String. If AccountManager is not used, this field is optional.
    */
    open var accountId: String?
    
    /**
     Custom params for authentication url
     */
    open var customParams: [String:String]?
    
    /**
     must be true if identity provider implements PKCE protocol (usually for SPA, mobile and frontend application)
     */
    open var enablePKCE: Bool = false
    
    /**
     must be true if identity provider requires the state params
     */
    open var enableStateParam: Bool = false
    
    /**
     This options = true makes ASWebAuthenticationSession to NOT share session, it means that users have
     to insert credential every time. Avaiable only for > iOS13, otherwise is ignored
     */
    open var prefersEphemeralWebBrowserSession: Bool = false

    /**
    Enum to denote what kind of webView to use.
    */
    public enum WebViewType {
        //case embeddedWebView // UIWebView deprecated, TODO with WKWebView
        case externalSafari
        case safariViewController
       // case sfAuthenticationSession // DEPRECATED
        @available(iOS 12, *)
        case asWebAuthenticationSession
    }


    /**
    Set type of webView to use during OAuth flow.
    */
    open var webView: WebViewType = WebViewType.externalSafari

    /**
    A handler to allow the webview to be pushed onto the navigation controller
    */
    open var webViewHandler: ((UIViewController) -> ()) = {
        (webView) in
        Task { @MainActor in
            // Con SceneDelegate
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let window = windowScene.windows.first {
                window.rootViewController?.present(webView, animated: true)
            }
        }
        
    }

    public init(
            clientId: String,
            clientSecret: String? = nil,
            redirectURL: String,
            scopes: [String] = [],
            providerWellKnowEndpoint: String? = nil,
            authzEndpoint: String? = nil,
            tokenEndpoint: String? = nil,
            revokeTokenEndpoint: String? = nil,
            fetchUserInfo: Bool = false,
            userInfoEndpoint: String? = nil,
            logoutURL: String? = nil,
            customParams: [String:String]? = nil,
            webView: WebViewType = WebViewType.asWebAuthenticationSession,
            usePrivateSessionIfPossible: Bool? = false,
            enableStateParam: Bool? = false,
            enablePKCE: Bool? = false,
            audienceId: String? = nil,
            accountId: String? = nil
    ) {
            
        self.providerWellKnowEndpoint = providerWellKnowEndpoint
        self.authzEndpoint = authzEndpoint
        self.redirectURL = redirectURL
        self.tokenEndpoint = tokenEndpoint
        self.revokeTokenEndpoint = revokeTokenEndpoint
        self.fetchUserInfo = fetchUserInfo
        self.userInfoEndpoint = userInfoEndpoint
        self.scopes = scopes
        self.clientId = clientId
        self.clientSecret = clientSecret
        self.audienceId = audienceId
        self.accountId = accountId
        self.webView = webView
        self.logoutURL = logoutURL
        self.customParams = customParams
        self.prefersEphemeralWebBrowserSession = usePrivateSessionIfPossible ?? false
        self.enableStateParam = enableStateParam ?? self.enableStateParam
        self.enablePKCE = enablePKCE ?? self.enablePKCE
    }
}
