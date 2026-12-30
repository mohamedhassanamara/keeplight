import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions
  ) {
    open(connectionOptions.urlContexts)
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    open(URLContexts)
    super.scene(scene, openURLContexts: URLContexts)
  }

  /// intercept://sos
  private func open(_ contexts: Set<UIOpenURLContext>) {
    guard let url = contexts.first(where: { $0.url.scheme == "intercept" })?.url, url.host == "sos" else { return }
    Launch.open("sos")
  }
}
