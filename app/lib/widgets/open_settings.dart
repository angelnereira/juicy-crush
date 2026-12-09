import 'package:flutter/material.dart';

import '../app_state.dart';
import '../screens/settings_screen.dart';

/// Las capturas de referencia no tienen pestaña «Ajustes»: se entra por el
/// avatar de la cabecera. Punto único para no duplicar la ruta.
Future<void> openSettings(BuildContext context, AppSettings settings) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(settings: settings),
      ),
    );
