import 'package:material_ui/material_ui.dart';

import 'state/shushbaby_controller.dart';
import 'theme/shushbaby_theme.dart';
import 'ui/nightlight_screen.dart';

/// Root MaterialApp configured with strictly dark OLED theme and zero debug banner.
class ShushBabyApp extends StatelessWidget {
  const ShushBabyApp({
    super.key,
    required this.controller,
  });

  final ShushBabyController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ShushBaby',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: buildShushBabyTheme(),
      theme: buildShushBabyTheme(),
      home: NightlightScreen(controller: controller),
    );
  }
}
