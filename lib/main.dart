import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/app_config.dart';
import 'core/design.dart';
import 'services/cloud_service.dart';
import 'ui/home_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppConfig.initializeMapbox();
  await AppAppearance.load();
  await CloudService.instance.initialize();
  runApp(const ProviderScope(child: TerrastepApp()));
}

class TerrastepApp extends StatefulWidget {
  const TerrastepApp({super.key});

  @override
  State<TerrastepApp> createState() => _TerrastepAppState();
}

class _TerrastepAppState extends State<TerrastepApp> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppAppearance.mode,
      builder: (_, mode, __) => MaterialApp(
        title: 'Terrastep',
        debugShowCheckedModeBanner: false,
        themeMode: mode,
        theme: AppAppearance.theme(Brightness.light),
        darkTheme: AppAppearance.theme(Brightness.dark),
        home: const HomeShell(),
      ),
    );
  }
}
