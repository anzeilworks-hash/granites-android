import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_client.dart';
import '../theme/anzeil_theme.dart';
import 'beginner_guide_screen.dart';

class LoginScreen extends StatefulWidget {
  final GranitesApiClient api;
  const LoginScreen({super.key, required this.api});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usrCtrl = TextEditingController(text: '');
  final _pwdCtrl = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.api.userEmail.isNotEmpty) {
      _usrCtrl.text = widget.api.userEmail;
    }
  }

  @override
  void dispose() {
    _usrCtrl.dispose();
    _pwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_usrCtrl.text.trim().isEmpty || _pwdCtrl.text.isEmpty) {
      setState(() => _error = 'Enter username and password');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.api.login(_usrCtrl.text, _pwdCtrl.text);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openServerPicker() async {
    final customCtrl = TextEditingController(text: widget.api.serverUrl);
    final tokenCtrl = TextEditingController(text: widget.api.deviceToken);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        String? localErr;
        bool scanning = false;
        return StatefulBuilder(
          builder: (ctx, setS) => Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Connect to Desktop Server',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tap Auto-Find on Wi-Fi when on the same router as your computer, or enter your LAN / Tailscale / HTTPS URL.',
                    style: TextStyle(fontSize: 12.5, color: AnzeilColors.muted(ctx)),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AnzeilColors.signal,
                        foregroundColor: AnzeilColors.ink,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: scanning
                          ? null
                          : () async {
                              setS(() {
                                scanning = true;
                                localErr = null;
                              });
                              final ok = await widget.api.autoDiscoverWifi();
                              if (!ctx.mounted) return;
                              if (ok) {
                                Navigator.pop(ctx);
                              } else {
                                setS(() {
                                  scanning = false;
                                  localErr = 'Not found via Wi-Fi scan. Enter the server URL manually below.';
                                });
                              }
                            },
                      icon: scanning
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AnzeilColors.ink),
                            )
                          : const Icon(Icons.wifi_find),
                      label: Text(
                        scanning ? 'Scanning Wi-Fi...' : 'Auto-Find Server on Wi-Fi',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...widget.api.endpoints.map(
                    (ep) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        ep.url == widget.api.serverUrl
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: AnzeilColors.signalText(ctx),
                      ),
                      title: Text(ep.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(ep.url, style: const TextStyle(fontSize: 12)),
                      onTap: () {
                        Navigator.pop(ctx);
                        widget.api.smartDiscover(preferUrl: ep.url);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (localErr != null) ...[
                    Text(
                      localErr!,
                      style: TextStyle(fontSize: 12, color: AnzeilColors.redText(ctx)),
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextField(
                    controller: customCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Server URL (Wi-Fi LAN, Tailscale, or HTTPS)',
                      hintText: 'http://192.168.1.20:8010',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: tokenCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Pairing Device Token (optional on same Wi-Fi)',
                      hintText: 'Shown in Desktop Setup Wizard Step 4',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                          onPressed: () {
                            Navigator.pop(ctx);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => BeginnerGuideScreen(
                                  api: widget.api,
                                  initialTab: 0,
                                  onOpenServerPicker: _openServerPicker,
                                ),
                              ),
                            );
                          },
                          child: const Text('How to Connect'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AnzeilColors.signal,
                            foregroundColor: AnzeilColors.ink,
                            minimumSize: const Size.fromHeight(48),
                          ),
                          onPressed: () async {
                            try {
                              await widget.api.setCustomServer(
                                customCtrl.text,
                                newDeviceToken: tokenCtrl.text,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                            } catch (e) {
                              setS(() => localErr = e.toString().replaceFirst('Invalid argument(s): ', ''));
                            }
                          },
                          child: const Text('Connect', style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    customCtrl.dispose();
    tokenCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.api.isDark;
    final statusColor = widget.api.serverReachable
        ? AnzeilColors.greenText(context)
        : AnzeilColors.amberText(context);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Flexible(
                    child: Semantics(
                      button: true,
                      label: 'Change wireless server connection',
                      child: InkWell(
                        onTap: _openServerPicker,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 48),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: statusColor.withValues(alpha: 0.55),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                widget.api.discovering
                                    ? Icons.sync
                                    : widget.api.serverReachable
                                        ? Icons.wifi_rounded
                                        : Icons.wifi_off_rounded,
                                size: 16,
                                color: statusColor,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  widget.api.discovering
                                      ? 'Finding server...'
                                      : widget.api.serverReachable
                                          ? '${widget.api.transportLabel} · ${widget.api.latencyMs ?? 0}ms'
                                          : 'Server offline · Tap to switch',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'How to connect & Beginner Guide',
                    icon: const Icon(Icons.help_outline_rounded, size: 22),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BeginnerGuideScreen(
                          api: widget.api,
                          initialTab: 0,
                          onOpenServerPicker: _openServerPicker,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: isDark ? 'Switch to Light Theme' : 'Switch to Dark Theme',
                    icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, size: 22),
                    onPressed: () => widget.api.setTheme(!isDark),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Theme.of(context).dividerColor),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AnzeilColors.ink,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AnzeilColors.signal.withValues(alpha: 0.45),
                              ),
                            ),
                            child: widget.api.hasCustomLogo
                                ? Image.network(
                                    '${widget.api.serverUrl}/api/brand/logo?v=${widget.api.brandVersion}',
                                    height: 54,
                                    width: 54,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) =>
                                        Image.asset('assets/anzeil/badge-final.png', height: 54),
                                  )
                                : Image.asset('assets/anzeil/badge-final.png', height: 54),
                          ),
                          const SizedBox(height: 14),
                          Image.asset(
                            isDark
                                ? 'assets/anzeil/logo-primary-ink.png'
                                : 'assets/anzeil/logo-primary-chalk.png',
                            height: 22,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            widget.api.companyName == 'Granites 24/7'
                                ? 'Granites 24/7 Mobile'
                                : widget.api.crmName,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'CRM · Godown · ERP · Attendance · DPDP',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AnzeilColors.signalText(context),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 20),
                          TextField(
                            controller: _usrCtrl,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Username / Email',
                              hintText: 'e.g. manager@granites247.in',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _pwdCtrl,
                            obscureText: _obscure,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                tooltip: _obscure ? 'Show password' : 'Hide password',
                                icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                                onPressed: () => setState(() => _obscure = !_obscure),
                              ),
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              style: TextStyle(color: AnzeilColors.redText(context), fontSize: 12.5),
                              textAlign: TextAlign.center,
                            ),
                          ],
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AnzeilColors.signal,
                                foregroundColor: AnzeilColors.ink,
                                minimumSize: const Size.fromHeight(48),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: _loading ? null : _submit,
                              child: _loading
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: AnzeilColors.ink,
                                      ),
                                    )
                                  : const Text(
                                      'Sign In Wirelessly',
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextButton.icon(
                            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => BeginnerGuideScreen(
                                  api: widget.api,
                                  initialTab: 0,
                                  onOpenServerPicker: _openServerPicker,
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.wifi_find, size: 18),
                            label: Text(
                              widget.api.serverReachable
                                  ? 'Connection Steps & Beginner Guide'
                                  : 'How to Auto-Connect on Wi-Fi',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 6, left: 16, right: 16),
              child: Semantics(
                link: true,
                label: 'Visit Anzeilworks website',
                child: InkWell(
                  onTap: () => launchUrl(
                    Uri.parse('https://anzeilworks.in/'),
                    mode: LaunchMode.externalApplication,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'Made by Anzeilworks · anzeilworks.in',
                      style: TextStyle(fontSize: 12, color: AnzeilColors.muted(context)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
