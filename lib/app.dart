import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/env.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'state/app_controller.dart';

class Nex30App extends ConsumerWidget {
  const Nex30App({super.key, this.useGoogleFonts = true});

  /// Off in widget tests, which have no network.
  final bool useGoogleFonts;

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: AppConfig.appName,
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.light, useGoogleFonts: useGoogleFonts),
    darkTheme: AppTheme.build(Brightness.dark, useGoogleFonts: useGoogleFonts),
    themeMode: ref.watch(appProvider.select((d) => d.themeMode)),
    routerConfig: ref.watch(routerProvider),
  );
}
