//
//  OAuth2Module.swift
//  SSOConnect
//
//  Created by Daniele Niccolini on 27/06/25.
//


import Foundation
import UIKit
import SafariServices
import AuthenticationServices



/**
The current state that this module is in.

- AuthorizationStatePendingExternalApproval: the module is waiting external approval.
- AuthorizationStateApproved: the oauth flow has been approved.
- AuthorizationStateUnknown: the oauth flow is in unknown state (e.g. user clicked cancel).
*/
enum AuthorizationState {
    case authorizationStatePendingExternalApproval
    case authorizationStateApproved
    case authorizationStateUnknown
}

/**
Parent class of any OAuth2 module implementing generic OAuth2 authorization flow.
*/
open class AsyncOAuth2Module : AyncAuthzModule, @unchecked Sendable {
    
    static let errorDomain: String = "AsyncOAuth2Module"
    
    let config: Config
    public let oauth2Session: OAuth2Session
    var state: AuthorizationState
    private var pkce: PKCEModel?
    
    @available(iOS 12, *)
    private(set) lazy var webAuthenticationSession: ASWebAuthenticationSession? = nil
    @available(iOS 13, *)
    lazy public var contextProviding: ASWebAuthenticationPresentationContextProviding? = nil
    

    /**
    Initialize an OAuth2 module.

    - Parameter config: the configuration object that setups the module.
    - Parameter session: the session that that module will be bound to.

    - Returns: the newly initialized OAuth2Module.
    */
    public required init(config: Config, session: OAuth2Session? = nil) {
        if (config.accountId == nil) {
            config.accountId = "ACCOUNT_FOR_CLIENTID_\(config.clientId)"
        }
        if (session == nil) {
            self.oauth2Session = TrustedPersistentOAuth2Session(accountId: config.accountId!)
        } else {
            self.oauth2Session = session!
        }

        self.config = config
        self.state = .authorizationStateUnknown
    }
    

    // MARK: Public API - To be overridden if necessary by OAuth2 specific adapter
    
    /**
    Gateway to provide authentication using the Authorization Code Flow with OpenID Connect.

    - Returns (String?, OpenIdClaim?): return the access token and the information claims of the user
    */
    @Sendable open func login() async throws -> (String, OpenIdClaim) {
        let access_token = try await self.requestAccess()
        let userClaim = try await self.fetchUserInfo()
        return (access_token, userClaim)
    }
    
    
    /**
    Gateway to request authorization access.

    */
    open func requestAccess() async throws -> String {
        do {
            return try await requestAccessByRefreshToken()
        } catch {
            // Fallback to full authorization flow
            do {
                self.pkce = self.config.enablePKCE ? PKCEModel() : nil
                let code = try await requestAuthorizationCode()
                let tokenResponse = try await exchangeAuthorizationCodeForAccessToken(code, verifier: self.pkce?.verifier)
                return tokenResponse.access_token
            }
        }
    }
    
