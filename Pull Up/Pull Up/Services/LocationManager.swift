//
//  LocationManager.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/8/26.
//

import CoreLocation
import Combine

/// The location manager for the app
class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    
    // MARK: - Properties
    
    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    @Published var city: String = ""

    override init() {
        super.init()
        manager.delegate = self
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }
    
    // MARK: - Manager

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        geocoder.reverseGeocodeLocation(location) { placemarks, _ in
            if let city = placemarks?.first?.locality {
                DispatchQueue.main.async {
                    self.city = city.lowercased()
                }
            }
        }
        manager.stopUpdatingLocation()
    }
}
