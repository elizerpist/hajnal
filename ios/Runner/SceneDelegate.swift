import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  private static var privacyBackground = UIColor(red: 0.976, green: 0.953, blue: 0.969, alpha: 1)
  private static var privacyAccent = UIColor(red: 0.427, green: 0.322, blue: 0.682, alpha: 1)

  static func setPrivacyColors(background: UInt32, accent: UInt32) {
    func opaque(_ value: UInt32) -> UIColor {
      UIColor(red: CGFloat((value >> 16) & 0xff) / 255,
              green: CGFloat((value >> 8) & 0xff) / 255,
              blue: CGFloat(value & 0xff) / 255, alpha: 1)
    }
    privacyBackground = opaque(background)
    privacyAccent = opaque(accent)
  }

  override func sceneWillResignActive(_ scene: UIScene) {
    if let windowScene = scene as? UIWindowScene {
      for window in windowScene.windows where window.viewWithTag(880032) == nil {
        let cover = UIView(frame: window.bounds)
        cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        cover.backgroundColor = Self.privacyBackground
        cover.tag = 880032
        let icon = UIImageView(image: UIImage(systemName: "eye.slash"))
        icon.tintColor = Self.privacyAccent
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false
        cover.addSubview(icon)
        NSLayoutConstraint.activate([
          icon.centerXAnchor.constraint(equalTo: cover.centerXAnchor),
          icon.centerYAnchor.constraint(equalTo: cover.centerYAnchor),
          icon.widthAnchor.constraint(equalToConstant: 48),
          icon.heightAnchor.constraint(equalToConstant: 48)
        ])
        window.addSubview(cover)
      }
    }
    super.sceneWillResignActive(scene)
  }
}
