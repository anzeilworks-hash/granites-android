import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'secure_prefs.dart';

bool isAllowedLocalHttpHost(String host) {
  final h = host.trim().toLowerCase();
  if (h.isEmpty) return false;
  if (h == '127.0.0.1' || h == 'localhost' || h == '10.0.2.2') {
    return true;
  }
  if (h.startsWith('192.168.') || h.startsWith('10.')) {
    return true;
  }
  if (RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(h)) {
    return true;
  }
  return RegExp(r'^100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\.').hasMatch(h);
}

bool isValidServerUri(Uri? uri) {
  if (uri == null || uri.host.isEmpty) return false;
  if (uri.scheme == 'https') return true;
  if (uri.scheme == 'http') return isAllowedLocalHttpHost(uri.host);
  return false;
}

class WirelessEndpoint {
  final String label;
  final String url;
  final int priority;
  const WirelessEndpoint(this.label, this.url, {this.priority = 50});
}

class GranitesApiClient extends ChangeNotifier {
  static const String defaultDeviceToken = String.fromEnvironment(
    'GRANITES_DEVICE_TOKEN',
    defaultValue: '',
  );
  static const String defaultTunnelUrl = String.fromEnvironment(
    'GRANITES_TUNNEL_URL',
    defaultValue: 'https://man-auckland-institutes-assessed.trycloudflare.com',
  );
  static const String defaultLanUrl = 'http://192.168.29.176:8010';
  static const String defaultTailscaleUrl = 'http://100.85.129.40:8010';
  static const String defaultUsbUrl = 'http://127.0.0.1:8010';

  bool isDark = true;
  bool initialized = false;
  bool discovering = false;
  bool enableAutoUdp = true;
  String wifiDiscoveryNote = '';

  String serverUrl = defaultLanUrl;
  String transportLabel = 'Wi-Fi LAN';
  int? latencyMs;
  bool serverReachable = false;

  String tunnelUrl = defaultTunnelUrl;
  String deviceToken = defaultDeviceToken;
  String? customUrl;
  String? discoveredLanUrl;

  String sessionId = '';
  String userFullName = '';
  String userEmail = '';

  String companyName = 'Granites 24/7';
  String crmName = 'Granites 24/7 CRM';
  String erpName = 'Granites 24/7 ERP';
  String godownLabel = 'Godown';
  bool hasCustomLogo = false;
  int brandVersion = 0;
  Map<String, bool> moduleEnabled = {
    'crm': true,
    'godown': true,
    'erp': true,
    'workforce': true,
  };

  bool get isLoggedIn => sessionId.isNotEmpty && sessionId != 'Guest';

