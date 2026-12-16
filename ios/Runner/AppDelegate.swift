import Flutter
import UIKit
import CoreLocation
import CoreMotion

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterEventChannel(name: "baraka30/compass",
                                        binaryMessenger: controller.binaryMessenger)
      channel.setStreamHandler(QiblaCompass())
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

private final class QiblaCompass: NSObject, FlutterStreamHandler, CLLocationManagerDelegate {
  private let location = CLLocationManager()
  private let motion = CMMotionManager()
  private var output: FlutterEventSink?

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    guard CLLocationManager.headingAvailable(), motion.isAccelerometerAvailable else {
      events(FlutterError(code: "unavailable", message: "No compass", details: nil))
      return nil
    }
    output = events
    location.delegate = self
    updateAuthorization(CLLocationManager.authorizationStatus())
    return nil
  }

  func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
    updateAuthorization(status)
  }

  private func updateAuthorization(_ status: CLAuthorizationStatus) {
    guard let send = output else { return }
    switch status {
    case .notDetermined:
      location.requestWhenInUseAuthorization()
    case .authorizedAlways, .authorizedWhenInUse:
      // Core Location needs location updates to resolve true north.
      location.desiredAccuracy = kCLLocationAccuracyKilometer
      location.headingFilter = kCLHeadingFilterNone
      location.startUpdatingLocation()
      motion.accelerometerUpdateInterval = 0.1
      motion.startAccelerometerUpdates()
      location.startUpdatingHeading()
    default:
      send(FlutterError(code: "denied", message: "Location permission required", details: nil))
    }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateHeading heading: CLHeading) {
    guard let a = motion.accelerometerData?.acceleration else { return }
    let flat = a.z < -0.9 && abs(a.x) < 0.34 && abs(a.y) < 0.34
    let reliable = heading.trueHeading >= 0 && heading.headingAccuracy >= 0
    // Core Location's default reference is the portrait top edge.
    let orientation = UIApplication.shared.windows.first(where: { $0.isKeyWindow })?.windowScene?.interfaceOrientation
    let offset: Double
    switch orientation {
    case .landscapeLeft: offset = -90
    case .landscapeRight: offset = 90
    case .portraitUpsideDown: offset = 180
    default: offset = 0
    }
    output?([heading.trueHeading + offset, flat, reliable, heading.headingAccuracy])
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    output = nil
    location.delegate = nil
    location.stopUpdatingHeading()
    location.stopUpdatingLocation()
    motion.stopAccelerometerUpdates()
    return nil
  }
}
