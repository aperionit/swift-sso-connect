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
- AuthorizationStateError: an error occurred during the flow.
*/
enum AuthorizationState {
    case authorizationStatePendingExternalApproval
    case authorizationStateApproved
    case authorizationStateUnknown
    case authorizationStateError
}

/**
Parent class of any OAuth2 module implementing generic OAuth2 authorization flow.
*/
open class AsyncOAuth2Module : AyncAuthzModule, @unchecked Sendable {
    
    let log: Logger?
    static let errorDomain: String = "AsyncOAuth2Module"
    
    //private(set) var configLoadTask: Task<Void, Never>?
    private lazy var configLoadTask: Task<Void, Error> = {
        Task {
            try await self.retrieveIDProviderConfig()
            self.configReady = true
        }
    }()
    private(set) var configReady = false
    
    let config: SSOConfig
    public var oauth2Session: OAuth2Session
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
    public required init(config: SSOConfig, session: OAuth2Session? = nil, enableLog: Bool = false) {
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
        self.log = enableLog ? Logger(of: AsyncOAuth2Module.self) : nil
    }
    
    private func retrieveIDProviderConfig() async {
        guard let url = URL(string: config.providerWellKnowEndpoint ?? "") else { return }

        if let idProviderConfig = try? await NetClient.shared.performGetRequest(
            to: url,
            responseType: IDProviderConfig.self,
            log: self.log
        ) {
            self.config.authzEndpoint       = self.config.authzEndpoint ?? idProviderConfig.authorizationEndpoint.absoluteString
            self.config.tokenEndpoint       = self.config.tokenEndpoint ?? idProviderConfig.tokenEndpoint.absoluteString
            self.config.userInfoEndpoint    = self.config.userInfoEndpoint ?? idProviderConfig.userinfoEndpoint?.absoluteString
            self.config.revokeTokenEndpoint = self.config.revokeTokenEndpoint ?? idProviderConfig.revocationEndpoint?.absoluteString
        }
    }
    
    private func waitUntilReady() async throws {
        try await configLoadTask.value
    }
    

    // MARK: Public API
    
    /**
        Retrieve Identity Provider configuration if SSOConfig.providerWellKnowEndpoint is set
     */
    public func fetchProviderConfig() async throws {
        try await self.waitUntilReady()
    }
    
    /**
    Gateway to provide authentication using the Authorization Code Flow with OpenID Connect.
     - if an access_token is available and not expired, return that
     - if a refresh token is available, try to get an access_token with that
     - otherwise, show openid login flow opening the ID Provider login form page
     - [optional] if the userInfo url is set, retrieve the user information claim

    - Returns (String?, OpenIdClaim?): return the access token and the information claims of the user (if the userInfo url is set)
    */
    @Sendable public func login() async throws -> (String, OpenIdClaim?) {
        try await self.waitUntilReady()
        
        let access_token = try await self.requestAccess()
        let userClaim = config.fetchUserInfo ? try await self.fetchUserInfo() : nil
        return (access_token, userClaim)
    }
    
    
    /**
     Returns the current access token if it's not expired, otherwise retrieves it using refresh token.
     Returns an error if none of the two attempts is successfully completed
     WARNING: this func can be used if you don't need the login form of the ID Provider to be shown, otherwise user the 'login' func
     
     - Returns String: access token
     */
    public func requestAccessByRefreshToken() async throws -> String {
        try await self.waitUntilReady()
        
        if let token = oauth2Session.accessToken, oauth2Session.tokenIsNotExpired() {
            // Access token is available and not expired
            return token
        } else if oauth2Session.refreshToken != nil && oauth2Session.refreshTokenIsNotExpired() {
            // Refresh token is available and not expired
            return try await refreshAccessToken()
        } else {
            // Cannot get access token using refresh token
            throw OIDCError.refreshTokenNotAvailable
        }
    }
    
    
    /**
    Returns a boolean indicating whether authorization has been granted.

    - Returns: true if authorized, false otherwise.
    */
    public func isAuthorized() -> Bool {
        return self.oauth2Session.accessToken != nil && self.oauth2Session.tokenIsNotExpired()
    }
    
    /**
     Invalidate the access token and the refresh token with the Identity Provider to ensure they can no longer be used. They are even deleted from session
     */
    public func invalidateTokens() async throws {
        try await self.waitUntilReady()
        
        if let token = oauth2Session.accessToken, oauth2Session.tokenIsNotExpired() {
            _ = try await revokeToken(token: token, type_hint: "access_token")
            self.oauth2Session.accessToken = nil
        }
        
        if let refresh_token = oauth2Session.refreshToken, oauth2Session.refreshTokenIsNotExpired() {
            _ = try await revokeToken(token: refresh_token, type_hint: "refresh_token")
            self.oauth2Session.refreshToken = nil
        }
    }
    
