import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemePreference { system, light, dark }

@immutable
class AppPreferencesState {
  const AppPreferencesState({
    required this.themePreference,
    required this.reduceMotion,
  });

  final AppThemePreference themePreference;
  final bool reduceMotion;

  ThemeMode get themeMode {
    switch (themePreference) {
      case AppThemePreference.light:
        return ThemeMode.light;
      case AppThemePreference.dark:
        return ThemeMode.dark;
      case AppThemePreference.system:
        return ThemeMode.system;
    }
  }

  AppPreferencesState copyWith({
    AppThemePreference? themePreference,
    bool? reduceMotion,
  }) {
    return AppPreferencesState(
      themePreference: themePreference ?? this.themePreference,
      reduceMotion: reduceMotion ?? this.reduceMotion,
    );
  }
}

class AppPreferencesController extends StateNotifier<AppPreferencesState> {
  AppPreferencesController()
    : super(
        const AppPreferencesState(
          themePreference: AppThemePreference.system,
          reduceMotion: false,
        ),
      ) {
    _load();
  }

  static const String _themeKey = 'theme_preference';
  static const String _motionKey = 'reduce_motion';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final storedTheme = prefs.getString(_themeKey);
    final storedMotion = prefs.getBool(_motionKey);
    state = state.copyWith(
      themePreference: _decodeTheme(storedTheme),
      reduceMotion: storedMotion ?? false,
    );
  }

  Future<void> setThemePreference(AppThemePreference preference) async {
    state = state.copyWith(themePreference: preference);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeKey, preference.name);
  }

  Future<void> setReduceMotion(bool reduceMotion) async {
    state = state.copyWith(reduceMotion: reduceMotion);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_motionKey, reduceMotion);
  }

  AppThemePreference _decodeTheme(String? raw) {
    for (final value in AppThemePreference.values) {
      if (value.name == raw) {
        return value;
      }
    }
    return AppThemePreference.system;
  }
}

final appPreferencesProvider =
    StateNotifierProvider<AppPreferencesController, AppPreferencesState>((ref) {
      return AppPreferencesController();
    });
