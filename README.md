# swift-sso-connect

[![SPM compatible](https://img.shields.io/badge/SPM-compatible-blue.svg)](https://swift.org/package-manager/)
[![Platform](https://img.shields.io/badge/platform-iOS%2016%2B-lightgrey.svg)]()
[![License](https://img.shields.io/badge/license-MIT-blue.svg)]()

`swift-sso-connect` is a Swift framework that implements the [OpenID Connect](https://openid.net/connect/) protocol in a clean, idiomatic way for iOS applications. It is designed to integrate easily into iOS projects via Swift Package Manager (SPM).

---

## 🚀 Features

- 🔐 Secure authentication using OpenID Connect
- 📦 Native integration with Swift Package Manager
- 🧪 Tested with Xcode 16.1
- 📱 Supports iOS 16 and later

---

## 📦 Installation

### Swift Package Manager

Add the package to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/your-username/swift-sso-connect.git", from: "1.0.0")
]
```

## 📖 Sample usage

### Configure with your Oidc parameters

Implement your service class by instantiating the following three objects: **SSOConfig**, **TrustedPersistentOAuth2Session** or
**UntrustedMemoryOAuth2Session** and **AsyncOAuth2Module**. You can make *session* and *authModule* as fields class.
You can specify only the well-known endpoint of the Identity Provider, and SSConnect will automatically retrieve the necessary configuration:

```swift
let configuration = SSOConfig(clientId: "<your_client_id>",                       
                       redirectURL: "<your_redirect_url>", // for example, <your_app_schema>://<callback_path>
                       scopes: ["openid", "profile", "email", "offline_access"], // it depends on your requirements
                       providerWellKnowEndpoint: "https://<identity_provider_domain>/../.well-known/openid-configuration",  
                       fetchUserInfo: true,                         // default: false. Set to true if you need to fetch the user informations. Default: false
                       webView: .asWebAuthenticationSession,  
                       enableStateParam: true,                     
                       enablePKCE: true
                )
```
If you prefer not to use the well-known endpoint, you can manually configure all the required endpoints:
```swift
let configuration = SSOConfig(clientId: "<your_client_id>",                       
                       redirectURL: "<your_redirect_url>", // for example, <your_app_schema>://<callback_path>
                       scopes: ["openid", "profile", "email", "offline_access"], // it depends on your requirements
                       authzEndpoint: "<provider_authorization_endpoint>",
                       tokenEndpoint: "<provider_token_endpoint>",      
                       revokeTokenEndpoint: "<provider_revoke_endpoint>",   // optional: it is required to use "invalidateTokens" func
                       fetchUserInfo: true,                                 // optional: true if you need to fetch the user informations. Default: false
                       userInfoEndpoint: "<provider_userInfo_endpoint>",    // optional: it is required to get the user informations, such as "email, sub, name, surname, ecc.."
                       webView: .asWebAuthenticationSession,                       
                       enableStateParam: true,
                       enablePKCE: true
                )
```
Next, you can configure the session type by choosing between a persistent session (used by default) and an in-memory session:

```swift
// persistent
let session = TrustedPersistentOAuth2Session(accountId: "<session_identifier>")

// in-memory 
let session = UntrustedMemoryOAuth2Session(accountId: "<session_identifier>") 
```
Finally, instantiate the main class that performs the OIDC Connect flow:

```swift
let authModule = AsyncOAuth2Module(config: configuration, session: session)
```

### Sign-in to the Identity Provider configured
Now you can use authModule to login when the user tap a button or automatically when your view is loaded. Check out this 
sample function:

```swift
func oidcSignin() async throws -> (token: String?, username: String?) {
    self.authModule.contextProviding = self  // your class must implement ASWebAuthenticationPresentationContextProviding
                                             // protocol to use .asWebAuthenticationSession view
    do {
        let (token, claim) = try await authModule.login()
        return (token, claim?.email)
    }catch {
        // handle user closed the view without signin in or press cancel to the native popup of requesting sign in 
        if let e = error as? OIDCError, e == .userCancelled {            
            return (nil, nil)
        }
        throw error
    }
}
```
*authModule.login()* function performs the OIDC flow to authenticate the user, as following:
- If a valid access_token is available, return it
- Otherwise, if a refresh_token is available, use it to obtain a new access_token
- If neither of the above applies, initiate the OIDC flow by presenting the Identity Provider's login form to the user
- If a userInfoEndpoint is configured, request the user's claims from it 

### Sign-out 

Usually, to invalidate the user session, you can revoke the tokens and delete them from session, using this function:

```swift
do {
    try await self.authModule.invalidateTokens()                
}catch {
    print("Error revoking access token: \(error)")
}    
```
Using asWebAuthenticationSession means that the user session cache is shared with Safari, and cannot be deleted.
SSOConnect makes available a *logout* function, that opens the logout url of the provider that you eventually have 
configured in SSOConfig object: 
```swift
self.authModule.logout { (result, error) in
    // callback, manually clear tokens
}   
```
**WARNING**: this func clears all shared session and saved data, requiring the user to re-enter their username and password 
wherever this Identity Provider is used, even in Safari or other apps.  
There are two options to force the user to enter the credentials on every authentication attempt: 
- Set the custom parameter **"prompt=login"** in SSOConfig, if the Identity Provider handle it
- Set the **usePrivateSessionIfPossible** = true in SSOConfig: using .asWebAuthenticationSession it creates an app private not shared session

## Configurations properties table
The table below outlines the configurable properties along with their descriptions.  
Mandatory column note:
- X indicates that the field must be specified
- X (<default_value>) indicate the field is mandatory and has a default value
- \* indicates that you must specify either the well-known URL, or explicitly define both the authorization and token endpoints
- Empty indicates an optional field 

| Name                        | Mandatory  | Description                                                                                                                                      |
|:----------------------------|:----------:|:-------------------------------------------------------------------------------------------------------------------------------------------------|
| clientId                    |     X      | ID of the client you register with the Identity Provider                                                                                         |
| clientSecret                |            | Client secret key: typically not required for mobile app                                                                                         |
| redirectURL                 |     X      | Redirect URL of your app, as specified during client registration                                                                                |
| scopes                      |     X      | scopes are used during the authorization request to specify what access your app is asking for                                                   |
| providerWellKnowEndpoint    |     *      | Identity provider configuration endpoint, usually *https://<identity_provider_domain>/../.well-known/openid-configuration*                       |
| authzEndpoint               |     *      | Authorization endpoint url, e.g.: *https://<identity_provider_domain>/oauth2/v1/authorize*                                                       |
| tokenEndpoint               |     *      | Token endpoint url, e.g.: *https://<identity_provider_domain>/oauth2/v1/token*                                                                   |                                                                                                                       
| revokeTokenEndpoint         |            | Revoke endpoint url, e.g.: *https://<identity_provider_domain>/oauth2/v1/revoke*                                                                 |
| fetchUserInfo               | X (false)  | If true, fetch user information after sign-in using **userInfoEndpoint**                                                                         |
| userInfoEndpoint            |            | UserInfo endpoint url, e.g.: *https://<identity_provider_domain>/oauth2/v1/userinfo*                                                             |
| logoutURL                   |            | Identity Provider endpoint url for a full-logout from all session of the user                                                                    |
| customParams                |            | Optional parameters that can be included during the user credentials request. Eg. ["prompt":"login"] forces Identity Provider to show login form |
| webView                     |     X      | View type that show the Identity Provider login form. WARNING: only .asWebAuthenticationSession is tested                                        |
| usePrivateSessionIfPossible | X (false)  | if set to true and using asWebAuthenticationSession, it creates an app private not shared session                                                |
| enableStateParam            | X (false)  | must set to true if Identity Provider implement it                                                                                               |
| enablePKCE                  | X (false)  | must set to true if Identity Provider implement it                                                                                               |
| audienceId                  |            | Specify it if Identity Provider implement it                                                                                                     |
| accountId                   |            | Identifier of the session                                                                                                                        |

## AsyncOAuth2Module table functions

The public functions are listed below:

| Name                        | Parameters | Description                                                                                                                                                                                                            |
|:----------------------------|:----------:|:-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| fetchProviderConfig         |            | Retrieves the Identity Provider configuration if SSOConfig.providerWellKnownEndpoint is set. This function is called automatically when needed, but it can also be invoked manually after initialization, if necessary |
| login                       |            | Gateway to provide authentication using the Authorization Code Flow with OpenID Connect                                                                                                                                |
| requestAccessByRefreshToken |            | Obtain a new access token using the refresh token if the current one has expired                                                                                                                                       |
| isAuthorized                |            | True if session has a not expired access token                                                                                                                                                                         |
| invalidateTokens            |            | Revoke the access and refresh tokens with the Identity Provider, then delete them from session. SSOConfig.revokeTokenEndpoint endpoint must be configured                                                              |
| logout                      |            | Open the url specified with SSOConfig.logoutURL with the chosen webView.                                                                                                                                               |