    /**
     Perform logout using the URL specified in the configuration; this is useful for clearing the view cache and forcing the user to re-enter their username and password
     WARNING: using asWebAuthenticationSession or Safari, this func clears all session and saved data, requiring the user to re-enter their username and password
     wherever this Identity Provider is used, even in Safari or other app.
     ==> Consider using the custom parameter "prompt=login" in the configuration to force the user to enter
     the credentials on every authentication attempt, without performing a logout

    - Parameter completionHandler: A block object to be executed when the request operation finishes.
    */
    @MainActor public func logout(completionHandler: @escaping (AnyObject?, OIDCError?) -> Void){
        if let urlString = self.config.logoutURL, let url = URL(string: urlString), let id_token = self.oauth2Session.idToken, let urlTokenized = url.addParamsToNewUrl(params: ["id_token_hint" : id_token]) {
            switch config.webView {
            //case .embeddedWebView: // TODO with WKWebView
            case .externalSafari:
                Task { @MainActor in
                    UIApplication.shared.open(urlTokenized, options: [:], completionHandler: nil)
                }
            case .safariViewController:
                Task { @MainActor in
                    let safariController = SFSafariViewController(url: urlTokenized)
                    config.webViewHandler(safariController)
                }
            case .asWebAuthenticationSession:
                if #available(iOS 12.0, *) {
                    self.webAuthenticationSession = ASWebAuthenticationSession(url: urlTokenized, callbackURLScheme: "\(String(describing: NSURL(string: config.redirectURL)!.scheme!))", completionHandler: { completionUrl, error in
                        if let unwrappedError = error {
                            if let e = unwrappedError as? ASWebAuthenticationSessionError, e.code == .canceledLogin {
                                completionHandler(nil, OIDCError.userCancelled)
                            }
                            completionHandler(nil, OIDCError.unknown(error: unwrappedError))
                        } else {
                            completionHandler(completionUrl as AnyObject?, nil)
                        }
                    })
                    if #available(iOS 13.0, *) {
                        self.webAuthenticationSession?.presentationContextProvider = self.contextProviding
                    }
                    Task { @MainActor in
                        self.webAuthenticationSession?.start()
                    }
                }
            }
        }else {
            completionHandler(nil, OIDCError.endpointNotConfigured(reason: "Logout path is required"))
        }
    }
    
    
    // MARK: Flow func
    
    /**
    Request authorization access.

     - Returns: the access token
    */
    func requestAccess() async throws -> String {
        do {
            return try await requestAccessByRefreshToken()
        } catch {
            log?.debug(error)
            // Fallback to full authorization flow
            do {
                self.pkce = self.config.enablePKCE ? PKCEModel() : nil
                let code = try await requestAuthorizationCode()
                let tokenResponse = try await exchangeAuthorizationCodeForAccessToken(code, verifier: self.pkce?.verifier)
                return tokenResponse.access_token
            }
        }
    }
    
        
    // async wrapper for requestAuthorizationCode(completionHandler: @Sendable @escaping (TokenResponse?, OIDCError?) function:
    func requestAuthorizationCode() async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            requestAuthorizationCode { responseCode, error in
                if let code = responseCode {
                    continuation.resume(returning: code)
                } else {
                    continuation.resume(throwing: error ?? OIDCError.authorizationCodeRequestFailed(reason: ""))
                }
            }
        }
    }

    /**
    Request an authorization code.
     This func prompts the user with the Identity Provider's login form, using the configured view type
    
    - Parameter completionHandler: closure containing the code provided as parameter in the callback url, after the user signed in
    */
    func requestAuthorizationCode(completionHandler: @Sendable @escaping (String?, OIDCError?) -> Void) {
        
        // update state to 'Pending'
        self.state = .authorizationStatePendingExternalApproval

        // calculate final url
        var params = "?scope=\(config.scope)&redirect_uri=\(config.redirectURL.urlEncode())&client_id=\(config.clientId)&response_type=code"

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
        
        if let cp = config.customParams {
            cp.forEach { (key, value) in
                params = "\(params)&\(key)=\(value)"
            }
        }

        guard let computedUrl = URL(string: config.authzEndpoint ?? "") else {
            completionHandler(nil, OIDCError.malformedURL(reason: "Authorization endpoint is empty or not a valid URL: \(config.authzEndpoint)"))
            return
        }

        if let url = URL(string: computedUrl.absoluteString + params) {
            switch config.webView {
            //case .embeddedWebView: // TODO with WKWebView
            case .externalSafari: // WARNING: TODO and never tested with WKWebView
                Task { @MainActor in
                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                }
            case .safariViewController: // WARNING: TODO and never tested with SFSafariViewController
                Task { @MainActor in
                    let safariController = SFSafariViewController(url: url)
                    config.webViewHandler(safariController)
                }
            case .asWebAuthenticationSession:
                if #available(iOS 12.0, *) {
                    self.webAuthenticationSession = ASWebAuthenticationSession(url: url, callbackURLScheme: "\(String(describing: NSURL(string: config.redirectURL)!.scheme!))", completionHandler: { completionUrl, error in
                        if let unwrappedError = error {
                            self.state = .authorizationStateError
                            if let e = unwrappedError as? ASWebAuthenticationSessionError, e.code == .canceledLogin {
                                completionHandler(nil, OIDCError.userCancelled)
                            }else {
                                completionHandler(nil, OIDCError.authorizationCodeRequestFailed(reason: unwrappedError.localizedDescription))
                            }
                        } else {
                            if let compUrl = completionUrl,  compUrl.absoluteString.lowercased().hasPrefix(self.config.redirectURL.lowercased()) {
                                let queryParamsDict = compUrl.getQueryParams
                                if let sp = stateParam, sp != queryParamsDict["state"] {
                                    self.state = .authorizationStateError
                                    completionHandler(nil, OIDCError.authorizationCodeRequestFailed(reason:"State param callback is not equal to the state param sent"))
                                    return
                                }
                                if let code = queryParamsDict["code"] {
                                    completionHandler(code, nil)
                                    self.state = .authorizationStatePendingExternalApproval
                                    return
                                }
                                // -- error
                                guard let errorName = queryParamsDict["error"] else {
                                    completionHandler(nil, OIDCError.userCancelled)
                                    return
                                }
                                self.state = .authorizationStateError
                                let errorDescription = queryParamsDict["error_description"] ?? "There was an error!"
                                completionHandler(nil, OIDCError.authorizationCodeRequestFailed(reason:"\(errorName) \(errorDescription)"))
                                //--
                            } else {
                                completionHandler(nil, OIDCError.authorizationCodeRequestFailed(reason: "CallbackUrl not matching"))
                            }
                        }
                    })
                    if #available(iOS 13.0, *) {
                        self.webAuthenticationSession?.presentationContextProvider = self.contextProviding
                        self.webAuthenticationSession?.prefersEphemeralWebBrowserSession = self.config.prefersEphemeralWebBrowserSession
                    }
                    Task { @MainActor in
                        self.webAuthenticationSession?.start()
                    }
                }
            }
        }
    }
    
    
    // MARK: REST API to Identity Provider
    
    /**
    Request to refresh an access token.
     
     - Returns: the access token
    */
    func refreshAccessToken() async throws -> String {
        guard let refreshToken = oauth2Session.refreshToken else {
            throw OIDCError.noRefreshToken
        }
        
        guard let computedUrl = URL(string: config.tokenEndpoint ?? "") else {
            throw OIDCError.malformedURL(reason: "Token endpoint is empty or not a valid URL: \(config.tokenEndpoint)")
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
            to: computedUrl,
            with: paramDict,
            responseType: TokenResponse.self,
            log: self.log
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
     Sends a request to exchange the authorization code for the user's access and refresh tokens
     - Parameter code: the authorization code provided in the callback url, after the user signed in
     - Parameter verifier: needed for code challenging if PKCE protocol is enabled
     */
    func exchangeAuthorizationCodeForAccessToken(_ code: String, verifier: String? = nil) async throws -> TokenResponse {
        guard let computedUrl = URL(string: config.tokenEndpoint ?? "") else {
            throw OIDCError.malformedURL(reason: "Token endpoint is empty or not a valid URL: \(config.tokenEndpoint)")
        }
        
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
            to: computedUrl,
            with: paramDict,
            responseType: TokenResponse.self,
            log: self.log
        )
        storeToken(tokenResponse)
        return tokenResponse
    }
    
    
    func revokeToken(token: String, type_hint: String) async throws  {
        // return if no revoke endpoint
        guard let revokeTokenEndpoint = config.revokeTokenEndpoint else {
            throw OIDCError.endpointNotConfigured(reason: "Revoke token path is required")
        }

        var paramDict: [String:String] = ["client_id": config.clientId,
                                          "token": token,
                                          "token_type_hint": type_hint]
            
        _ = try await NetClient.shared.performPostRequest(
            to: URL(string: revokeTokenEndpoint)!,
            with: paramDict,
            log: self.log
        )
    }

    
    /**
     Retrieves user information using the access token
     - Returns: claim containing the user informations
     */
    func fetchUserInfo() async throws -> OpenIdClaim {

        guard let userInfoEndpoint = self.config.userInfoEndpoint else {            
            throw OIDCError.endpointNotConfigured(reason: "UserInfo path is required")
        }

        let openIDClaims = try await NetClient.shared.performGetRequest(
            to: URL(string: userInfoEndpoint)!,
            headers: authorizationFields(),
            responseType: OpenIdClaim.self,
            log: self.log
        )
        return openIDClaims
    }
    
    
    // MARK: Utility method
    
    /**
    Return any authorization fields.
     
    - Returns: a dictionary filled with the authorization fields.
     
    */
    private func authorizationFields() -> [String: String] {
        guard let token = self.oauth2Session.accessToken else {
            return [:]
        }
        return ["Authorization":"Bearer \(token)"]
    }
    
    
    private func storeToken(_ token: TokenResponse) {
        self.oauth2Session.save(accessToken: token.access_token, refreshToken: token.refresh_token, accessTokenExpiration: token.expires_in.codingKey.stringValue, refreshTokenExpiration: token.refresh_expires_in?.codingKey.stringValue, idToken: token.id_token)
    }
}
