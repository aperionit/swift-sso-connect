//
//  Utility.swift
//  SSOConnect
//
//  Created by Daniele Niccolini on 05/08/25.
//


class Utility {
    
    
    static func merge(_ one: [String: String]?, _ two: [String:String]?) -> [String: String]? {
        var dict: [String: String]?
        if let one = one {
            dict = one
            if let two = two {
                for (key, value) in two {
                    dict![key] = value
                }
            }
        } else {
            dict = two
        }
        return dict
    }
}
