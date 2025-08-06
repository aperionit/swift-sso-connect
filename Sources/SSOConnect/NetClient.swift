//
//  NetClient.swift
//  SSOConnect
//
//  Created by Daniele Niccolini on 27/06/25.
//

import Foundation

final class NetClient: Sendable {
    
    // MARK: - Singleton Instance
    static let shared = NetClient()
    private init() {} // prevent external instantiation

    // MARK: - Token Request
    func performPostRequest<T: Decodable>(to url: URL, with parameters: [String: String] = [:], headers: [String: String] = [:],
                                          responseType: T.Type = EmptyResponse.self
    ) async throws -> T {
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let bodyString = parameters
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")" }
            .joined(separator: "&")

        request.httpBody = bodyString.data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw buildError(data: data, response: response, url: url)
        }

        return try JSONDecoder().decode(T.self, from: data)
    }
    
    
    // New GET method
    func performGetRequest<T: Decodable>(to url: URL, with parameters: [String: String] = [:], headers: [String: String] = [:],
                                         responseType: T.Type = EmptyResponse.self) async throws -> T? {
        /*guard var components = URLComponents(string: urlString) else {
            throw NSError(domain: "NetClient", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid URL: \(urlString)"])
        }*/
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: true) else {
            throw NSError(domain: "NetClient", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid URL: \(url)"])
        }

        if !parameters.isEmpty {
            components.queryItems = parameters.map { URLQueryItem(name: $0.key, value: $0.value) }
        }

        guard let url = components.url else {
            throw NSError(domain: "NetClient", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to construct URL with parameters"])
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw buildError(data: data, response: response, url: url)
        }
        
        return try JSONDecoder().decode(T.self, from: data)
    }
    
    
    private func buildError(data: Data, response: URLResponse, url: URL) -> NSError {
        let status = (response as? HTTPURLResponse)?.statusCode ?? -1
        // Try to decode the body as a UTF-8 string (you can also decode JSON here if needed)
        let responseBody = String(data: data, encoding: .utf8) ?? "<Unable to decode response body>"
        return NSError(domain: "NetClient", code: status, userInfo: [NSLocalizedDescriptionKey: "Server error [status code: \(status) - body: \(responseBody)] - on url \(url.absoluteString)"])
    }
}


struct EmptyResponse: Decodable {}
