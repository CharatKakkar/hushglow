import 'package:material_ui/material_ui.dart';

import 'state/hushglow_controller.dart';
import 'theme/hushglow_theme.dart';
import 'ui/nightlight_screen.dart';

/// Root MaterialApp configured with strictly dark OLED theme and zero debug banner.
class HushGlowApp extends StatelessWidget {
  const HushGlowApp({
    super.key,
    required this.controller,
  });

  final HushGlowController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HushGlow',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: buildHushGlowTheme(),
      theme: buildHushGlowTheme(),
      home: NightlightScreen(controller: controller),
    );
  }
}
