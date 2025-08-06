//
//  URLUtils.swift
//  SSOConnect
//
//  Created by Daniele Niccolini on 27/06/25.
//

import Foundation


extension URL {
    
    var getQueryParams: [String: String] {
        var dict: [String:String] = [:]
        let items = URLComponents(string: absoluteString)?.queryItems ?? []
        items.forEach { dict.updateValue($0.value ?? "", forKey: $0.name) }
        return dict
    }
    
    func addParamsToNewUrl(params: [String: String], withEncoding: CharacterSet? = nil) -> URL? {
        var components = URLComponents(url: self, resolvingAgainstBaseURL: true)
        var queryItems:[URLQueryItem] = components?.queryItems ?? []
        queryItems.append(contentsOf: params.map{(key, value) in URLQueryItem(name: key, value: value.addingPercentEncoding(withAllowedCharacters: NSCharacterSet.urlHostAllowed)!)})
        if let cs = withEncoding {
            components?.percentEncodedQuery = queryItems.map {
                $0.name.addingPercentEncoding(withAllowedCharacters: cs)! + "=" + $0.value!.addingPercentEncoding(withAllowedCharacters: cs)!
            }.joined(separator:"&")
        }else {
            components?.queryItems = queryItems
        }
        return components?.url
    }
}

// MARK: Utility methods
func calculateURL(baseURL: String?, url: String) -> URL? {
    var url = url
    if (baseURL == nil || url.hasPrefix("http")) {
        return URL(string: url)!
    }
    
    guard let finalURL = URL(string: baseURL!) else {return nil}
    if (url.hasPrefix("/")) {
        url = String(url.dropFirst())
    }
    
    return finalURL.appendingPathComponent(url);
}

/**
Handy extensions and utilities.
*/
extension String {
    
    public func urlEncode() -> String {
        let str = self
        return str.addingPercentEncoding(withAllowedCharacters: CharacterSet.urlQueryAllowed)!
    }
}
