import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum AppLanguage {
  indonesian('id', 'Indonesia'),
  english('en', 'English');

  const AppLanguage(this.languageCode, this.label);

  final String languageCode;
  final String label;

  static AppLanguage fromCode(String? code) => switch (code) {
    'en' => AppLanguage.english,
    _ => AppLanguage.indonesian,
  };
}

class AppPreferences {
  const AppPreferences({
    this.language = AppLanguage.indonesian,
    this.themeMode = ThemeMode.system,
  });

  final AppLanguage language;
  final ThemeMode themeMode;

  AppPreferences copyWith({
    AppLanguage? language,
    ThemeMode? themeMode,
  }) {
    return AppPreferences(
      language: language ?? this.language,
      themeMode: themeMode ?? this.themeMode,
    );
  }
}

final appPreferencesProvider =
    AsyncNotifierProvider<AppPreferencesController, AppPreferences>(
      AppPreferencesController.new,
    );

class AppPreferencesController extends AsyncNotifier<AppPreferences> {
  AppPreferencesController({this.initial});

  static const _languageKey = 'skinmatch_language';
  static const _themeModeKey = 'skinmatch_theme_mode';
  static const _storage = FlutterSecureStorage();

  /// Nilai awal dari pembacaan sebelum `runApp`. Bila null, preferensi dibaca
  /// dari penyimpanan secara asinkron seperti biasa.
  final AppPreferences? initial;

  /// Membaca preferensi tersimpan. Dipanggil sebelum `runApp` agar tema dan
  /// bahasa yang tersimpan sudah dipakai pada frame pertama (tidak berkedip
  /// ke tema default).
  static Future<AppPreferences> load() async {
    final values = await Future.wait([
      _storage.read(key: _languageKey),
      _storage.read(key: _themeModeKey),
    ]);

    return AppPreferences(
      language: AppLanguage.fromCode(values[0]),
      themeMode: switch (values[1]) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
    );
  }

  @override
  FutureOr<AppPreferences> build() => initial ?? load();

  Future<void> setLanguage(AppLanguage language) {
    return _update(
      (current) => current.copyWith(language: language),
      () => _storage.write(key: _languageKey, value: language.languageCode),
    );
  }

  Future<void> setThemeMode(ThemeMode themeMode) {
    return _update(
      (current) => current.copyWith(themeMode: themeMode),
      () => _storage.write(key: _themeModeKey, value: themeMode.name),
    );
  }

  /// Menerapkan perubahan secara optimistis agar UI langsung berubah dan dua
  /// pilihan beruntun (mis. bahasa lalu tema) tidak saling menimpa. Bila
  /// penyimpanan gagal, nilai sebelumnya dikembalikan.
  Future<void> _update(
    AppPreferences Function(AppPreferences current) apply,
    Future<void> Function() persist,
  ) async {
    final previous = state.value ?? const AppPreferences();
    final optimistic = apply(previous);
    state = AsyncData(optimistic);

    try {
      await persist();
    } catch (_) {
      if (identical(state.value, optimistic)) {
        state = AsyncData(previous);
      }
      rethrow;
    }
  }
}
