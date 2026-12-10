import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../theme.dart';

/// Preferencias de apariencia con persistencia local.
///
/// Expuesto públicamente para que el integrador pueda conectarlo en `main.dart`
/// (`MaterialApp(theme: … , locale: …)`) sin que las pantallas tengan que
/// conocer el árbol de la aplicación. Las pantallas de esta escuadra lo usan
/// mediante [JuicyAppearanceScope], que aplica el tema de verdad dentro de su
/// propio subárbol.
class JuicyAppearance extends ChangeNotifier {
  JuicyAppearance._();

  static final JuicyAppearance instance = JuicyAppearance._();
  static const _storage = FlutterSecureStorage();

  String _theme = 'dark';
  String _language = 'es';
  String _quality = 'max';
  bool _autoDownload = false;
  bool _haptics = true;
  bool _loaded = false;

  String get theme => _theme;
  String get language => _language;
  String get quality => _quality;
  bool get autoDownload => _autoDownload;
  bool get hapticsEnabled => _haptics;

  /// `null` = que Flutter escoja el idioma del dispositivo (valor por defecto
  /// del integrador). Cuando el usuario elige idioma, se devuelve el `Locale`
  /// explícito que debe recibir `MaterialApp.locale`.
  Locale? get locale => switch (_language) {
        'es' => const Locale('es'),
        'en' => const Locale('en'),
        _ => null,
      };

  /// Ambos temas se construyen en `AppTheme` desde los tokens generados.
  /// El tema claro permanece disponible (objeción O5: no se elimina sin
  /// decisión humana).
  ThemeData get themeData => _theme == 'light' ? AppTheme.light : AppTheme.dark;

  /// Carga las preferencias una sola vez por proceso.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final values = await _storage.readAll();
      if (values['pref_theme'] == 'dark' || values['pref_theme'] == 'light') {
        _theme = values['pref_theme']!;
      }
      if (values['pref_language'] == 'es' || values['pref_language'] == 'en') {
        _language = values['pref_language']!;
      }
      if (values['pref_quality'] == 'max' ||
          values['pref_quality'] == 'optimized' ||
          values['pref_quality'] == 'both' ||
          values['pref_quality'] == 'wav') {
        _quality = values['pref_quality']!;
      }
      _autoDownload = values['pref_auto_download'] == 'true';
      _haptics = values['pref_haptics'] != 'false';
    } catch (_) {
      // Sin almacenamiento disponible: se mantienen los valores por defecto.
    }
    notifyListeners();
  }

  Future<void> setTheme(String value) =>
      _write('pref_theme', value, (v) => _theme = v, value);

  Future<void> setLanguage(String value) =>
      _write('pref_language', value, (v) => _language = v, value);

  Future<void> setQuality(String value) =>
      _write('pref_quality', value, (v) => _quality = v, value);

  Future<void> setAutoDownload(bool value) =>
      _write('pref_auto_download', value.toString(), (v) => _autoDownload = v == 'true', value.toString());

  Future<void> setHapticsEnabled(bool value) =>
      _write('pref_haptics', value.toString(), (v) => _haptics = v == 'true', value.toString());

  Future<void> _write(
    String key,
    String stored,
    void Function(String) apply,
    String emitted,
  ) async {
    apply(emitted);
    notifyListeners();
    try {
      await _storage.write(key: key, value: stored);
    } catch (_) {
      // La preferencia no es crítica para usar la app.
    }
  }
}

/// Aplica el tema elegido y expone las cadenas localizadas al subárbol.
///
/// El integrador puede sustituir el `Theme` de `MaterialApp` por este scope o
/// leer [JuicyAppearance.instance] directamente. Mientras tanto, biblioteca,
/// búsqueda y ajustes cambian de tema de verdad al tocar el control.
class JuicyAppearanceScope extends StatefulWidget {
  const JuicyAppearanceScope({super.key, required this.child});

  final Widget child;

  @override
  State<JuicyAppearanceScope> createState() => _JuicyAppearanceScopeState();
}

class _JuicyAppearanceScopeState extends State<JuicyAppearanceScope> {
  @override
  void initState() {
    super.initState();
    JuicyAppearance.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: JuicyAppearance.instance,
      builder: (context, child) => _JuicyAppearanceInherited(
        notifier: JuicyAppearance.instance,
        child: Theme(data: JuicyAppearance.instance.themeData, child: child!),
      ),
      child: widget.child,
    );
  }
}

class _JuicyAppearanceInherited extends InheritedNotifier<JuicyAppearance> {
  const _JuicyAppearanceInherited({
    required super.notifier,
    required super.child,
  });
}

/// Textos de la interfaz que responden al idioma elegido en Ajustes.
class AppStrings {
  const AppStrings(this.language);

  final String language;

  static AppStrings of(BuildContext context) {
    final notifier = context
        .dependOnInheritedWidgetOfExactType<_JuicyAppearanceInherited>()
        ?.notifier;
    return AppStrings(notifier?.language ?? JuicyAppearance.instance.language);
  }

  bool get isEnglish => language == 'en';

  String get settings => isEnglish ? 'Settings' : 'Ajustes';
  String get tagline => isEnglish ? 'Your way' : 'Todo a tu manera';
  String get preferences => isEnglish ? 'Preferences' : 'Preferencias';
  String get theme => isEnglish ? 'Theme' : 'Tema';
  String get dark => isEnglish ? 'Dark' : 'Oscuro';
  String get light => isEnglish ? 'Light' : 'Claro';
  String get quality => isEnglish ? 'Default quality' : 'Calidad por defecto';
  String get maxQuality => isEnglish ? 'Best' : 'Máxima';
  String get optimizedQuality => isEnglish ? 'Light' : 'Ligera';
  String get bothQuality => isEnglish ? 'Both' : 'Ambas';
  String get wavQuality => 'WAV (sin pérdida)';
  String get autoDownload =>
      isEnglish ? 'Auto-download' : 'Descarga automática';
  String get languageLabel => isEnglish ? 'Language' : 'Idioma';
  String get spanish => isEnglish ? 'Spanish' : 'Español';
  String get english => isEnglish ? 'English' : 'English';
  String get localMode => isEnglish ? 'Local mode' : 'Modo local';
  String get moreInfo => isEnglish ? 'More information' : 'Más información';
  String get about => isEnglish ? 'About' : 'Acerca de';
  String get close => isEnglish ? 'Close' : 'Cerrar';
}

extension AppStringsX on BuildContext {
  AppStrings get strings => AppStrings.of(this);
}
