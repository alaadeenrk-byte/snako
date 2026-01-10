import Flutter
import UIKit
import GoogleMaps

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Initialize Google Maps SDK with API key from Info.plist
    // The API key must be configured in Info.plist (GMSApiKey)
    guard let path = Bundle.main.path(forResource: "Info", ofType: "plist"),
          let plist = NSDictionary(contentsOfFile: path),
          let apiKey = plist["GMSApiKey"] as? String, !apiKey.isEmpty else {
      fatalError("Google Maps API key not found in Info.plist. Please configure GMSApiKey in Info.plist.")
    }
    
    // CRITICAL: Initialize Google Maps SDK BEFORE Flutter plugins
    GMSServices.provideAPIKey(apiKey)
    print("[AppDelegate] Google Maps SDK initialized with API key")
    
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
