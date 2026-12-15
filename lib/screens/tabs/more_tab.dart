import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_client.dart';
import '../../theme/anzeil_theme.dart';
import '../beginner_guide_screen.dart';
import '../setup_wizard_screen.dart';
import '../web_portal_screen.dart';

class MoreTab extends StatefulWidget {
  final GranitesApiClient api;
  const MoreTab({super.key, required this.api});

  @override
  State<MoreTab> createState() => _MoreTabState();
}

class _MoreTabState extends State<MoreTab> {
  bool _loading = false;
  bool _demoEnabled = false;
  String? _error;
  Map<String, dynamic> _automation = {};
  Map<String, dynamic> _infra = {};
  Map<String, dynamic>? _appUpdate;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Future.wait([
        widget.api.callMethod('granites_crm.api.demo.get_demo_status'),
        widget.api.callMethod('granites_crm.api.infra.get_infra_status'),
        widget.api.callMethod('granites_crm.api.automation.get_automation_overview'),
      ]);
      if (!mounted) return;
      setState(() {
        _demoEnabled = (res[0] as Map?)?['enabled'] == true;
        _infra = Map<String, dynamic>.from((res[1] as Map?) ?? {});
        _automation = Map<String, dynamic>.from((res[2] as Map?) ?? {});
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleDemo(bool nextVal) async {
    setState(() => _loading = true);
    try {
      final res = await widget.api.callMethod('granites_crm.api.demo.toggle_demo_mode', {'enabled': nextVal ? 1 : 0});
      if (mounted) {
        setState(() => _demoEnabled = (res as Map?)?['enabled'] == true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_demoEnabled ? 'Demo Data Enabled' : 'Demo Data Cleared')),
        );
      }
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _runAuto(String method, String msg) async {
    try {
      await widget.api.callMethod(method);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _checkUpdatesSheet() async {
    final messenger = ScaffoldMessenger.of(context);
    final res = await widget.api.checkAppUpdate();
    if (!mounted) return;
    setState(() => _appUpdate = res);
    if (res['update_available'] == true) {
      final dl = res['download_url']?.toString() ?? '';
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Theme.of(ctx).cardColor,
          title: Text('Update Available: v${res['latest_version']}'),
          content: Text(
            (res['notes']?.toString().trim().isNotEmpty == true)
                ? res['notes'].toString()
                : 'A new Android APK release was published on GitHub. Download & install to update.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Later')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AnzeilColors.signal, foregroundColor: AnzeilColors.ink),
              onPressed: () {
                Navigator.pop(ctx);
                if (dl.isNotEmpty) {
                  launchUrl(Uri.parse(dl), mode: LaunchMode.externalApplication);
                }
              },
              child: const Text('Download APK'),
            ),
          ],
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(content: Text(res['error']?.toString() ?? 'App is up to date (v${GranitesApiClient.currentAppVersion})')),
      );
    }
  }

