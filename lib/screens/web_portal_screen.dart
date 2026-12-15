import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../services/api_client.dart';
import '../theme/anzeil_theme.dart';

class WebPortalScreen extends StatefulWidget {
  final GranitesApiClient api;
  final String initialPath;
  final String title;

  const WebPortalScreen({
    super.key,
    required this.api,
    this.initialPath = '/crm',
    this.title = 'Full Web Portal',
  });

  @override
  State<WebPortalScreen> createState() => _WebPortalScreenState();
}

class _WebPortalScreenState extends State<WebPortalScreen> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _ready = false;

  Set<String> get _allowedHosts {
    final hosts = <String>{};
    final current = Uri.tryParse(widget.api.serverUrl)?.host;
    if (current != null && current.isNotEmpty) hosts.add(current.toLowerCase());
    for (final ep in widget.api.endpoints) {
      final h = Uri.tryParse(ep.url)?.host;
      if (h != null && h.isNotEmpty) hosts.add(h.toLowerCase());
    }
    return hosts;
  }

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AnzeilColors.ink)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onNavigationRequest: (req) async {
            final uri = Uri.tryParse(req.url);
            if (uri == null) return NavigationDecision.prevent;
            if (uri.scheme == 'about' || uri.scheme == 'blob' || uri.scheme == 'data') {
              return NavigationDecision.navigate;
            }
            if (!isValidServerUri(uri)) {
              if (uri.scheme == 'tel' || uri.scheme == 'mailto') {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
              return NavigationDecision.prevent;
            }
            final host = uri.host.toLowerCase();
            if (_allowedHosts.contains(host)) {
              return NavigationDecision.navigate;
            }
            await launchUrl(uri, mode: LaunchMode.externalApplication);
            return NavigationDecision.prevent;
          },
        ),
      );
    _initWeb();
  }

  Future<void> _initWeb() async {
    final baseUri = Uri.parse(widget.api.serverUrl);
    if (widget.api.sessionId.isNotEmpty) {
      try {
        final cm = WebViewCookieManager();
        await cm.setCookie(
          WebViewCookie(
            name: 'sid',
            value: widget.api.sessionId,
            domain: baseUri.host,
            path: '/',
          ),
        );
      } catch (_) {}
    }

    final headers = <String, String>{};
    if (widget.api.deviceToken.isNotEmpty) {
      headers['X-Granites-Device-Token'] = widget.api.deviceToken;
    }
    if (mounted) setState(() => _ready = true);
    await _controller.loadRequest(
      Uri.parse('${widget.api.serverUrl}${widget.initialPath}'),
      headers: headers,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).cardColor,
        title: Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Reload portal',
            icon: Icon(Icons.refresh_rounded, color: AnzeilColors.signalText(context)),
            onPressed: _ready ? () => _controller.reload() : null,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_progress < 100)
            LinearProgressIndicator(
              value: _progress / 100.0,
              minHeight: 2,
              color: AnzeilColors.signal,
            ),
          Expanded(
            child: _ready
                ? WebViewWidget(controller: _controller)
                : const Center(child: CircularProgressIndicator(color: AnzeilColors.signal)),
          ),
        ],
      ),
    );
  }
}
