import CoreLocation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let sosLocation = SOSLocation()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FireWatchSosLocation") {
      let channel = FlutterMethodChannel(name: "firewatch/sos_location", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { [weak self] call, result in
        guard call.method == "current", let self else {
          result(FlutterMethodNotImplemented)
          return
        }
        self.sosLocation.request(result)
      }
    }
  }
}

private final class SOSLocation: NSObject, CLLocationManagerDelegate {
  private let manager = CLLocationManager()
  private var reply: FlutterResult?
  private var timeout: DispatchWorkItem?
  private var requesting = false

  override init() {
    super.init()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyBest
  }

  func request(_ result: @escaping FlutterResult) {
    finish(nil)
    reply = result
    let deadline = DispatchWorkItem { [weak self] in self?.finish(nil) }
    timeout = deadline
    DispatchQueue.main.asyncAfter(deadline: .now() + 12, execute: deadline)
    proceed(manager.authorizationStatus)
  }

  private func proceed(_ status: CLAuthorizationStatus) {
    guard reply != nil else { return }
    switch status {
    case .notDetermined:
      manager.requestWhenInUseAuthorization()
    case .authorizedAlways, .authorizedWhenInUse:
      if !requesting {
        requesting = true
        manager.requestLocation()
      }
    default:
      finish(nil)
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    proceed(manager.authorizationStatus)
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    let fix = locations.filter { $0.horizontalAccuracy >= 0 && abs($0.timestamp.timeIntervalSinceNow) <= 15 }
      .min { $0.horizontalAccuracy < $1.horizontalAccuracy }
    finish(fix)
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    finish(nil)
  }

  private func finish(_ fix: CLLocation?) {
    guard let result = reply else { return }
    reply = nil
    timeout?.cancel()
    timeout = nil
    requesting = false
    manager.stopUpdatingLocation()
    result(fix.map { ["latitude": $0.coordinate.latitude, "longitude": $0.coordinate.longitude,
                     "accuracy": $0.horizontalAccuracy] })
  }
}
