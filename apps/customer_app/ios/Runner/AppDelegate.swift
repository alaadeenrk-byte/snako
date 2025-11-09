import Flutter
import UIKit
import GoogleMaps

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Initialize Google Maps SDK with API key
    // Try to get from Info.plist first, fallback to direct key
    let apiKey: String
    if let path = Bundle.main.path(forResource: "Info", ofType: "plist"),
       let plist = NSDictionary(contentsOfFile: path),
       let key = plist["GMSApiKey"] as? String, !key.isEmpty {
      apiKey = key
    } else {
      // Direct API key as fallback
      apiKey = "AIzaSyCiGZ5rmlojq_CEtmGz8x0WGoGtLrYq0Fs"
    }
    
    // CRITICAL: Initialize Google Maps SDK BEFORE Flutter plugins
    GMSServices.provideAPIKey(apiKey)
    print("[AppDelegate] ✅ Google Maps SDK initialized with API key")
    
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