  final HttpClient _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 5);

  List<WirelessEndpoint> get endpoints {
    return <WirelessEndpoint>[
      if (customUrl != null && customUrl!.trim().isNotEmpty)
        WirelessEndpoint('Custom Server', _cleanUrl(customUrl!), priority: 0),
      if (discoveredLanUrl != null && discoveredLanUrl!.trim().isNotEmpty)
        WirelessEndpoint('Wi-Fi Auto-Discovered', _cleanUrl(discoveredLanUrl!), priority: 1),
      const WirelessEndpoint('Wi-Fi LAN', defaultLanUrl, priority: 2),
      const WirelessEndpoint('Tailscale VPN', defaultTailscaleUrl, priority: 3),
      if (tunnelUrl.trim().isNotEmpty)
        WirelessEndpoint('Cloudflare HTTPS', _cleanUrl(tunnelUrl), priority: 4),
      const WirelessEndpoint('USB ADB', defaultUsbUrl, priority: 5),
    ];
  }

  static String _cleanUrl(String raw) {
    return raw.trim().replaceAll(RegExp(r'/+$'), '');
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    isDark = (prefs.getString('theme') ?? 'dark') != 'light';

    // Migrate any legacy plaintext tokens from SharedPreferences to KeyStore SecurePrefs
    final legacySid = prefs.getString('sid');
    final secureSid = await SecurePrefs.read('sid');
    if ((secureSid == null || secureSid.isEmpty) &&
        legacySid != null &&
        legacySid.isNotEmpty) {
      await SecurePrefs.write('sid', legacySid);
      await prefs.remove('sid');
      sessionId = legacySid;
    } else {
      if (legacySid != null) await prefs.remove('sid');
      sessionId = secureSid ?? '';
    }

    final legacyToken = prefs.getString('device_token');
    final secureToken = await SecurePrefs.read('device_token');
    if ((secureToken == null || secureToken.isEmpty) &&
        legacyToken != null &&
        legacyToken.isNotEmpty) {
      await SecurePrefs.write('device_token', legacyToken);
      await prefs.remove('device_token');
      deviceToken = legacyToken;
    } else {
      if (legacyToken != null) await prefs.remove('device_token');
      if (secureToken != null && secureToken.isNotEmpty) {
        deviceToken = secureToken;
      }
    }

    userFullName = prefs.getString('full_name') ?? '';
    userEmail = prefs.getString('user_email') ?? '';
    customUrl = prefs.getString('custom_url');
    discoveredLanUrl = prefs.getString('discovered_lan_url');
    androidUpdateRepo = prefs.getString('android_update_repo') ?? androidUpdateRepo;
    final savedTunnel = prefs.getString('tunnel_url');
    if (savedTunnel != null && savedTunnel.startsWith('https://')) {
      tunnelUrl = savedTunnel;
    }
    final savedServer = prefs.getString('server_url');
    if (savedServer != null && savedServer.isNotEmpty) {
      serverUrl = savedServer;
      transportLabel = _labelForUrl(savedServer);
    }
    initialized = true;
    notifyListeners();

    await smartDiscover();
    if (isLoggedIn) {
      await verifySession();
    }
  }

  Future<void> setTheme(bool dark) async {
    isDark = dark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme', dark ? 'dark' : 'light');
    notifyListeners();
  }

  Future<void> setCustomServer(String url, {String? newDeviceToken}) async {
    final cleaned = _cleanUrl(url);
    final prefs = await SharedPreferences.getInstance();
    if (cleaned.isEmpty) {
      customUrl = null;
      await prefs.remove('custom_url');
    } else {
      final parsed = Uri.tryParse(cleaned);
      if (!isValidServerUri(parsed)) {
        throw ArgumentError(
          'Server URL must use HTTPS for public hosts or HTTP only on local/Tailscale IPs.',
        );
      }
      customUrl = cleaned;
      serverUrl = cleaned;
      transportLabel = _labelForUrl(cleaned);
      await prefs.setString('custom_url', cleaned);
      await prefs.setString('server_url', cleaned);
    }
    if (newDeviceToken != null && newDeviceToken.trim().isNotEmpty) {
      deviceToken = newDeviceToken.trim();
      await SecurePrefs.write('device_token', deviceToken);
    }
    notifyListeners();
    await smartDiscover(preferUrl: cleaned.isNotEmpty ? cleaned : null);
  }

  String _labelForUrl(String url) {
    final host = Uri.tryParse(url)?.host ?? url;
    if (host.startsWith('192.168.') || host.startsWith('10.') || RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(host)) {
      return 'Wi-Fi LAN';
    }
    if (RegExp(r'^100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\.').hasMatch(host)) {
      return 'Tailscale VPN';
    }
    if (url.startsWith('https://') && url.contains('trycloudflare.com')) {
      return 'Cloudflare HTTPS';
    }
    if (host == '127.0.0.1' || host == 'localhost' || host == '10.0.2.2') {
      return 'USB ADB';
    }
    return 'Custom HTTPS';
  }

  Future<bool>? _discoverInFlight;
  int _discoverEpoch = 0;

  /// Probes all valid transports concurrently and picks the preferred reachable endpoint.
  Future<bool> smartDiscover({String? preferUrl, bool silent = false}) {
    final cleanPrefer = preferUrl != null ? _cleanUrl(preferUrl) : null;
    if (cleanPrefer != null && cleanPrefer.isNotEmpty) {
      _discoverEpoch++;
      final epoch = _discoverEpoch;
      final future = _runRaceDiscover(preferUrl: cleanPrefer, silent: silent, epoch: epoch)
          .whenComplete(() {
        if (_discoverEpoch == epoch) _discoverInFlight = null;
      });
      _discoverInFlight = future;
      return future;
    }

    final active = _discoverInFlight;
    if (active != null) return active;

    final epoch = ++_discoverEpoch;
    final future = _runRaceDiscover(silent: silent, epoch: epoch).whenComplete(() {
      if (_discoverEpoch == epoch) _discoverInFlight = null;
    });
    _discoverInFlight = future;
    return future;
  }

  Future<bool> _runRaceDiscover({
    String? preferUrl,
    bool silent = false,
    required int epoch,
  }) async {
    if (!silent) {
      discovering = true;
      notifyListeners();
    }

    final candidates = <WirelessEndpoint>[
      if (preferUrl != null && preferUrl.isNotEmpty)
        WirelessEndpoint(_labelForUrl(preferUrl), preferUrl, priority: -1),
      ...endpoints,
    ];

    final seen = <String>{};
    final unique = <WirelessEndpoint>[];
    for (final ep in candidates) {
      if (seen.add(ep.url) && isValidServerUri(Uri.tryParse(ep.url))) {
        unique.add(ep);
      }
    }

    if (unique.isEmpty) {
      if (epoch == _discoverEpoch) {
        serverReachable = false;
        latencyMs = null;
        discovering = false;
        notifyListeners();
      }
      return false;
    }

    final completer = Completer<bool>();
    final successes = <(WirelessEndpoint, int)>[];
    var remaining = unique.length;
    Timer? graceTimer;

    void pickBestAndFinish() {
      graceTimer?.cancel();
      if (completer.isCompleted) return;
      if (epoch != _discoverEpoch) {
        completer.complete(serverReachable);
        return;
      }
      if (successes.isEmpty) {
        serverReachable = false;
        latencyMs = null;
        discovering = false;
        notifyListeners();
        completer.complete(false);
        return;
      }
      successes.sort((a, b) => a.$1.priority.compareTo(b.$1.priority));
      final winner = successes.first;
      serverUrl = winner.$1.url;
      transportLabel = winner.$1.label;
      latencyMs = winner.$2;
      serverReachable = true;
      discovering = false;
      SharedPreferences.getInstance().then((prefs) => prefs.setString('server_url', serverUrl));
      notifyListeners();
      unawaited(refreshBrandManifest());
      completer.complete(true);
    }

    for (final ep in unique) {
      _pingUrl(ep.url).then((ms) {
        if (completer.isCompleted) return;
        remaining--;
        if (ms != null) {
          successes.add((ep, ms));
          // Only short-circuit immediately if there's no explicit preferUrl override
          // OR if the explicit preferUrl itself answered.
          final isPreferredHit = preferUrl != null && ep.url == preferUrl;
          final isAutoLanHit = preferUrl == null && ep.priority <= 2;
          if (isPreferredHit || isAutoLanHit) {
            pickBestAndFinish();
            return;
          }
          graceTimer ??= Timer(const Duration(milliseconds: 350), pickBestAndFinish);
        }
        if (remaining <= 0) {
          pickBestAndFinish();
        }
      });
    }

    final ok = await completer.future;
    if (!ok && preferUrl == null && enableAutoUdp && epoch == _discoverEpoch) {
      return autoDiscoverWifi(silent: silent, includeSubnetScan: false);
    }
    return ok;
  }

  /// Sends UDP broadcast ("ANZEIL_DISCOVER_V1") on port 8019 and optionally scans local Wi-Fi /24 subnets.
  Future<bool> autoDiscoverWifi({
    bool silent = false,
    bool includeSubnetScan = true,
    int udpPort = 8019,
    bool includeLoopback = false,
  }) async {
    if (!silent) {
      discovering = true;
      wifiDiscoveryNote = 'Scanning Wi-Fi for Anzeilworks / Granites server...';
      notifyListeners();
    }

    try {
      final udpHit = await _discoverViaUdpBroadcast(
        udpPort: udpPort,
        includeLoopback: includeLoopback,
      );
      if (udpHit != null) {
        final ms = await _pingUrl(udpHit);
        if (ms != null) {
          await _applyDiscoveredLan(udpHit, ms, note: 'Connected via Wi-Fi Auto-Discovery ($udpHit)');
          return true;
        }
      }

      if (includeSubnetScan) {
        if (!silent) {
          wifiDiscoveryNote = 'Scanning Wi-Fi subnet (port 8010)...';
          notifyListeners();
        }
        final scanHit = await _discoverLocalWifiSubnet();
        if (scanHit != null) {
          await _applyDiscoveredLan(
            scanHit.$1,
            scanHit.$2,
            note: 'Found server on Wi-Fi subnet (${scanHit.$1})',
          );
          return true;
        }
      }
    } catch (_) {}

    if (!silent) {
      wifiDiscoveryNote = 'No local server answered on Wi-Fi. Tap Connect Steps or enter URL manually.';
      discovering = false;
      notifyListeners();
    }
    return false;
  }

  Future<void> _applyDiscoveredLan(String url, int ms, {required String note}) async {
    final cleaned = _cleanUrl(url);
    discoveredLanUrl = cleaned;
    serverUrl = cleaned;
    transportLabel = 'Wi-Fi Auto';
    latencyMs = ms;
    serverReachable = true;
    discovering = false;
    wifiDiscoveryNote = note;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('discovered_lan_url', cleaned);
    await prefs.setString('server_url', cleaned);
    notifyListeners();
    unawaited(refreshBrandManifest());
  }

  Future<String?> _discoverViaUdpBroadcast({
    int udpPort = 8019,
    bool includeLoopback = false,
  }) async {
    RawDatagramSocket? sock;
    try {
      sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      sock.broadcastEnabled = true;

      final targets = <InternetAddress>{
        InternetAddress('255.255.255.255'),
        if (includeLoopback) InternetAddress.loopbackIPv4,
      };
      try {
        final ifaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
        for (final iface in ifaces) {
          for (final addr in iface.addresses) {
            if (!addr.isLoopback && isAllowedLocalHttpHost(addr.address)) {
              final parts = addr.address.split('.');
              if (parts.length == 4) {
                targets.add(InternetAddress('${parts[0]}.${parts[1]}.${parts[2]}.255'));
              }
            }
          }
        }
      } catch (_) {}

      final msg = utf8.encode('ANZEIL_DISCOVER_V1');
      final completer = Completer<String?>();
      Timer(const Duration(milliseconds: 900), () {
        if (!completer.isCompleted) completer.complete(null);
      });

      sock.listen((event) {
        if (event != RawSocketEvent.read) return;
        final dg = sock?.receive();
        if (dg == null) return;
        try {
          final parsed = jsonDecode(utf8.decode(dg.data));
          if (parsed is Map && parsed['service'] == 'anzeil-crm') {
            final tok = (parsed['device_token'] ?? '').toString().trim();
            if (tok.isNotEmpty) {
              deviceToken = tok;
              unawaited(SecurePrefs.write('device_token', tok));
            }
            final candidates = <String>[
              if (parsed['url'] != null) parsed['url'].toString(),
              if (parsed['urls'] is List) ...(parsed['urls'] as List).map((e) => e.toString()),
              'http://${dg.address.address}:${parsed['port'] ?? 8010}',
            ];
            for (final cand in candidates) {
              final cleaned = _cleanUrl(cand);
              final uri = Uri.tryParse(cleaned);
              if (isValidServerUri(uri) && isAllowedLocalHttpHost(uri!.host)) {
                if (!completer.isCompleted) completer.complete(cleaned);
                return;
              }
            }
          }
        } catch (_) {}
      });

      for (final target in targets) {
        sock.send(msg, target, udpPort);
      }
      return await completer.future;
    } catch (_) {
      return null;
    } finally {
      sock?.close();
    }
  }

  Future<(String, int)?> _discoverLocalWifiSubnet() async {
    try {
      final ifaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
      final prefixes = <String>{};
      final ownIps = <String>{};
      for (final iface in ifaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && isAllowedLocalHttpHost(addr.address)) {
            ownIps.add(addr.address);
            final parts = addr.address.split('.');
            if (parts.length == 4) {
              prefixes.add('${parts[0]}.${parts[1]}.${parts[2]}');
            }
          }
        }
      }
      if (prefixes.isEmpty) return null;

      final targets = <String>[];
      for (final p in prefixes) {
        for (var i = 1; i <= 254; i++) {
          final ip = '$p.$i';
          if (!ownIps.contains(ip)) {
            targets.add('http://$ip:8010');
          }
        }
      }

      const batchSize = 32;
      for (var i = 0; i < targets.length; i += batchSize) {
        final slice = targets.skip(i).take(batchSize).toList();
        final hits = await Future.wait(
          slice.map((u) async {
            final ms = await _pingUrl(u, timeoutMs: 450);
            return ms != null ? (u, ms) : null;
          }),
        );
        for (final h in hits) {
          if (h != null) return h;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<int?> _pingUrl(String baseUrl, {int timeoutMs = 2500}) async {
    final uri = Uri.tryParse('$baseUrl/api/method/ping');
    if (!isValidServerUri(uri)) return null;
    final sw = Stopwatch()..start();
    final client = HttpClient()..connectionTimeout = Duration(milliseconds: timeoutMs);
    try {
      final req = await client.getUrl(uri!).timeout(Duration(milliseconds: timeoutMs));
      req.headers.set('Accept', 'application/json');
      if (deviceToken.isNotEmpty) {
        req.headers.set('X-Granites-Device-Token', deviceToken);
      }
      final resp = await req.close().timeout(Duration(milliseconds: timeoutMs));
      final body = await utf8.decodeStream(resp).timeout(const Duration(milliseconds: 1500));
      sw.stop();
      if (resp.statusCode != 200) return null;
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['message'] == 'pong') {
        return sw.elapsedMilliseconds;
      }
    } catch (_) {
    } finally {
      client.close(force: true);
    }
    return null;
  }

  Future<void> refreshBrandManifest() async {
    try {
      final uri = Uri.tryParse('$serverUrl/api/brand/manifest');
      if (!isValidServerUri(uri)) return;
      final req = await _http.getUrl(uri!).timeout(const Duration(seconds: 4));
      req.headers.set('Accept', 'application/json');
      if (deviceToken.isNotEmpty) {
        req.headers.set('X-Granites-Device-Token', deviceToken);
      }
      final resp = await req.close().timeout(const Duration(seconds: 4));
      final body = await utf8.decodeStream(resp);
      if (resp.statusCode != 200) return;
      final decoded = jsonDecode(body);
      final msg = decoded is Map ? decoded['message'] : null;
      if (msg is Map) {
        companyName = (msg['company_name'] ?? companyName).toString();
        crmName = (msg['crm_name'] ?? crmName).toString();
        erpName = (msg['erp_name'] ?? erpName).toString();
        godownLabel = (msg['godown_label'] ?? godownLabel).toString();
        hasCustomLogo = msg['has_custom_logo'] == true;
        final mods = msg['modules'];
        if (mods is Map) {
          moduleEnabled = {
            'crm': mods['crm'] != false,
            'godown': mods['godown'] != false,
            'erp': mods['erp'] != false,
            'workforce': mods['workforce'] != false,
          };
        }
        brandVersion++;
        notifyListeners();
      }
    } catch (_) {}
  }

  static const String currentAppVersion = '2.0.0';
  String androidUpdateRepo = 'anzeilworks-hash/granites-android';

  static bool isNewerSemver(String latest, String current) {
    List<int> parse(String s) => s
        .trim()
        .replaceFirst(RegExp(r'^v', caseSensitive: false), '')
        .split('-')
        .first
        .split('.')
        .map((p) => int.tryParse(p) ?? 0)
        .toList();
    final a = parse(latest);
    final b = parse(current);
    for (var i = 0; i < 3; i++) {
      final va = i < a.length ? a[i] : 0;
      final vb = i < b.length ? b[i] : 0;
      if (va > vb) return true;
      if (va < vb) return false;
    }
    return false;
  }

  Future<void> setAndroidUpdateRepo(String repo) async {
    final cleaned = repo.trim();
    if (!RegExp(r'^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$').hasMatch(cleaned)) {
      throw ArgumentError('Repo must match owner/repo');
    }
    androidUpdateRepo = cleaned;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('android_update_repo', cleaned);
    notifyListeners();
  }

  Future<Map<String, dynamic>> checkAppUpdate({String? overrideApiUrl}) async {
    final apiUrl = overrideApiUrl ??
        'https://api.github.com/repos/$androidUpdateRepo/releases/latest';
    final uri = Uri.parse(apiUrl);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 6));
      req.headers.set('Accept', 'application/vnd.github+json');
      req.headers.set('User-Agent', 'Anzeilworks-Mobile/$currentAppVersion');
      final resp = await req.close().timeout(const Duration(seconds: 6));
      final body = await utf8.decodeStream(resp);
      if (resp.statusCode == 404) {
        return {
          'current_version': currentAppVersion,
          'update_available': false,
          'error': 'No GitHub release published yet for $androidUpdateRepo',
        };
      }
      if (resp.statusCode != 200) {
        return {
          'current_version': currentAppVersion,
          'update_available': false,
          'error': 'GitHub API HTTP ${resp.statusCode}',
        };
      }
      final rel = jsonDecode(body) as Map;
      final tag = (rel['tag_name'] ?? currentAppVersion).toString();
      final assets = (rel['assets'] as List? ?? []).cast<Map>();
      Map? apkAsset;
      for (final a in assets) {
        final name = (a['name'] ?? '').toString().toLowerCase();
        if (name.endsWith('.apk')) {
          apkAsset = a;
          break;
        }
      }
      final dlUrl = (apkAsset?['browser_download_url'] ?? '').toString();
      final newer = isNewerSemver(tag, currentAppVersion) && dlUrl.startsWith('https://');
      return {
        'current_version': currentAppVersion,
        'latest_version': tag.replaceFirst(RegExp(r'^v', caseSensitive: false), ''),
        'update_available': newer,
        'download_url': dlUrl,
        'release_url': (rel['html_url'] ?? '').toString(),
        'notes': (rel['body'] ?? '').toString(),
      };
    } catch (e) {
      return {
        'current_version': currentAppVersion,
        'update_available': false,
        'error': e.toString(),
      };
    } finally {
      client.close(force: true);
    }
  }

  Future<void> verifySession() async {
    try {
      final user = await callMethod('frappe.auth.get_logged_user');
      if (user == null || user == 'Guest') {
        await clearSession();
      } else {
        userEmail = user.toString();
        unawaited(_refreshTunnelFromInfra());
        unawaited(refreshBrandManifest());
      }
    } catch (_) {}
  }

  Future<void> _refreshTunnelFromInfra() async {
    try {
      final infra = await callMethod('granites_crm.api.infra.get_infra_status');
      if (infra is Map && infra['wireless'] is Map) {
        final tUrl = (infra['wireless']['tunnel_url'] ?? '').toString();
        if (tUrl.startsWith('https://') && tUrl != tunnelUrl) {
          tunnelUrl = tUrl;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('tunnel_url', tUrl);
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  Future<T> _executeWithFailover<T>(Future<T> Function() op) async {
    try {
      return await op();
    } on SocketException {
      if (await smartDiscover(silent: true)) return await op();
      rethrow;
    } on TimeoutException {
      if (await smartDiscover(silent: true)) return await op();
      rethrow;
    } on HandshakeException {
      if (await smartDiscover(silent: true)) return await op();
      rethrow;
    }
  }

  Future<void> login(String usr, String pwd) {
    return _executeWithFailover(() => _loginAttempt(usr, pwd));
  }

  Future<void> _loginAttempt(String usr, String pwd) async {
    if (!serverReachable) {
      await smartDiscover(silent: true);
    }
    final uri = Uri.parse('$serverUrl/api/method/login');
    final req = await _http.postUrl(uri).timeout(const Duration(seconds: 8));
    req.headers.contentType = ContentType('application', 'x-www-form-urlencoded');
    req.headers.set('Accept', 'application/json');
    if (deviceToken.isNotEmpty) {
      req.headers.set('X-Granites-Device-Token', deviceToken);
    }
    req.write(Uri(queryParameters: {'usr': usr.trim(), 'pwd': pwd}).query);

    final resp = await req.close().timeout(const Duration(seconds: 8));
    final bodyStr = await utf8.decodeStream(resp);
    dynamic decoded;
    try {
      decoded = jsonDecode(bodyStr);
    } catch (_) {
      throw Exception('Login failed (${resp.statusCode})');
    }

    if (resp.statusCode != 200) {
      final msg = decoded is Map ? (decoded['message'] ?? 'Login failed') : 'Login failed';
      throw Exception(msg.toString());
    }

    String sid = '';
    for (final c in resp.cookies) {
      if (c.name == 'sid' && c.value != 'Guest') {
        sid = c.value;
      }
    }
    if (sid.isEmpty) {
      throw Exception('Session cookie not returned by server');
    }

    sessionId = sid;
    userEmail = usr.trim();
    userFullName = decoded is Map ? (decoded['full_name']?.toString() ?? usr.trim()) : usr.trim();
    await SecurePrefs.write('sid', sessionId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('full_name', userFullName);
    await prefs.setString('user_email', userEmail);
    notifyListeners();

    unawaited(_refreshTunnelFromInfra());
    unawaited(refreshBrandManifest());
  }

  Future<void> clearSession() async {
    sessionId = '';
    userFullName = '';
    userEmail = '';
    await SecurePrefs.delete('sid');
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('sid');
    await prefs.remove('full_name');
    await prefs.remove('user_email');
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await callMethod('logout');
    } catch (_) {}
    await clearSession();
  }

  /// Calls a Frappe RPC method and silently fails over across networks (Wi-Fi <-> 5G/Tailscale) on transport drop.
  Future<dynamic> callMethod(String method, [Map<String, dynamic>? params]) {
    return _executeWithFailover(() => _callOnce(method, params));
  }

  Future<dynamic> _callOnce(String method, [Map<String, dynamic>? params]) async {
    final uri = Uri.parse('$serverUrl/api/method/$method');
    final req = await _http.postUrl(uri).timeout(const Duration(seconds: 10));
    req.headers.contentType = ContentType.json;
    req.headers.set('Accept', 'application/json');
    if (sessionId.isNotEmpty) {
      req.headers.set('Cookie', 'sid=$sessionId');
    }
    if (deviceToken.isNotEmpty) {
      req.headers.set('X-Granites-Device-Token', deviceToken);
    }
    req.write(jsonEncode(params ?? {}));

    final resp = await req.close().timeout(const Duration(seconds: 12));
    final bodyStr = await utf8.decodeStream(resp);
    dynamic decoded;
    try {
      decoded = jsonDecode(bodyStr);
    } catch (_) {
      throw Exception('HTTP ${resp.statusCode}: Non-JSON response from $serverUrl');
    }

    if (resp.statusCode == 401 || resp.statusCode == 403) {
      if (decoded is Map &&
          (decoded['exc_type'] == 'AuthenticationError' ||
              decoded['session_expired'] == 1)) {
        await clearSession();
      }
      final err = decoded is Map
          ? (decoded['exception'] ?? decoded['message'] ?? 'Permission denied')
          : 'Unauthorized';
      throw Exception(err.toString());
    }

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      String msg = 'Request failed (${resp.statusCode})';
      if (decoded is Map) {
        msg = (decoded['exception'] ?? decoded['message'] ?? msg).toString();
      }
      throw Exception(msg);
    }

    if (decoded is Map && decoded.containsKey('message')) {
      return decoded['message'];
    }
    return decoded;
  }

  @override
  void dispose() {
    _http.close(force: true);
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> getList(
    String doctype, {
    List<String>? fields,
    String orderBy = 'modified desc',
    int limit = 50,
  }) async {
    final res = await callMethod('frappe.client.get_list', {
      'doctype': doctype,
      'fields': fields ?? ['name'],
      'order_by': orderBy,
      'limit_page_length': limit,
    });
    if (res is List) {
      return res.cast<Map<String, dynamic>>();
    }
    return [];
  }
}
