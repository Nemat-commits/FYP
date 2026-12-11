import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppAppearance {
  static final mode = ValueNotifier<ThemeMode>(ThemeMode.dark);
  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final name = p.getString('appearance') ?? 'dark';
    mode.value = ThemeMode.values.firstWhere((m) => m.name == name, orElse: () => ThemeMode.dark);
  }
  static Future<void> setMode(ThemeMode value) async {
    await (await SharedPreferences.getInstance()).setString('appearance', value.name);
    mode.value = value;
  }
  static ThemeData theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF12644A), brightness: brightness,
      primary: dark ? const Color(0xFF79E4B5) : const Color(0xFF12644A),
      surface: dark ? const Color(0xFF10221D) : const Color(0xFFF1F7F3));
    return ThemeData(useMaterial3: true, fontFamily: 'Roboto', brightness: brightness, colorScheme: scheme,
      scaffoldBackgroundColor: dark ? const Color(0xFF081610) : const Color(0xFFF4F7F3),
      appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, elevation: 0, centerTitle: false),
      navigationBarTheme: NavigationBarThemeData(backgroundColor: scheme.surface, indicatorColor: scheme.primary.withOpacity(.18)),
      inputDecorationTheme: InputDecorationTheme(filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16))),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(48,52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(48,52))),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(minimumSize: const Size(48,48))),
      cardTheme: CardTheme(elevation: 0, color: scheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: scheme.outlineVariant.withOpacity(.5)))),
      textTheme: TextTheme(headlineMedium: TextStyle(fontSize: 30,fontWeight: FontWeight.w700,letterSpacing: -1,color: scheme.onSurface),
        titleLarge: const TextStyle(fontWeight: FontWeight.w700,letterSpacing: -.4)),
    );
  }
}

/// Frosted surfaces keep an opaque-enough scrim for outdoor readability.
class GlassPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const GlassPanel({super.key, required this.child, this.padding = const EdgeInsets.all(20)});
  @override Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduced = MediaQuery.of(context).disableAnimations;
    final content = DecoratedBox(decoration: BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topLeft,end: Alignment.bottomRight,
        colors: [scheme.surface.withOpacity(.96),scheme.surface.withOpacity(.88)]),
      borderRadius: BorderRadius.circular(24), border: Border.all(color: scheme.outlineVariant.withOpacity(.55)),
      boxShadow: const [BoxShadow(color: Color(0x18000000), blurRadius: 24,offset: Offset(0,8))]),
      child: Padding(padding: padding,child: child));
    return ClipRRect(borderRadius: BorderRadius.circular(24),child: reduced ? content :
      BackdropFilter(filter: ImageFilter.blur(sigmaX: 14,sigmaY: 14),child: content));
  }
}

class PageIntro extends StatelessWidget {
  final String eyebrow, title, subtitle;
  const PageIntro({super.key,required this.eyebrow,required this.title,required this.subtitle});
  @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [
      Text(eyebrow.toUpperCase(),style: TextStyle(letterSpacing: 2,fontSize: 11,fontWeight: FontWeight.w700,color: Theme.of(context).colorScheme.primary)),
      const SizedBox(height: 10), Text(title,style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 8),Text(subtitle,style: Theme.of(context).textTheme.bodyLarge),
    ]));
}

Color avatarColor(String? avatar) => switch(avatar) {
  'river' => const Color(0xFF225EA8),
  'sunrise' => const Color(0xFF985218),
  _ => const Color(0xFF12644A),
};