  Future<void> _openWirelessSheet() async {
    final urlCtrl = TextEditingController(text: widget.api.customUrl ?? widget.api.serverUrl);
    final tokenCtrl = TextEditingController(text: widget.api.deviceToken);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        String? localErr;
        return StatefulBuilder(
          builder: (ctx, setS) => Padding(
            padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Wireless & Cross-Network Access', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(
                    'Same Wi-Fi uses LAN, remote 4G/5G uses Tailscale or Cloudflare HTTPS (protected by Device Token).',
                    style: TextStyle(fontSize: 12.5, color: AnzeilColors.muted(ctx)),
                  ),
                  const SizedBox(height: 12),
                  ...widget.api.endpoints.map(
                    (ep) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        ep.url == widget.api.serverUrl ? Icons.check_circle : Icons.circle_outlined,
                        color: AnzeilColors.signalText(ctx),
                      ),
                      title: Text(ep.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(ep.url, style: const TextStyle(fontSize: 12)),
                      onTap: () async {
                        Navigator.pop(ctx);
                        await widget.api.smartDiscover(preferUrl: ep.url);
                        _load();
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'Custom URL')),
                  const SizedBox(height: 10),
                  TextField(controller: tokenCtrl, decoration: const InputDecoration(labelText: 'Device Security Token')),
                  if (localErr != null) ...[
                    const SizedBox(height: 8),
                    Text(localErr!, style: TextStyle(fontSize: 12, color: AnzeilColors.redText(ctx))),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AnzeilColors.signal,
                        foregroundColor: AnzeilColors.ink,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () async {
                        try {
                          await widget.api.setCustomServer(urlCtrl.text, newDeviceToken: tokenCtrl.text);
                          if (ctx.mounted) Navigator.pop(ctx);
                          _load();
                        } catch (e) {
                          setS(() => localErr = e.toString().replaceFirst('Invalid argument(s): ', ''));
                        }
                      },
                      child: const Text('Connect & Save', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    urlCtrl.dispose();
    tokenCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = (_infra['database'] as Map? ?? {});
    final redis = (_infra['redis'] as Map? ?? {});
    final n8n = (_automation['n8n'] as Map? ?? {});
    final dispatches = ((_automation['dispatches'] as List?) ?? []).cast<Map<String, dynamic>>();

    return RefreshIndicator(
      color: AnzeilColors.signal,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (_error != null) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AnzeilColors.red.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AnzeilColors.redText(context).withValues(alpha: 0.5)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, size: 18, color: AnzeilColors.redText(context)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Sync failed: $_error',
                      style: TextStyle(fontSize: 12, color: AnzeilColors.redText(context)),
                    ),
                  ),
                  TextButton(onPressed: _load, child: const Text('Retry')),
                ],
              ),
            ),
          ],
          _card(
            title: 'Wireless Network',
            trailing: Chip(
              label: Text(widget.api.transportLabel, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              backgroundColor: AnzeilColors.green.withValues(alpha: 0.16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${widget.api.serverUrl} · ${widget.api.latencyMs ?? '-'} ms', style: const TextStyle(fontSize: 12, fontFamily: 'monospace')),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AnzeilColors.signal,
                        foregroundColor: AnzeilColors.ink,
                        minimumSize: const Size(150, 48),
                      ),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final ok = await widget.api.autoDiscoverWifi();
                        if (!mounted) return;
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'Auto-connected via Wi-Fi to ${widget.api.serverUrl}'
                                  : 'No server answered on Wi-Fi scan. Check Connect Steps.',
                            ),
                          ),
                        );
                        if (ok) _load();
                      },
                      icon: const Icon(Icons.wifi_find, size: 17),
                      label: const Text('Auto-Find Wi-Fi', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(100, 48)),
                      onPressed: _openWirelessSheet,
                      child: const Text('Configure'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _card(
            title: 'Master Settings & Theme',
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Demo Data Mode', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Populate or clear realistic Granites 24/7 showcase data', style: TextStyle(fontSize: 12)),
                  value: _demoEnabled,
                  activeThumbColor: AnzeilColors.signal,
                  onChanged: _loading ? null : _toggleDemo,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Dark Theme', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Anzeilworks Ink dark workspace', style: TextStyle(fontSize: 12)),
                  value: widget.api.isDark,
                  activeThumbColor: AnzeilColors.signal,
                  onChanged: (v) => widget.api.setTheme(v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _card(
            title: 'WhatsApp, n8n, MariaDB & DPDP',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MariaDB: ${db['status'] ?? '-'} (${db['database'] ?? 'granites_ops'}) · Redis: ${redis['hit_rate_pct'] ?? 0}% · n8n: ${n8n['status'] ?? '-'}',
                  style: TextStyle(fontSize: 12, color: AnzeilColors.muted(context)),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                      onPressed: () => _runAuto('granites_crm.api.automation.run_booking_reminders_sweep', 'Booking reminders dispatched'),
                      child: const Text('Booking Reminders', style: TextStyle(fontSize: 12)),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                      onPressed: () => _runAuto('granites_crm.api.automation.run_low_stock_alert_sweep', 'Low stock check completed'),
                      child: const Text('Low Stock Alert', style: TextStyle(fontSize: 12)),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                      onPressed: () => _runAuto('granites_crm.api.automation.run_attendance_reminder_sweep', 'Attendance reminders sent'),
                      child: const Text('Attendance Remind', style: TextStyle(fontSize: 12)),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                      onPressed: () => _runAuto('granites_crm.api.automation.purge_expired_data', 'DPDP 90-day retention purge finished'),
                      child: const Text('DPDP 90d Purge', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
                if (dispatches.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Text('Recent WhatsApp Dispatches (Masked)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  ...dispatches.take(3).map(
                        (d) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            '• ${d['event_type']} (${d['recipient_masked']}): ${d['delivery_status']}',
                            style: TextStyle(fontSize: 12, color: AnzeilColors.muted(context)),
                          ),
                        ),
                      ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          _card(
            title: 'Setup Wizard, Guide & Web Portal',
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.tune, color: AnzeilColors.signalText(context)),
                  title: const Text('Setup Wizard (Names, Logo, Modules)'),
                  subtitle: const Text('Rename business, upload logo from phone & toggle modules', style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => SetupWizardScreen(api: widget.api)),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.menu_book_outlined, color: AnzeilColors.signalText(context)),
                  title: const Text('How to Connect & Beginner Guide'),
                  subtitle: const Text('Wi-Fi connection steps & <4-click walkthroughs', style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => BeginnerGuideScreen(
                        api: widget.api,
                        initialTab: 1,
                        onOpenServerPicker: _openWirelessSheet,
                      ),
                    ),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.web, color: AnzeilColors.signalText(context)),
                  title: const Text('Open Full Web CRM / Dashboard'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => WebPortalScreen(api: widget.api, initialPath: '/crm')),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.system_update_alt, color: AnzeilColors.signalText(context)),
                  title: Text(
                    _appUpdate?['update_available'] == true
                        ? 'App Update Available (v${_appUpdate!['latest_version']})'
                        : 'Check App Updates (v${GranitesApiClient.currentAppVersion})',
                  ),
                  subtitle: Text(
                    'GitHub Releases: ${widget.api.androidUpdateRepo}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _checkUpdatesSheet,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.language, color: AnzeilColors.signalText(context)),
                  title: const Text('Anzeilworks Website (anzeilworks.in)'),
                  trailing: const Icon(Icons.open_in_new, size: 17),
                  onTap: () => launchUrl(Uri.parse('https://anzeilworks.in/'), mode: LaunchMode.externalApplication),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.email_outlined, color: AnzeilColors.signalText(context)),
                  title: const Text('anzeilworks@gmail.com'),
                  onTap: () => launchUrl(Uri.parse('mailto:anzeilworks@gmail.com'), mode: LaunchMode.externalApplication),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.phone_outlined, color: AnzeilColors.signalText(context)),
                  title: const Text('+91 9492503693 · +91 9703245764'),
                  onTap: () => launchUrl(Uri.parse('tel:+919492503693'), mode: LaunchMode.externalApplication),
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.logout, color: AnzeilColors.redText(context)),
                  title: Text(
                    'Sign Out (${widget.api.userEmail})',
                    style: TextStyle(color: AnzeilColors.redText(context), fontWeight: FontWeight.w700),
                  ),
                  onTap: () => widget.api.logout(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required String title, required Widget child, Widget? trailing}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
