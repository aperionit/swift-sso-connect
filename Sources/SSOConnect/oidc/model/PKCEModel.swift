//
//  PKCEModel.swift
//  SSOConnect
//
//  Created by Daniele Niccolini on 04/07/25.
//
import Foundation
import CommonCrypto

public struct PKCEModel {
    let verifier: String
    let codeChallenge: String
    let codeChallengeMethod: String = "S256"
    let params: String
    
    init() {
        var buffer = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, buffer.count, &buffer)
        self.verifier = Data(buffer).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        
        if let data = self.verifier.data(using: .utf8) {
            buffer = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
            _ = data.withUnsafeBytes {
                CC_SHA256($0.baseAddress, CC_LONG(data.count), &buffer)
            }
            let hash = Data(buffer)
            self.codeChallenge = hash.base64EncodedString()
                .replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
            self.params = "code_challenge=\(self.codeChallenge)&code_challenge_method=\(codeChallengeMethod)"
        }else {
            self.params = ""
            self.codeChallenge = ""
        }
    }
}
