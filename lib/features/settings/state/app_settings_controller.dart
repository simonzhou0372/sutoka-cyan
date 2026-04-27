import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettingsState {
  const AppSettingsState({
    required this.downloadPath,
    required this.imageSavePath,
    required this.ready,
    this.backgroundImagePath,
    this.backgroundBlur = 0.0,
    this.backgroundOverlayColor = 0x00000000,
    this.accentColor = 0xFF4C7DFF,
    this.secondaryColor = 0xFFFF7A8A,
    this.useCustomColors = false,
  });

  final String downloadPath;
  final String imageSavePath;
  final bool ready;
  final String? backgroundImagePath;
  final double backgroundBlur;
  final int backgroundOverlayColor;
  final int accentColor;
  final int secondaryColor;
  final bool useCustomColors;

  AppSettingsState copyWith({
    String? downloadPath,
    String? imageSavePath,
    bool? ready,
    String? backgroundImagePath,
    double? backgroundBlur,
    int? backgroundOverlayColor,
    int? accentColor,
    int? secondaryColor,
    bool? useCustomColors,
  }) {
    return AppSettingsState(
      downloadPath: downloadPath ?? this.downloadPath,
      imageSavePath: imageSavePath ?? this.imageSavePath,
      ready: ready ?? this.ready,
      backgroundImagePath: backgroundImagePath ?? this.backgroundImagePath,
      backgroundBlur: backgroundBlur ?? this.backgroundBlur,
      backgroundOverlayColor: backgroundOverlayColor ?? this.backgroundOverlayColor,
      accentColor: accentColor ?? this.accentColor,
      secondaryColor: secondaryColor ?? this.secondaryColor,
      useCustomColors: useCustomColors ?? this.useCustomColors,
    );
  }
}

class AppSettingsController extends StateNotifier<AppSettingsState> {
  AppSettingsController()
      : super(
          const AppSettingsState(
            downloadPath: 'D:/Sutoka/Downloads',
            imageSavePath: 'D:/Sutoka/Images',
            ready: false,
          ),
        ) {
    _hydrate();
  }

  static const _downloadPathKey = 'settings.downloadPath';
  static const _imagePathKey = 'settings.imageSavePath';
  static const _bgImageKey = 'settings.backgroundImage';
  static const _bgBlurKey = 'settings.backgroundBlur';
  static const _bgOverlayKey = 'settings.backgroundOverlay';
  static const _accentKey = 'settings.accentColor';
  static const _secondaryKey = 'settings.secondaryColor';
  static const _useCustomColorsKey = 'settings.useCustomColors';

  Future<void> _hydrate() async {
    final prefs = await SharedPreferences.getInstance();
    state = state.copyWith(
      downloadPath: prefs.getString(_downloadPathKey) ?? state.downloadPath,
      imageSavePath: prefs.getString(_imagePathKey) ?? state.imageSavePath,
      backgroundImagePath: prefs.getString(_bgImageKey),
      backgroundBlur: prefs.getDouble(_bgBlurKey) ?? 0.0,
      backgroundOverlayColor: prefs.getInt(_bgOverlayKey) ?? 0x00000000,
      accentColor: prefs.getInt(_accentKey) ?? 0xFF4C7DFF,
      secondaryColor: prefs.getInt(_secondaryKey) ?? 0xFFFF7A8A,
      useCustomColors: prefs.getBool(_useCustomColorsKey) ?? false,
      ready: true,
    );
  }

  Future<void> setDownloadPath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_downloadPathKey, path);
    state = state.copyWith(downloadPath: path);
  }

  Future<void> setImageSavePath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_imagePathKey, path);
    state = state.copyWith(imageSavePath: path);
  }

  Future<void> setBackgroundImage(String? path) async {
    final prefs = await SharedPreferences.getInstance();
    if (path != null) {
      await prefs.setString(_bgImageKey, path);
    } else {
      await prefs.remove(_bgImageKey);
    }
    // Directly create new state to properly handle null (copyWith uses ?? which can't distinguish null from not passed)
    state = AppSettingsState(
      downloadPath: state.downloadPath,
      imageSavePath: state.imageSavePath,
      ready: state.ready,
      backgroundImagePath: path,
      backgroundBlur: state.backgroundBlur,
      backgroundOverlayColor: state.backgroundOverlayColor,
      accentColor: state.accentColor,
      secondaryColor: state.secondaryColor,
      useCustomColors: state.useCustomColors,
    );
  }

  Future<void> setBackgroundBlur(double blur) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_bgBlurKey, blur);
    state = state.copyWith(backgroundBlur: blur);
  }

  Future<void> setBackgroundOverlayColor(int color) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_bgOverlayKey, color);
    state = state.copyWith(backgroundOverlayColor: color);
  }

  Future<void> setAccentColor(int color) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_accentKey, color);
    state = state.copyWith(accentColor: color);
  }

  Future<void> setSecondaryColor(int color) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_secondaryKey, color);
    state = state.copyWith(secondaryColor: color);
  }

  Future<void> setUseCustomColors(bool use) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_useCustomColorsKey, use);
    state = state.copyWith(useCustomColors: use);
  }
}
