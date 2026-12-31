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

/// Keep the same UITabBar, its selected item and its glass throughout a resize.
/// Flutter owns scrolling and navigation. UIKit lays out and animates the items.
private final class NativeTabBar: UIView, FlutterPlatformView, UITabBarDelegate {
  private let channel: FlutterMethodChannel
  private let tabBar = UITabBar()
  private let symbolStyle = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
  private var items: [UITabBarItem] = []
  private var selected: UITabBarItem?
  private var compactWidth: CGFloat = 0
  private var minimized = false
  private var displayedCompact = false
  private var transition = 0

  init(frame: CGRect, channel: FlutterMethodChannel, configuration: Any?) {
    self.channel = channel
    super.init(frame: frame)
    isOpaque = false
    tabBar.delegate = self
    addSubview(tabBar)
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

  deinit { channel.setMethodCallHandler(nil) }

  func view() -> UIView { self }

  @discardableResult
  private func apply(_ configuration: Any?) -> Bool {
    guard let config = configuration as? [String: Any],
      let tabs = config["items"] as? [[String: String]],
      let id = config["selected"] as? String,
      let compact = config["minimized"] as? Bool,
      let width = config["compactWidth"] as? NSNumber,
      let dark = config["dark"] as? Bool,
      let tint = config["tint"] as? NSNumber
    else { return false }

    overrideUserInterfaceStyle = dark ? .dark : .light
    let color = tint.uint32Value
    tintColor = UIColor(
      red: CGFloat((color >> 16) & 255) / 255,
      green: CGFloat((color >> 8) & 255) / 255,
      blue: CGFloat(color & 255) / 255, alpha: 1)

    if items.map({ $0.accessibilityIdentifier }) != tabs.map({ $0["id"] }) {
      items = tabs.map { tab in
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
    guard let current = items.first(where: { $0.accessibilityIdentifier == id }) else {
      return false
    }
    for (item, tab) in zip(items, tabs) {
      let title = compact && item === current ? nil : tab["title"]
      if item.title != title { item.title = title }
      item.accessibilityLabel = tab["title"]
      item.accessibilityHint = compact ? config["expandHint"] as? String : nil
    }
    selected = current
    compactWidth = CGFloat(width.doubleValue)
    minimized = compact
    setNeedsLayout()
    return true
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let current = selected, !bounds.isEmpty else { return }
    // Flutter restores the full hit area and the method call may reach UIKit
    // in either order. Never try to put all four tabs into the small frame.
    if !minimized && displayedCompact && bounds.width <= compactWidth { return }
    let compact = minimized
    let target = CGRect(
      x: 0, y: 0, width: compact ? compactWidth : bounds.width, height: bounds.height)
    let visible = compact ? [current] : items
    let changing = compact != displayedCompact
    displayedCompact = compact
    let animate = changing && window != nil && !tabBar.bounds.isEmpty
      && !UIAccessibility.isReduceMotionEnabled
    let layout = {
      if self.tabBar.items != visible {
        self.tabBar.setItems(visible, animated: animate)
      }
      if self.tabBar.selectedItem !== current { self.tabBar.selectedItem = current }
      self.tabBar.frame = target
      self.tabBar.layoutIfNeeded()
    }
    guard changing else {
      layout()
      return
    }

    transition += 1
    let revision = transition
    let finish: (Bool) -> Void = { [weak self] _ in
      guard let self, self.transition == revision, self.minimized, compact else { return }
      self.channel.invokeMethod("didMinimize", arguments: nil)
    }
    if #available(iOS 17.0, *), animate {
      UIView.animate(
        springDuration: 0.38, bounce: 0.04, options: [.beginFromCurrentState, .allowUserInteraction],
        animations: layout, completion: finish)
    } else {
      UIView.performWithoutAnimation(layout)
      finish(true)
    }
  }

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    if minimized {
      channel.invokeMethod("expand", arguments: nil)
    } else {
      channel.invokeMethod("select", arguments: item.accessibilityIdentifier)
    }
  }
}
