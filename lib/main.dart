import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/api_client.dart';
import 'theme/anzeil_theme.dart';

export 'services/api_client.dart' show isAllowedLocalHttpHost, isValidServerUri;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final api = GranitesApiClient()..init();
  runApp(GranitesAndroidApp(api: api));
}

class GranitesAndroidApp extends StatelessWidget {
  final GranitesApiClient api;
  const GranitesAndroidApp({super.key, required this.api});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: api,
      builder: (context, _) {
        SystemChrome.setSystemUIOverlayStyle(
          SystemUiOverlayStyle(
            statusBarColor: api.isDark ? AnzeilColors.ink : AnzeilColors.chalk,
            statusBarIconBrightness: api.isDark ? Brightness.light : Brightness.dark,
          ),
        );
        return MaterialApp(
          title: 'Granites 24/7',
          debugShowCheckedModeBanner: false,
          theme: buildAnzeilLightTheme(),
          darkTheme: buildAnzeilDarkTheme(),
          themeMode: api.isDark ? ThemeMode.dark : ThemeMode.light,
          home: !api.initialized
              ? const Scaffold(
                  body: Center(
                    child: CircularProgressIndicator(color: AnzeilColors.signal),
                  ),
                )
              : api.isLoggedIn
                  ? HomeShell(api: api)
                  : LoginScreen(api: api),
        );
      },
    );
  }
}