    /**
     Returns the current access token if it's not expired, otherwise retrieves it using refresh token.
     Returns an error if none of the two attempts is successfully completed
     - Parameter completionHandler: callback function with access token or error
     */
    open func requestAccessByRefreshToken() async throws -> String {
        if let token = oauth2Session.accessToken, oauth2Session.tokenIsNotExpired() {
            // Already have a valid access token
            return token
        } else if oauth2Session.refreshToken != nil && oauth2Session.refreshTokenIsNotExpired() {
            // Refresh token is available and valid
            return try await refreshAccessToken()
        } else {
            // Cannot get access token using refresh token
            throw NSError(
                domain: AsyncOAuth2Module.errorDomain,
                code: 0,
                userInfo: [NSLocalizedDescriptionKey: "Can't get access token using refresh token"]
            )
        }
    }
    
        
    // async wrapper for requestAuthorizationCode(completionHandler: @Sendable @escaping (TokenResponse?, NSError?) function:
    open func requestAuthorizationCode() async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            requestAuthorizationCode { responseCode, error in
                if let code = responseCode {
                    continuation.resume(returning: code)
                } else {
                    continuation.resume(throwing: error ?? NSError(domain: AsyncOAuth2Module.errorDomain, code: -1, userInfo: error?.userInfo ?? [NSLocalizedDescriptionKey: "Authorization code request failed"]))
                }
            }
        }
    }

    /**
    Request an authorization code.

    :param: completionHandler A block object to be executed when the request operation finishes.
     - Parameter completionHandler: closure containing the code provided as param in the callback url, after the user signed in
    */
    open func requestAuthorizationCode(completionHandler: @Sendable @escaping (String?, NSError?) -> Void) {
        
        // update state to 'Pending'
        self.state = .authorizationStatePendingExternalApproval

        // calculate final url
        var params = "?scope=\(config.scope)&redirect_uri=\(config.redirectURL.urlEncode())&client_id=\(config.clientId)&response_type=code\(config.customParams ?? "")"

        if let audienceId = config.audienceId {
            params = "\(params)&audience=\(audienceId)"
        }
        
        //-- PKCE protocol implementation
        if config.enablePKCE, let pkceParams = self.pkce?.params {
            params = "\(params)&\(pkceParams)"
        }
        //--
        
        var stateParam: String? = nil
        if config.enableStateParam {
            stateParam = NSUUID().uuidString
            params = "\(params)&state=\(stateParam!)"
        }

        guard let computedUrl = calculateURL(baseURL: config.baseURL, url: config.authzEndpoint) else {
            let error = NSError(domain: AsyncOAuth2Module.errorDomain, code:0, userInfo:["NSLocalizedDescriptionKey": "Malformatted URL."])
            completionHandler(nil, error)
            return
        }

        if let url = URL(string: computedUrl.absoluteString + params) {
            switch config.webView {
            //case .embeddedWebView: // TODO with WKWebView
            case .externalSafari: // WARNING: TODO and never test with WKWebView
                Task { @MainActor in
                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                }
            case .safariViewController: // WARNING: TODO and never test with SFSafariViewController
                Task { @MainActor in
                    let safariController = SFSafariViewController(url: url)
                    config.webViewHandler(safariController)
                }
            case .asWebAuthenticationSession:
                if #available(iOS 12.0, *) {
                    self.webAuthenticationSession = ASWebAuthenticationSession(url: url, callbackURLScheme: "\(String(describing: NSURL(string: config.redirectURL)!.scheme!))", completionHandler: { completionUrl, error in
                        if let unwrappedError = error {
                            completionHandler(nil, NSError(domain: AsyncOAuth2Module.errorDomain, code: 0, userInfo: ["Error": String(describing: unwrappedError)]))
                        } else {
                            if let compUrl = completionUrl,  compUrl.absoluteString.lowercased().hasPrefix(self.config.redirectURL.lowercased()) {
                                let queryParamsDict = compUrl.getQueryParams
                                if let sp = stateParam, sp != queryParamsDict["state"] {
                                    completionHandler(nil, NSError(domain: AsyncOAuth2Module.errorDomain, code:0, userInfo:["Error": "State param callback is not equal to the state param sent"]))
                                    return
                                }
                                if let code = queryParamsDict["code"] {
                                    completionHandler(code, nil)
                                    self.state = .authorizationStateApproved
                                    return
                                }
                                // -- error
                                guard let errorName = queryParamsDict["error"] else {
                                    completionHandler(nil, NSError(domain: AsyncOAuth2Module.errorDomain, code:0, userInfo:["NSLocalizedDescriptionKey": "User cancelled authorization."]))
                                    return
                                }
                                let errorDescription = queryParamsDict["error_description"] ?? "There was an error!"
                                completionHandler(nil, NSError(domain: AsyncOAuth2Module.errorDomain, code: 1, userInfo: ["error": errorName, "errorDescription": errorDescription]))
                                
                            } else {
                                completionHandler(nil, NSError(domain: AsyncOAuth2Module.errorDomain, code: 0, userInfo: ["Error": "CallbackUrl not matching"]))
                            }
                        }
                        return
                    })
                    if #available(iOS 13.0, *) {
                        self.webAuthenticationSession?.presentationContextProvider = self.contextProviding
                        self.webAuthenticationSession?.prefersEphemeralWebBrowserSession = self.config.prefersEphemeralWebBrowserSession
                    }
                    DispatchQueue.main.async {
                        self.webAuthenticationSession?.start()
                    }                    
                }
            }
        }
    }
    
    
    /**
    Request to refresh an access token.

    */
    open func refreshAccessToken() async throws -> String {
        guard let refreshToken = oauth2Session.refreshToken else {
            throw NSError(domain: AsyncOAuth2Module.errorDomain, code: -1, userInfo: [NSLocalizedDescriptionKey: "No refresh token available."])
        }

        var paramDict: [String: String] = [
            "refresh_token": refreshToken,
            "client_id": config.clientId,
            "grant_type": "refresh_token"
        ]

        if let clientSecret = config.clientSecret {
            paramDict["client_secret"] = clientSecret
        }

        let tokenResponse: TokenResponse = try await NetClient.shared.performPostRequest(
            to: calculateURL(baseURL: config.baseURL, url: config.accessTokenEndpoint)!,
            with: paramDict,
            responseType: TokenResponse.self
        )
        
        oauth2Session.save(
            accessToken: tokenResponse.access_token,
            refreshToken: tokenResponse.refresh_token ?? refreshToken,
            accessTokenExpiration: String(tokenResponse.expires_in),
            refreshTokenExpiration: nil,
            idToken: nil
        )

        return tokenResponse.access_token
    }

    /**
     Request to exchange the code to get the user information claims, containing the access and refresh token
     - Parameter code: the authorization code provided in the callback url, after the user signed in
     - Parameter verifier: needed for code challenging if PKCE protocols is enabled
     */
    open func exchangeAuthorizationCodeForAccessToken(_ code: String, verifier: String? = nil) async throws -> TokenResponse {
        var paramDict: [String: String] = [
            "code": code,
            "client_id": config.clientId,
            "redirect_uri": config.redirectURL,
            "grant_type": "authorization_code"
        ]

        if let clientSecret = config.clientSecret {
            paramDict["client_secret"] = clientSecret
        }

        if let audience = config.audienceId {
            paramDict["audience"] = audience
        }

        if let codeVerifier = verifier {
            paramDict["code_verifier"] = codeVerifier
        }

        let tokenResponse = try await NetClient.shared.performPostRequest(
            to: calculateURL(baseURL: config.baseURL, url: config.accessTokenEndpoint)!,
            with: paramDict,
            responseType: TokenResponse.self
        )
        storeToken(tokenResponse)
        return tokenResponse
    }
    

    /**
    Request to revoke access.
    */
    open func revokeAccess() async throws  {
        // return if not yet initialized
        if (self.oauth2Session.accessToken == nil) {
            return
        }
        // return if no revoke endpoint
        guard let revokeTokenEndpoint = config.revokeTokenEndpoint else {
            return
        }

        let paramDict: [String:String] = ["token":self.oauth2Session.accessToken!]
                
        _ = try await NetClient.shared.performPostRequest(
            to: calculateURL(baseURL: config.baseURL, url: revokeTokenEndpoint)!,
            with: paramDict
        )
    }

    /**
    Returns a boolean indicating whether authorization has been granted.

    - Returns: true if authorized, false otherwise.
    */
    open func isAuthorized() -> Bool {
        return self.oauth2Session.accessToken != nil && self.oauth2Session.tokenIsNotExpired()
    }
    
    /**
    Perform logout with the specified url in config

    - Parameter completionHandler: A block object to be executed when the request operation finishes.
    */
    @MainActor public func logout(completionHandler: @escaping (AnyObject?, NSError?) -> Void){
        if let urlString = self.config.logoutURL, let url = URL(string: urlString), let id_token = self.oauth2Session.idToken, let urlTokenized = url.addParamsToNewUrl(params: ["id_token_hint" : id_token]) {
            switch config.webView {
            //case .embeddedWebView: // TODO with WKWebView
            case .externalSafari:
                UIApplication.shared.open(urlTokenized, options: [:], completionHandler: nil)
            case .safariViewController:
                let safariController = SFSafariViewController(url: urlTokenized)
                config.webViewHandler(safariController)
            case .asWebAuthenticationSession:
                if #available(iOS 12.0, *) {
                    self.webAuthenticationSession = ASWebAuthenticationSession(url: urlTokenized, callbackURLScheme: "\(String(describing: NSURL(string: config.redirectURL)!.scheme!))", completionHandler: { completionUrl, error in
                        if let unwrappedError = error {
                            completionHandler(nil, NSError(domain: "", code: 0, userInfo: ["Error": String(describing: unwrappedError)]))
                        } else {
                            completionHandler(completionUrl as AnyObject?, nil)
                        }
                    })
                    if #available(iOS 13.0, *) {
                        self.webAuthenticationSession?.presentationContextProvider = self.contextProviding
                    }
                    self.webAuthenticationSession?.start()
                }
            }
        }else {
            completionHandler(nil, NSError(domain: "", code: 0, userInfo: ["Error": "No logout url found"]))
        }
    }
    
    
    // MARK: Private method
    
    /**
    Return any authorization fields.

    :returns:  a dictionary filled with the authorization fields.
    */
    private func authorizationFields() -> [String: String] {
        guard let token = self.oauth2Session.accessToken else {
            return [:]
        }
        return ["Authorization":"Bearer \(token)"]
    }
    
    
    /**
        Retrieve the information about the user using the access token
     */
    private func fetchUserInfo() async throws -> OpenIdClaim {

        guard let userInfoEndpoint = self.config.userInfoEndpoint else {
            throw NSError(domain: AsyncOAuth2Module.errorDomain, code: 0, userInfo: ["OpenID Connect": "No UserInfo endpoint available in config"])
        }

        guard let openIDClaims = try await NetClient.shared.performGetRequest(
            to: calculateURL(baseURL: config.baseURLUserInfo, url: userInfoEndpoint)!,
            headers: authorizationFields(),
            responseType: OpenIdClaim.self
        ) else {
            throw NSError(domain: AsyncOAuth2Module.errorDomain, code: 0, userInfo: ["OpenID Connect": "Failed to retrieve user info"])
        }
        return openIDClaims
    }

    
    private func storeToken(_ token: TokenResponse) {
        self.oauth2Session.save(accessToken: token.access_token, refreshToken: token.refresh_token, accessTokenExpiration: token.expires_in.codingKey.stringValue, refreshTokenExpiration: token.refresh_expires_in?.codingKey.stringValue, idToken: token.id_token)
    }
}
