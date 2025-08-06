//
//  OpenIdClaim.swift
//  SSOConnect
//
//  Created by Daniele Niccolini on 27/06/25.
//


import Foundation

/**
Standard claims as described in spec: http://openid.net/specs/openid-connect-core-1_0.html#StandardClaims
*/

public struct OpenIdClaim: Codable, CustomStringConvertible, Sendable {
    /// Subject - Identifier for the End-User at the Issuer.
    public var sub: String?
    /// End-User's full name in displayable form including all name parts, possibly including titles and suffixes.
    public var name: String?
    /// Given name(s) or first name(s) of the End-User.
    public var givenName: String?
    /// Surname(s) or last name(s) of the End-User.
    public var familyName: String?
    /// Middle name(s) of the End-User.
    public var middleName: String?
    /// Casual name of the End-User that may or may not be the same as the given_name.
    public var nickname: String?
    /// Shorthand name by which the End-User wishes to be referred to at the RP.
    public var preferredUsername: String?
    /// URL of the End-User's profile page.
    public var profile: String?
    /// URL of the End-User's profile picture.
    public var picture: String?
    /// URL of the End-User's Web page or blog.
    public var website: String?
    /// End-User's preferred e-mail address.
    public var email: String?
    /// True if the End-User's e-mail address has been verified.
    public var emailVerified: Bool?
    /// End-User's gender.
    public var gender: String?
    /// End-User's birthday in ISO 8601 format (YYYY-MM-DD).
    public var birthdate: String?
    /// Time zone string from zoneinfo database.
    public var zoneinfo: String?
    /// Country/locale code.
    public var locale: String?
    /// End-User's preferred telephone number.
    public var phoneNumber: String?
    /// True if the phone number has been verified.
    public var phoneNumberVerified: Bool?
    /// End-User's preferred postal address.
    public var address: Address?
    /// Time the End-User's information was last updated (Unix timestamp).
    public var updatedAt: Int?
    /// Google specific fields, not in spec.
    public var kind: String?
    public var hd: String?

    // Nested struct for address
    public struct Address: Codable, Sendable {
        public var formatted: String?
        public var streetAddress: String?
        public var locality: String?
        public var region: String?
        public var postalCode: String?
        public var country: String?

        private enum CodingKeys: String, CodingKey {
            case formatted
            case streetAddress = "street_address"
            case locality
            case region
            case postalCode = "postal_code"
            case country
        }
    }

    public var description: String {
        """
        sub: \(String(describing: sub))
        name: \(String(describing: name))
        givenName: \(String(describing: givenName))
        familyName: \(String(describing: familyName))
        middleName: \(String(describing: middleName))
        nickname: \(String(describing: nickname))
        preferredUsername: \(String(describing: preferredUsername))
        profile: \(String(describing: profile))
        picture: \(String(describing: picture))
        website: \(String(describing: website))
        email: \(String(describing: email))
        emailVerified: \(String(describing: emailVerified))
        gender: \(String(describing: gender))
        birthdate: \(String(describing: birthdate))
        zoneinfo: \(String(describing: zoneinfo))
        locale: \(String(describing: locale))
        phoneNumber: \(String(describing: phoneNumber))
        phoneNumberVerified: \(String(describing: phoneNumberVerified))
        address: \(String(describing: address))
        updatedAt: \(String(describing: updatedAt))
        kind: \(String(describing: kind))
        hd: \(String(describing: hd))
        """
    }

    private enum CodingKeys: String, CodingKey {
        case sub
        case name
        case givenName = "given_name"
        case familyName = "family_name"
        case middleName = "middle_name"
        case nickname
        case preferredUsername = "preferred_username"
        case profile
        case picture
        case website
        case email
        case emailVerified = "email_verified"
        case gender
        case birthdate
        case zoneinfo
        case locale
        case phoneNumber = "phone_number"
        case phoneNumberVerified = "phone_number_verified"
        case address
        case updatedAt = "updated_at"
        case kind
        case hd
    }
}
