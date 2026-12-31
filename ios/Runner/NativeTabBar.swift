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

/// Flutter owns the width, including interrupted transitions. UIKit draws one
/// glass surface at that width without running a second animation.
private final class NativeTabBar: UIVisualEffectView, FlutterPlatformView {
  private let channel: FlutterMethodChannel
  private let selection = UIView()
  private var buttons: [TabButton] = []
  private var expandedWidth: CGFloat = 0
  private var expandHint: String?

  init(frame: CGRect, channel: FlutterMethodChannel, configuration: Any?) {
    self.channel = channel
    super.init(effect: nil)
    self.frame = frame
    #if compiler(>=6.2)
      if #available(iOS 26.0, *) {
        let glass = UIGlassEffect()
        glass.isInteractive = true
        effect = glass
        cornerConfiguration = .capsule()
        selection.cornerConfiguration = .capsule()
      }
    #endif
    accessibilityTraits = .tabBar
    selection.isUserInteractionEnabled = false
    contentView.addSubview(selection)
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
      let items = config["items"] as? [[String: String]],
      let selected = config["selected"] as? String,
      let width = config["expandedWidth"] as? NSNumber, width.doubleValue > 0,
      let dark = config["dark"] as? Bool,
      let tint = config["tint"] as? NSNumber
    else { return false }

    let ids = items.compactMap { $0["id"] }
    guard Set(ids).count == items.count, ids.contains(selected) else { return false }
    if buttons.isEmpty {
      buttons = ids.map { id in
        let button = TabButton(id: id)
        button.addTarget(self, action: #selector(tapped), for: .touchUpInside)
        contentView.addSubview(button)
        return button
      }
    }
    guard buttons.map(\.id) == ids else { return false }

    expandedWidth = CGFloat(width.doubleValue)
    expandHint = config["expandHint"] as? String
    overrideUserInterfaceStyle = dark ? .dark : .light
    let color = tint.uint32Value
    tintColor = UIColor(
      red: CGFloat((color >> 16) & 255) / 255,
      green: CGFloat((color >> 8) & 255) / 255,
      blue: CGFloat(color & 255) / 255, alpha: 1)
    selection.backgroundColor = tintColor.withAlphaComponent(dark ? 0.20 : 0.10)
    for (button, item) in zip(buttons, items) {
      button.configure(item, selected: button.id == selected, accent: tintColor)
    }
    setNeedsLayout()
    return true
  }

  @objc private func tapped(_ sender: TabButton) {
    channel.invokeMethod("select", arguments: sender.id)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard !bounds.isEmpty, !buttons.isEmpty else { return }
    let side = bounds.height
    let travel = max(1, expandedWidth - side)
    let progress = min(1, max(0, (expandedWidth - bounds.width) / travel))
    let expanded = expandedWidth - bounds.width < 0.5
    let edge: CGFloat = 11
    let slot = (expandedWidth - 2 * edge) / CGFloat(buttons.count)

    // Never squeeze inactive tabs into the moving capsule. Fade them in their
    // original slots before the selected symbol can reach its neighbour.
    let opacity = max(0, 1 - progress * 10)
    for (index, button) in buttons.enumerated() {
      let active = button.isSelected
      let fraction = active ? progress : 0
      let start = edge + (CGFloat(index) + 0.5) * slot
      let center = start + (side / 2 - start) * fraction
      let width = slot + (side - slot) * fraction
      button.frame = CGRect(x: center - width / 2, y: 0, width: width, height: side)
      button.alpha = active ? 1 : opacity
      button.isUserInteractionEnabled = active || expanded
      button.accessibilityElementsHidden = !button.isUserInteractionEnabled
      button.accessibilityHint = active && !expanded ? expandHint : nil
      button.layoutContent(progress: fraction, titleOpacity: active ? opacity : 1)
      if active {
        // Include the outer slot padding so the highlight stays 4pt from the glass.
        let padding = edge * (1 - progress)
        selection.frame = button.frame.insetBy(dx: 4 - padding, dy: 4)
      }
    }
  }
}

private final class TabButton: UIButton {
  let id: String
  private let symbol = UIImageView()
  private let caption = UILabel()

  init(id: String) {
    self.id = id
    super.init(frame: .zero)
    accessibilityIdentifier = id
    isAccessibilityElement = true
    symbol.contentMode = .center
    symbol.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 22)
    caption.font = .systemFont(ofSize: 10, weight: .semibold)
    caption.textAlignment = .center
    caption.adjustsFontSizeToFitWidth = true
    caption.minimumScaleFactor = 0.8
    addSubview(symbol)
    addSubview(caption)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  override var isHighlighted: Bool {
    didSet { symbol.alpha = isHighlighted ? 0.55 : 1 }
  }

  func configure(_ item: [String: String], selected: Bool, accent: UIColor) {
    isSelected = selected
    accessibilityLabel = item["title"]
    accessibilityTraits = selected ? [.button, .selected] : .button
    caption.text = item["title"]
    caption.textColor = selected ? accent : .label
    symbol.tintColor = caption.textColor
    symbol.image = item[selected ? "selectedIcon" : "icon"].flatMap { UIImage(systemName: $0) }
  }

  func layoutContent(progress: CGFloat, titleOpacity: CGFloat) {
    symbol.bounds.size = CGSize(width: 40, height: 32)
    symbol.center = CGPoint(x: bounds.midX, y: bounds.midY - 7.5 * (1 - progress))
    caption.frame = CGRect(x: 2, y: bounds.midY + 7, width: bounds.width - 4, height: 15)
    caption.alpha = titleOpacity
  }
}
