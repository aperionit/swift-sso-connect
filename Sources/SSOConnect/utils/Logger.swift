//
//  Logger.swift
//  DataApp
//
//  Created by Daniele Niccolini on 17/06/25.
//
import Foundation

final class Logger: Sendable {
    
    let label: String
    let level: LogLevel
    
    init(of type: AnyClass) {
        self.label = String(describing: type)
        #if DEBUG
        self.level = .debug
        #else
        self.level = .info
        #endif
        
    }
    
    init<T>(ofStruct type: T.Type) {
        self.label = String(describing: type)
        #if DEBUG
        self.level = .debug
        #else
        self.level = .info
        #endif
    }
    
    func info(_ message: String) {
        print("[\(self.label)]: \(message)")
    }
    
    func debug(_ message: String) {
        if level < .debug { return }
        print("[\(self.label)]: \(message)")
    }
    
    func debug(_ object: Any) {
        if level < .debug { return }
        print("[\(self.label)]: \(object)")
    }
    
    
    func debug(request: URLRequest) {
        if level < .debug { return }
        print("[\(self.label)]:\n📤 REQUEST →")
        
        if let method = request.httpMethod {
            print("Method: \(method)")
        }
        
        if let url = request.url {
            print("URL: \(url.absoluteString)")
        }
        
        if let headers = request.allHTTPHeaderFields, !headers.isEmpty {
            print("Headers:")
            for (key, value) in headers {
                print("  \(key): \(value)")
            }
        }
        
        if let body = request.httpBody,
           let json = try? JSONSerialization.jsonObject(with: body, options: []),
           let jsonData = try? JSONSerialization.data(withJSONObject: json, options: .prettyPrinted),
           let jsonString = String(data: jsonData, encoding: .utf8) {
            print("Body (JSON):\n\(jsonString)")
        } else if let body = request.httpBody,
                  let bodyString = String(data: body, encoding: .utf8) {
            print("Body:\n\(bodyString)")
        }
    }

    func debug(response: URLResponse?, data: Data?, error: Error?) {
        if level < .debug { return }
        print("\n📥 RESPONSE ←")
        
        if let httpResponse = response as? HTTPURLResponse {
            print("Status Code: \(httpResponse.statusCode)")
            print("URL: \(httpResponse.url?.absoluteString ?? "N/A")")
            
            let headers = httpResponse.allHeaderFields
            if !headers.isEmpty {
                print("Headers:")
                headers.forEach { key, value in
                    print("  \(key): \(value)")
                }
            }
        }

        if let data = data,
           let body = String(data: data, encoding: .utf8) {
            print("Body:\n\(body)")
        }

        if let error = error {
            print("❌ Error: \(error.localizedDescription)")
        }
        
        print("──────────────────────\n")
    }
    
    enum LogLevel: Int, Comparable {
        case debug = 0
        case info = 1
        case warning = 2
        case error = 3

        static func < (lhs: LogLevel, rhs: LogLevel) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }
}

