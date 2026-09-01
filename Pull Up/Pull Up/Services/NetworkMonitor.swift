//
//  NetworkMonitor.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/16/26.
//

import Network
import SwiftUI
import Combine

/// The network monitor for monitoring internet connection
class NetworkMonitor: ObservableObject {
    @Published var isConnected = true
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "NetworkMonitor")
    
    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                let connected = path.status == .satisfied
                self?.isConnected = connected
            }
        }
        monitor.start(queue: queue)
    }
    
    deinit {
        monitor.cancel()
    }
}
