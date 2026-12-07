import 'package:flutter/material.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'screens/home_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const TaskFlowApp());
}

class TaskFlowApp extends StatelessWidget {
  const TaskFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return DynamicColorBuilder(
        builder: (systemLight, _) => MaterialApp(
              title: 'TaskFlow',
              locale: const Locale('id'),
              supportedLocales: const [Locale('id')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: AppTheme.light(systemLight?.primary),
              home: const HomeScreen(),
              debugShowCheckedModeBanner: false,
            ));
  }
}
