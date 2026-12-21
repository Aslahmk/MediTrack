import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';

class AppSettings {
  final bool onboardingComplete;
  final ThemeMode themeMode;
  final bool notificationsEnabled;
  final int snoozeMinutes;
  final bool soundEnabled;
  final bool vibrationEnabled;
  final bool demoDataLoaded;

  const AppSettings({
    this.onboardingComplete = false,
    this.themeMode = ThemeMode.system,
    this.notificationsEnabled = true,
    this.snoozeMinutes = AppConstants.defaultSnoozeMinutes,
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.demoDataLoaded = false,
  });

  AppSettings copyWith({
    bool? onboardingComplete,
    ThemeMode? themeMode,
    bool? notificationsEnabled,
    int? snoozeMinutes,
    bool? soundEnabled,
    bool? vibrationEnabled,
    bool? demoDataLoaded,
  }) {
    return AppSettings(
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      themeMode: themeMode ?? this.themeMode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      demoDataLoaded: demoDataLoaded ?? this.demoDataLoaded,
    );
  }
}

class SettingsRepository {
  final SharedPreferences _prefs;

  SettingsRepository(this._prefs);

  AppSettings load() {
    final themeStr = _prefs.getString(AppConstants.prefThemeMode) ?? 'system';
    ThemeMode themeMode;
    switch (themeStr) {
      case 'light':
        themeMode = ThemeMode.light;
        break;
      case 'dark':
        themeMode = ThemeMode.dark;
        break;
      default:
        themeMode = ThemeMode.system;
    }

    return AppSettings(
      onboardingComplete:
          _prefs.getBool(AppConstants.prefOnboardingComplete) ?? false,
      themeMode: themeMode,
      notificationsEnabled:
          _prefs.getBool(AppConstants.prefNotificationsEnabled) ?? true,
      snoozeMinutes: _prefs.getInt(AppConstants.prefSnoozeMinutes) ??
          AppConstants.defaultSnoozeMinutes,
      soundEnabled: _prefs.getBool(AppConstants.prefSoundEnabled) ?? true,
      vibrationEnabled:
          _prefs.getBool(AppConstants.prefVibrationEnabled) ?? true,
      demoDataLoaded: _prefs.getBool(AppConstants.prefDemoLoaded) ?? false,
    );
  }

  Future<void> setOnboardingComplete(bool value) =>
      _prefs.setBool(AppConstants.prefOnboardingComplete, value);

  Future<void> setThemeMode(ThemeMode mode) {
    final str = mode == ThemeMode.light
        ? 'light'
        : mode == ThemeMode.dark
            ? 'dark'
            : 'system';
    return _prefs.setString(AppConstants.prefThemeMode, str);
  }

  Future<void> setNotificationsEnabled(bool value) =>
      _prefs.setBool(AppConstants.prefNotificationsEnabled, value);

  Future<void> setSnoozeMinutes(int minutes) =>
      _prefs.setInt(AppConstants.prefSnoozeMinutes, minutes);

  Future<void> setSoundEnabled(bool value) =>
      _prefs.setBool(AppConstants.prefSoundEnabled, value);

  Future<void> setVibrationEnabled(bool value) =>
      _prefs.setBool(AppConstants.prefVibrationEnabled, value);

  Future<void> setDemoDataLoaded(bool value) =>
      _prefs.setBool(AppConstants.prefDemoLoaded, value);

  Future<void> resetAll() async {
    await _prefs.clear();
  }
}
