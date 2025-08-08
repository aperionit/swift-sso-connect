//
//  OIDCError.swift
//  SSOConnect
//
//  Created by Daniele Niccolini on 07/08/25.
//
import Foundation


public enum OIDCError: Error {
    case refreshTokenNotAvailable
    case invalidRedirectURI
    case tokenExchangeFailed(reason: String)
    case userCancelled
    case authorizationCodeRequestFailed(reason: String)
    case malformedURL(reason: String)
    case noRefreshToken
    case endpointNotConfigured(reason: String)
    case requestToIDProviderFailed(reason: String)
    case unknown(error: Error)
}

extension OIDCError: LocalizedError, CustomNSError, CustomStringConvertible, CustomDebugStringConvertible {
    public static var errorDomain: String { "it.aperion.ssoconnect" }
    var tag: String { "OIDCError [\(errorCode)]" }

    public var errorCode: Int {
        switch self {
            case .refreshTokenNotAvailable:             return 1001
            case .invalidRedirectURI:                   return 1002
            case .tokenExchangeFailed:                  return 1003
            case .userCancelled:                        return 1004
            case .authorizationCodeRequestFailed:       return 1005
            case .malformedURL:                         return 1006
            case .noRefreshToken:                       return 1007
            case .endpointNotConfigured:                return 1008
            case .requestToIDProviderFailed:            return 1009
            case .unknown:                              return 9999
        }
    }
    
    var caseName: String {
            switch self {
                case .refreshTokenNotAvailable:         return "refreshTokenNotAvailable"
                case .invalidRedirectURI:               return "invalidRedirectURI"
                case .tokenExchangeFailed:              return "tokenExchangeFailed"
                case .userCancelled:                    return "userCancelled"
                case .unknown:                          return "unknown"
                case .authorizationCodeRequestFailed:   return "authorizationCodeRequestFailed"
                case .malformedURL:                     return "malformedURL"
                case .noRefreshToken:                   return "noRefreshToken"
                case .endpointNotConfigured:            return "endpointNotConfigured"
                case .requestToIDProviderFailed:        return "requestToIDProviderFailed"
            }
        }

    public var errorDescription: String? {
        return description
    }

    public var errorUserInfo: [String : Any] {
        return [
            NSLocalizedDescriptionKey: description
        ]
    }

    public var description: String {
        switch self {
        case .refreshTokenNotAvailable:
            return "\(tag): Refresh token is not available"
        case .invalidRedirectURI:
            return "\(tag): Invalid redirect URI"
        case .tokenExchangeFailed(let reason):
            return "\(tag): Token exchange failed – \(reason)"
        case .userCancelled:
            return "\(tag): User cancelled login"
        case .unknown(let error):
            return "\(tag): Unknown error – \(error.localizedDescription)"
        case .authorizationCodeRequestFailed(reason: let reason):
            return "\(tag): Authorization code request failed – \(reason)"
        case .malformedURL(reason: let reason):
            return "\(tag): Malformed URL – \(reason)"
        case .noRefreshToken:
            return "\(tag): No refresh token available"
        case .endpointNotConfigured(reason: let reason):
            return "\(tag): Endpoint not configured: \(reason)"
        case .requestToIDProviderFailed(reason: let reason):
            return "\(tag): Request to ID Provider failed: \(reason)"
        }
    }

    public var debugDescription: String {
        return "[\(Self.errorDomain):\(errorCode)] \(description)"
    }
}


extension Error {
    public var asNSError: NSError {
        return self as NSError
    }
}


extension OIDCError: Equatable {
    public static func == (lhs: OIDCError, rhs: OIDCError) -> Bool {
        return lhs.caseName == rhs.caseName
    }
}
