import 'package:flutter/material.dart';
import 'package:fluxtube/infrastructure/database/database.dart';

/// Available UI design themes/layouts across the entire application.
///
/// Both designs expose 100% of FluxTube's features and backend capabilities;
/// only the visual layout, chrome, typography, and component styling switch.
enum UiDesignStyle {
  /// Original FluxTube ("Kinetic Obsidian" / "Kinetic Alabaster") UI.
  original,

  /// 100% Official YouTube Android app UI clone.
  youtube,
}

/// Central configuration file for controlling FluxTube's UI design style.
///
/// Change [defaultDesign] below to switch the default UI across the entire app:
/// - `UiDesignStyle.youtube`  -> Official YouTube Android UI clone
/// - `UiDesignStyle.original` -> Original FluxTube UI
abstract final class UiDesignConfig {
  /// Default UI design style used on fresh installs (and whenever
  /// [allowRuntimeSwitch] is set to `false`).
  static const UiDesignStyle defaultDesign = UiDesignStyle.youtube;

  /// Whether users can also switch between [UiDesignStyle.youtube] and
  /// [UiDesignStyle.original] live from in-app Settings.
  static const bool allowRuntimeSwitch = true;

  /// Database key used to persist the user's selected UI design style.
  static const String storageKey = 'ui-design-style';

  static UiDesignStyle parse(String? raw) {
    switch (raw) {
      case 'original':
        return UiDesignStyle.original;
      case 'youtube':
        return UiDesignStyle.youtube;
      default:
        return defaultDesign;
    }
  }
}

/// Global controller managing the active [UiDesignStyle].
class UiDesignController extends ChangeNotifier {
  static final UiDesignController _instance = UiDesignController._internal();
  factory UiDesignController() => _instance;
  UiDesignController._internal();

  UiDesignStyle _style = UiDesignConfig.defaultDesign;
  bool _initialized = false;

  UiDesignStyle get style => _style;
  bool get isYouTube => _style == UiDesignStyle.youtube;
  bool get isOriginal => _style == UiDesignStyle.original;

  /// Loads persisted UI design preference from local storage (if allowed).
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    if (!UiDesignConfig.allowRuntimeSwitch) {
      _style = UiDesignConfig.defaultDesign;
      return;
    }
    try {
      final stored = await AppDatabase.instance.getSetting(
        UiDesignConfig.storageKey,
      );
      _style = UiDesignConfig.parse(stored);
    } catch (_) {
      _style = UiDesignConfig.defaultDesign;
    }
  }

  /// Switches the UI design style live across the entire app and persists it.
  Future<void> setStyle(UiDesignStyle next, {bool persist = true}) async {
    if (_style == next) return;
    _style = next;
    notifyListeners();
    if (persist && UiDesignConfig.allowRuntimeSwitch) {
      try {
        await AppDatabase.instance.setSetting(
          UiDesignConfig.storageKey,
          next.name,
        );
      } catch (_) {}
    }
  }

  @visibleForTesting
  void resetForTest([UiDesignStyle style = UiDesignConfig.defaultDesign]) {
    _style = style;
    _initialized = false;
    notifyListeners();
  }
}

/// Reactive [InheritedNotifier] exposing the active [UiDesignStyle] to every
/// screen and widget in the tree.
class UiDesignScope extends InheritedNotifier<UiDesignController> {
  const UiDesignScope({
    super.key,
    required UiDesignController controller,
    required super.child,
  }) : super(notifier: controller);

  static UiDesignController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<UiDesignScope>();
    return scope?.notifier ?? UiDesignController();
  }

  static bool isYouTube(BuildContext context) => of(context).isYouTube;
}
