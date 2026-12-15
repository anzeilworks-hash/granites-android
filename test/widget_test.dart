import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:granites_android/screens/beginner_guide_screen.dart';
import 'package:granites_android/screens/login_screen.dart';
import 'package:granites_android/screens/tabs/godown_tab.dart';
import 'package:granites_android/services/api_client.dart';
import 'package:granites_android/theme/anzeil_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('isAllowedLocalHttpHost and isValidServerUri enforce local HTTP & HTTPS rules', () {
    expect(isAllowedLocalHttpHost('127.0.0.1'), isTrue);
    expect(isAllowedLocalHttpHost('localhost'), isTrue);
    expect(isAllowedLocalHttpHost('10.0.2.2'), isTrue);
    expect(isAllowedLocalHttpHost('192.168.29.176'), isTrue);
    expect(isAllowedLocalHttpHost('172.20.0.5'), isTrue);
    expect(isAllowedLocalHttpHost('100.85.129.40'), isTrue);

    expect(isAllowedLocalHttpHost('example.com'), isFalse);
    expect(isAllowedLocalHttpHost('172.32.0.1'), isFalse);
    expect(isAllowedLocalHttpHost('8.8.8.8'), isFalse);

    expect(isValidServerUri(Uri.parse('https://example.trycloudflare.com')), isTrue);
    expect(isValidServerUri(Uri.parse('http://192.168.29.176:8010')), isTrue);
    expect(isValidServerUri(Uri.parse('http://example.com:8010')), isFalse);
  });

  test('Indian numbering formatters handle positive, zero, decimal, and negative values', () {
    expect(formatInr(0), '₹0');
    expect(formatInr(420000), '₹4,20,000');
    expect(formatInr(12500000), '₹1,25,00,000');
    expect(formatInr(-123456.5), '-₹1,23,456.50');
    expect(formatInrCompact(420000), '₹4.20L');
    expect(formatInrCompact(15000000), '₹1.50Cr');
    expect(formatInrCompact(-5200), '-₹5.2K');
  });

  test('GranitesApiClient silently fails over from unreachable server to fallback server', () async {
    SharedPreferences.setMockInitialValues({});
    final liveServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    liveServer.listen((HttpRequest req) async {
      req.response.headers.contentType = ContentType.json;
      if (req.uri.path == '/api/method/ping') {
        req.response.write(jsonEncode({'message': 'pong'}));
      } else {
        req.response.write(jsonEncode({'message': {'status': 'seamless'}}));
      }
      await req.response.close();
    });

    final prevOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    final api = GranitesApiClient()
      ..tunnelUrl = ''
      ..customUrl = 'http://127.0.0.1:${liveServer.port}'
      ..serverUrl = 'http://127.0.0.1:1';
    try {
      final res = await api.callMethod('granites_crm.api.test_seamless');
      expect((res as Map)['status'], 'seamless');
      expect(api.serverUrl, 'http://127.0.0.1:${liveServer.port}');
    } finally {
      api.dispose();
      HttpOverrides.global = prevOverrides;
      await liveServer.close(force: true);
    }
  });

  test('smartDiscover rejects captive portal 200 HTML and respects preferUrl', () async {
    SharedPreferences.setMockInitialValues({});
    final captiveServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    captiveServer.listen((HttpRequest req) async {
      req.response.statusCode = 200;
      req.response.headers.contentType = ContentType.html;
      req.response.write('<html><body>Wi-Fi Login</body></html>');
      await req.response.close();
    });

    final validServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    validServer.listen((HttpRequest req) async {
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode({'message': 'pong'}));
      await req.response.close();
    });

    final prevOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    final api = GranitesApiClient()
      ..tunnelUrl = ''
      ..customUrl = 'http://127.0.0.1:${captiveServer.port}';
    try {
      final ok = await api.smartDiscover(preferUrl: 'http://127.0.0.1:${validServer.port}');
      expect(ok, isTrue);
      expect(api.serverUrl, 'http://127.0.0.1:${validServer.port}');
    } finally {
      api.dispose();
      HttpOverrides.global = prevOverrides;
      await captiveServer.close(force: true);
      await validServer.close(force: true);
    }
  });

  test('setCustomServer rejects cleartext public URLs and clearSession removes userEmail', () async {
    SharedPreferences.setMockInitialValues({
      'full_name': 'Manager',
      'user_email': 'manager@granites247.in',
    });
    final api = GranitesApiClient()
      ..sessionId = 'sid-123'
      ..userFullName = 'Manager'
      ..userEmail = 'manager@granites247.in';

    await expectLater(
      api.setCustomServer('http://evil.example.com:8010'),
      throwsArgumentError,
    );

    await api.clearSession();
    expect(api.sessionId, isEmpty);
    expect(api.userFullName, isEmpty);
    expect(api.userEmail, isEmpty);
  });

  testWidgets('LoginScreen validates empty password and supports light/dark themes', (tester) async {
    final api = GranitesApiClient()..initialized = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAnzeilLightTheme(),
        darkTheme: buildAnzeilDarkTheme(),
        themeMode: ThemeMode.light,
        home: LoginScreen(api: api),
      ),
    );
    await tester.tap(find.text('Sign In Wirelessly'));
    await tester.pump();
    expect(find.text('Enter username and password'), findsOneWidget);
  });

  testWidgets('GodownTab displays stock status text and custom details cleanly', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final api = _FakeGodownApiClient()
      ..initialized = true
      ..serverReachable = true
      ..tunnelUrl = '';
    try {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAnzeilLightTheme(),
          home: Scaffold(body: GodownTab(api: api)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Black Galaxy Slab'), findsOneWidget);
      expect(find.text('5 Slabs · Low'), findsOneWidget);
      expect(find.text('Ceramic Tile'), findsOneWidget);
    } finally {
      api.dispose();
    }
  });

  test('refreshBrandManifest updates dynamic company names and module toggles', () async {
    SharedPreferences.setMockInitialValues({});
    final liveServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    liveServer.listen((HttpRequest req) async {
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode({
        'message': {
          'company_name': 'Anzeil Stones',
          'crm_name': 'Anzeil Stones CRM',
          'erp_name': 'Anzeil Stones ERP',
          'godown_label': 'Yard',
          'has_custom_logo': true,
          'modules': {
            'crm': true,
            'godown': true,
            'erp': false,
            'workforce': true,
          },
        }
      }));
      await req.response.close();
    });

    final prevOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    final api = GranitesApiClient()
      ..tunnelUrl = ''
      ..serverUrl = 'http://127.0.0.1:${liveServer.port}';
    try {
      await api.refreshBrandManifest();
      expect(api.companyName, 'Anzeil Stones');
      expect(api.crmName, 'Anzeil Stones CRM');
      expect(api.godownLabel, 'Yard');
      expect(api.hasCustomLogo, isTrue);
      expect(api.moduleEnabled['erp'], isFalse);
      expect(api.moduleEnabled['godown'], isTrue);
    } finally {
      api.dispose();
      HttpOverrides.global = prevOverrides;
      await liveServer.close(force: true);
    }
  });

  test('autoDiscoverWifi connects automatically via UDP beacon and populates deviceToken', () async {
    SharedPreferences.setMockInitialValues({});
    final liveServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    liveServer.listen((HttpRequest req) async {
      req.response.headers.contentType = ContentType.json;
      if (req.uri.path == '/api/method/ping') {
        req.response.write(jsonEncode({'message': 'pong'}));
      } else {
        req.response.write(jsonEncode({'message': {'company_name': 'Wi-Fi Auto Co'}}));
      }
      await req.response.close();
    });

    final udp = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
    udp.listen((ev) {
      if (ev != RawSocketEvent.read) return;
      final dg = udp.receive();
      if (dg == null) return;
      final msg = utf8.decode(dg.data);
      if (msg.startsWith('ANZEIL_DISCOVER_V1')) {
        final reply = jsonEncode({
          'service': 'anzeil-crm',
          'port': liveServer.port,
          'url': 'http://127.0.0.1:${liveServer.port}',
          'device_token': 'udp-secret-token-999',
        });
        udp.send(utf8.encode(reply), dg.address, dg.port);
      }
    });

    final prevOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    final api = GranitesApiClient()..tunnelUrl = '';
    try {
      final ok = await api.autoDiscoverWifi(
        includeSubnetScan: false,
        udpPort: udp.port,
        includeLoopback: true,
      );
      expect(ok, isTrue);
      expect(api.serverUrl, 'http://127.0.0.1:${liveServer.port}');
      expect(api.deviceToken, 'udp-secret-token-999');
    } finally {
      api.dispose();
      HttpOverrides.global = prevOverrides;
      udp.close();
      await liveServer.close(force: true);
    }
  });

  testWidgets('BeginnerGuideScreen shows offline Wi-Fi connection steps and guide', (tester) async {
    final api = GranitesApiClient()..initialized = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAnzeilLightTheme(),
        home: BeginnerGuideScreen(api: api, initialTab: 0),
      ),
    );
    expect(find.text('Auto-Find on Wi-Fi'), findsOneWidget);
    expect(find.text('Start the Desktop App'), findsOneWidget);
    expect(find.text('Join the Same Wi-Fi Network'), findsOneWidget);

    await tester.tap(find.text('Beginner Guide'));
    await tester.pumpAndSettle();
    expect(find.text('Customize Names, Upload Logo & Modules'), findsOneWidget);
    api.dispose();
  });

  test('checkAppUpdate detects newer GitHub APK release and parses APK asset URL', () async {
    expect(GranitesApiClient.isNewerSemver('v2.0.1', '2.0.0'), isTrue);
    expect(GranitesApiClient.isNewerSemver('2.0.0', '2.0.0'), isFalse);

    final liveServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    liveServer.listen((HttpRequest req) async {
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode({
        'tag_name': 'v2.1.0',
        'html_url': 'https://github.com/anzeilworks-hash/granites-android/releases/tag/v2.1.0',
        'body': 'Wi-Fi auto update',
        'assets': [
          {
            'name': 'anzeil-crm-android.apk',
            'browser_download_url': 'https://github.com/anzeilworks-hash/granites-android/releases/download/v2.1.0/anzeil-crm-android.apk',
          }
        ],
      }));
      await req.response.close();
    });

    final prevOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    final api = GranitesApiClient();
    try {
      final res = await api.checkAppUpdate(
        overrideApiUrl: 'http://127.0.0.1:${liveServer.port}/releases/latest',
      );
      expect(res['update_available'], isTrue);
      expect(res['latest_version'], '2.1.0');
      expect((res['download_url'] as String).endsWith('.apk'), isTrue);
    } finally {
      api.dispose();
      HttpOverrides.global = prevOverrides;
      await liveServer.close(force: true);
    }
  });
}

class _FakeGodownApiClient extends GranitesApiClient {
  @override
  Future<dynamic> callMethod(String method, [Map<String, dynamic>? params]) async {
    return {
      'items': [
        {
          'name': 'GS-001',
          'item_name': 'Black Galaxy Slab',
          'sku_code': 'BG-20',
          'category': 'Granite',
          'godown_location': 'Bay A',
          'quantity': 5,
          'reorder_level': 15,
          'unit': 'Slabs',
          'rate': 420,
          'other_details': [
            {'detail_name': 'Quarry', 'detail_value': 'Ongole'},
          ],
        }
      ],
      'summary': {'total_skus': 1, 'low_stock_count': 1},
      'categories': ['Granite', 'Ceramic Tile'],
    };
  }
}
