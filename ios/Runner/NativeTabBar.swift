import Flutter
import UIKit

final class NativeTabBarFactory: NSObject, FlutterPlatformViewFactory {
  static let viewType = "com.nl8526.autonitor/ios_tab_bar"
  private let messenger: FlutterBinaryMessenger

  private init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  static func register(with registrar: FlutterApplicationRegistrar) {
    let messenger = registrar.messenger()
    let supported = supportsGlass
    if supported {
      registrar.register(NativeTabBarFactory(messenger: messenger), withId: viewType)
    }
    let channel = FlutterMethodChannel(name: viewType, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "isSupported" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(supported)
    }
  }

  private static var supportsGlass: Bool {
    // Older toolchains can still build the app with its Cupertino fallback.
    #if compiler(>=6.2)
      if #available(iOS 26.0, *),
        Bundle.main.object(forInfoDictionaryKey: "UIDesignRequiresCompatibility") as? Bool != true,
        NSClassFromString("UIGlassEffect") != nil
      {
        return true
      }
    #endif
    return false
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    let channel = FlutterMethodChannel(name: "\(Self.viewType)/\(viewId)", binaryMessenger: messenger)
    return NativeTabBar(frame: frame, channel: channel, configuration: args)
  }
}

/// A single platform view contains both presentations. Keep the default system
/// appearance on UITabBar and let Flutter own the selected item and navigation.
private final class NativeTabBar: UIView, FlutterPlatformView, UITabBarDelegate {
  private let channel: FlutterMethodChannel
  private let tabBar = UITabBar()
  private let expandButton = UIButton(type: .system)
  private let symbolStyle = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
  private let hiddenButtonTransform = CGAffineTransform(scaleX: 0.8, y: 0.8)
  private var buttonInset: CGFloat = 0
  private var buttonSize: CGFloat = 0
  private var minimized = false
  private var transitionID = 0

  init(frame: CGRect, channel: FlutterMethodChannel, configuration: Any?) {
    self.channel = channel
    super.init(frame: frame)
    isOpaque = false
    tabBar.delegate = self
    addSubview(tabBar)
    expandButton.isHidden = true
    expandButton.alpha = 0
    expandButton.transform = hiddenButtonTransform
    expandButton.addTarget(self, action: #selector(expand), for: .touchUpInside)
    addSubview(expandButton)
    apply(configuration)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "update" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(self?.apply(call.arguments) ?? false)
    }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  deinit {
    channel.setMethodCallHandler(nil)
  }

  func view() -> UIView { self }

  override func layoutSubviews() {
    super.layoutSubviews()
    // UITabBar lays out its own bottom margin. Give it the whole safe area,
    // but keep the compact button in the visible part above that margin.
    let side = min(buttonSize, bounds.height)
    if bounds.width > side {
      tabBar.bounds = CGRect(origin: .zero, size: bounds.size)
      tabBar.center = CGPoint(x: bounds.midX, y: bounds.midY)
    }
    let left = min(buttonInset, max(0, bounds.width - side))
    expandButton.bounds = CGRect(x: 0, y: 0, width: side, height: side)
    expandButton.center = CGPoint(x: left + side / 2, y: side / 2)
  }

  @discardableResult
  private func apply(_ configuration: Any?) -> Bool {
    guard let config = configuration as? [String: Any],
      let tabs = config["items"] as? [[String: String]],
      let selected = config["selected"] as? String,
      let compact = config["minimized"] as? Bool,
      let inset = config["buttonInset"] as? NSNumber,
      let size = config["buttonSize"] as? NSNumber,
      let dark = config["dark"] as? Bool,
      let tint = config["tint"] as? NSNumber
    else { return false }

    buttonInset = CGFloat(inset.doubleValue)
    buttonSize = CGFloat(size.doubleValue)
    overrideUserInterfaceStyle = dark ? .dark : .light
    let color = tint.uint32Value
    tintColor = UIColor(
      red: CGFloat((color >> 16) & 255) / 255,
      green: CGFloat((color >> 8) & 255) / 255,
      blue: CGFloat(color & 255) / 255, alpha: 1)

    if tabBar.items?.map({ $0.accessibilityIdentifier }) != tabs.map({ $0["id"] }) {
      tabBar.items = tabs.map { tab in
        let item = UITabBarItem(
          title: tab["title"],
          image: tab["icon"].flatMap { UIImage(systemName: $0, withConfiguration: symbolStyle) },
          selectedImage: tab["selectedIcon"].flatMap {
            UIImage(systemName: $0, withConfiguration: symbolStyle)
          })
        item.accessibilityIdentifier = tab["id"]
        return item
      }
    }
    guard let items = tabBar.items,
      let current = items.first(where: { $0.accessibilityIdentifier == selected })
    else { return false }
    for (item, tab) in zip(items, tabs) where item.title != tab["title"] {
      item.title = tab["title"]
    }
    if tabBar.selectedItem !== current { tabBar.selectedItem = current }

    #if compiler(>=6.2)
      if #available(iOS 26.0, *) {
        var button = UIButton.Configuration.glass()
        button.cornerStyle = .capsule
        button.contentInsets = .zero
        button.image = current.selectedImage ?? current.image
        button.preferredSymbolConfigurationForImage = symbolStyle
        button.baseForegroundColor = tintColor
        expandButton.configuration = button
        expandButton.accessibilityLabel = current.title
        expandButton.accessibilityHint = config["expandHint"] as? String
      }
    #endif
    setMinimized(compact)
    return true
  }

  private func setMinimized(_ compact: Bool) {
    guard minimized != compact else { return }
    minimized = compact
    transitionID += 1
    let transition = transitionID
    tabBar.isUserInteractionEnabled = !compact
    tabBar.accessibilityElementsHidden = compact
    expandButton.isUserInteractionEnabled = compact
    expandButton.accessibilityElementsHidden = !compact
    tabBar.isHidden = false
    expandButton.isHidden = false

    let animate = window != nil && !UIAccessibility.isReduceMotionEnabled
    let shift = (expandButton.center.x - tabBar.center.x) * 0.15
    let collapsed = CGAffineTransform(translationX: shift, y: 0).scaledBy(x: 0.85, y: 0.85)
    UIView.animate(
      withDuration: animate ? 0.24 : 0, delay: 0,
      options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseInOut],
      animations: {
        self.tabBar.alpha = compact ? 0 : 1
        self.tabBar.transform = compact ? collapsed : .identity
        self.expandButton.alpha = compact ? 1 : 0
        self.expandButton.transform = compact ? .identity : self.hiddenButtonTransform
      },
      completion: { [weak self] _ in
        // A rapid scroll reversal can interrupt an earlier transition.
        guard let self, self.transitionID == transition else { return }
        self.tabBar.isHidden = compact
        self.expandButton.isHidden = !compact
        if compact {
          self.channel.invokeMethod("didMinimize", arguments: nil)
        }
      })
  }

  @objc private func expand() {
    guard minimized else { return }
    channel.invokeMethod("expand", arguments: nil)
  }

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    // Also forward re-selection so tapping Search again can focus its text field.
    guard !minimized else { return }
    channel.invokeMethod("select", arguments: item.accessibilityIdentifier)
  }
}
