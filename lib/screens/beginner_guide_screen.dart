import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../theme/anzeil_theme.dart';

class BeginnerGuideScreen extends StatefulWidget {
  final GranitesApiClient api;
  final int initialTab;
  final VoidCallback? onOpenServerPicker;

  const BeginnerGuideScreen({
    super.key,
    required this.api,
    this.initialTab = 0,
    this.onOpenServerPicker,
  });

  @override
  State<BeginnerGuideScreen> createState() => _BeginnerGuideScreenState();
}

class _BeginnerGuideScreenState extends State<BeginnerGuideScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool _scanning = false;
  Map<String, bool> _checklist = {};

  static const _offlineSteps = <Map<String, dynamic>>[
    {
      'id': 'step-setup-brand',
      'order': 1,
      'category': 'Setup',
      'clicks': '3 clicks',
      'title': 'Customize Names, Upload Logo & Modules',
      'summary':
          'Rename the app for your business, upload your logo from phone or PC, and switch modules on or off anytime.',
      'steps': [
        'Open More -> Setup Wizard (or Setup Wizard in the web app).',
        'Set your Company Name, CRM Title, ERP Name, and Inventory Label.',
        'Upload your PNG, JPG, WebP, or SVG logo.',
        'Turn individual modules & Demo Data ON or OFF and tap Save & Apply.',
      ],
    },
    {
      'id': 'step-godown-stock',
      'order': 2,
      'category': 'Inventory',
      'clicks': '2 clicks',
      'title': 'Add Godown Stock & Custom Detail Columns',
      'summary':
          'Track granite slabs, tiles, bay locations, reorder alerts, and attach any custom field like Quarry, Lot No, or Thickness.',
      'steps': [
        'Open the Godown tab and tap + Add Stock.',
        'Fill Item Name, SKU, Category, Location, Quantity, and Rate.',
        'Expand any item and tap Add Detail to create any Detail Name & Value.',
        'Use +1 and -1 buttons for instant floor stock updates.',
      ],
    },
    {
      'id': 'step-crm-pipeline',
      'order': 3,
      'category': 'Sales CRM',
      'clicks': '3 clicks',
      'title': 'Capture Leads & Track Deals',
      'summary': 'Add customer inquiries and track expected deal value in Indian Rupees.',
      'steps': [
        'On the CRM tab, tap + Add Lead to log a new walk-in or phone lead.',
        'Convert qualified leads to Deals and track expected revenue.',
      ],
    },
    {
      'id': 'step-erp-billing',
      'order': 4,
      'category': 'ERP & Billing',
      'clicks': '< 4 clicks',
      'title': 'Quotations -> Invoices & Quick Pay',
      'summary': 'Turn quotations into invoices and record payments quickly.',
      'steps': [
        'Open the ERP tab and choose Quotations, Orders, or Invoices.',
        'Tap Convert to Invoice on an approved quotation.',
        'Tap Quick Pay on unpaid invoices to mark them paid.',
      ],
    },
    {
      'id': 'step-workforce-att',
      'order': 5,
      'category': 'Workforce',
      'clicks': '1 click',
      'title': 'Employees & Daily Attendance',
      'summary': 'Mark attendance for active staff shifts with a single tap.',
      'steps': [
        'Open the Staff tab to view active shifts and today status.',
        'Tap Mark All Present or tap Present / Half Day / Absent per employee.',
      ],
    },
    {
      'id': 'step-dpdp-whatsapp',
      'order': 6,
      'category': 'DPDP & Alerts',
      'clicks': '2 clicks',
      'title': 'WhatsApp Alerts & DPDP Compliance',
      'summary': 'Trigger booking, low-stock, and attendance alerts protected by opt-in consent.',
      'steps': [
        'Open More -> WhatsApp, MariaDB/SQLite & DPDP to run sweeps.',
        'Use the Web Portal DPDP tab to grant/withdraw consent, export JSON, or erase PII.',
      ],
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this, initialIndex: widget.initialTab.clamp(0, 1));
    widget.api.addListener(_onApiChanged);
    _loadChecklist();
  }

  void _onApiChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.api.removeListener(_onApiChanged);
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadChecklist() async {
    if (!widget.api.isLoggedIn || !widget.api.serverReachable) return;
    try {
      final res = await widget.api.callMethod('anzeil.setup.get_guide');
      if (mounted && res is Map && res['checklist'] is Map) {
        setState(() {
          _checklist = (res['checklist'] as Map).map((k, v) => MapEntry(k.toString(), v == true));
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleCheck(String stepId, bool val) async {
    setState(() => _checklist[stepId] = val);
    if (!widget.api.isLoggedIn) return;
    try {
      await widget.api.callMethod('anzeil.setup.update_checklist', {
        'step_id': stepId,
        'completed': val ? 1 : 0,
      });
    } catch (_) {}
  }

  Future<void> _runAutoDiscover() async {
    setState(() => _scanning = true);
    final ok = await widget.api.autoDiscoverWifi();
    if (!mounted) return;
    setState(() => _scanning = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Connected automatically to ${widget.api.serverUrl}'
              : 'Could not find a server on local Wi-Fi automatically. Follow Steps 1-4 below.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final connected = widget.api.serverReachable;
    final doneCount = _offlineSteps.where((s) => _checklist[s['id']] == true).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Connect & Beginner Guide', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        backgroundColor: Theme.of(context).cardColor,
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: AnzeilColors.signal,
          labelColor: AnzeilColors.signalText(context),
          tabs: const [
            Tab(icon: Icon(Icons.wifi_find, size: 18), text: 'How to Connect'),
            Tab(icon: Icon(Icons.menu_book_outlined, size: 18), text: 'Beginner Guide'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: (connected ? AnzeilColors.green : AnzeilColors.amber).withValues(alpha: 0.55),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          connected ? Icons.check_circle : Icons.wifi_tethering,
                          color: connected ? AnzeilColors.greenText(context) : AnzeilColors.signalText(context),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            connected
                                ? 'Connected (${widget.api.transportLabel})'
                                : 'Not Connected Yet',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      connected
                          ? '${widget.api.crmName} at ${widget.api.serverUrl} (${widget.api.latencyMs ?? 0}ms)'
                          : (widget.api.wifiDiscoveryNote.isNotEmpty
                              ? widget.api.wifiDiscoveryNote
                              : 'Tap Auto-Find on Wi-Fi to detect your PC or Mac automatically.'),
                      style: TextStyle(fontSize: 12.5, color: AnzeilColors.muted(context)),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AnzeilColors.signal,
                            foregroundColor: AnzeilColors.ink,
                            minimumSize: const Size(180, 48),
                          ),
                          onPressed: _scanning ? null : _runAutoDiscover,
                          icon: _scanning
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: AnzeilColors.ink),
                                )
                              : const Icon(Icons.wifi_find),
                          label: Text(_scanning ? 'Scanning Wi-Fi...' : 'Auto-Find on Wi-Fi',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        if (widget.onOpenServerPicker != null)
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(minimumSize: const Size(150, 48)),
                            onPressed: widget.onOpenServerPicker,
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text('Enter URL Manually'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text('4 Easy Steps to Connect Android to Desktop', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              _connectStep(
                context,
                num: '1',
                title: 'Start the Desktop App',
                body: 'Double-click anzeil-crm-windows-x64.exe (or Linux/macOS binary) on your computer. Keep the app window open while working.',
              ),
              _connectStep(
                context,
                num: '2',
                title: 'Join the Same Wi-Fi Network',
                body: 'Make sure your Android phone and your computer are connected to the same Wi-Fi router (do not use Guest Wi-Fi isolation).',
              ),
              _connectStep(
                context,
                num: '3',
                title: 'Tap "Auto-Find on Wi-Fi" Above',
                body: 'The Android app automatically broadcasts on UDP port 8019 and scans your Wi-Fi subnet for port 8010 — no typing needed!',
              ),
              _connectStep(
                context,
                num: '4',
                title: 'Manual Fallback or Outside Office (4G/5G)',
                body: 'If your office firewall blocks auto-discovery, check the "Wi-Fi / Mobile" URL printed in the desktop window (e.g. http://192.168.1.25:8010) and paste it under Enter URL Manually. Outside the office, use your Tailscale VPN or HTTPS Tunnel URL + Pairing Token.',
              ),
            ],
          ),
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Row(
                  children: [
                    Icon(Icons.checklist_rounded, color: AnzeilColors.signalText(context)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Beginner Progress · $doneCount / ${_offlineSteps.length} Done',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                          Text(
                            'Every daily task takes under 4 taps.',
                            style: TextStyle(fontSize: 12, color: AnzeilColors.muted(context)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ..._offlineSteps.map((s) {
                final id = s['id'] as String;
                final done = _checklist[id] == true;
                final stepsList = (s['steps'] as List).cast<String>();
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: done ? AnzeilColors.green.withValues(alpha: 0.6) : Theme.of(context).dividerColor,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${s['order']}. ${s['category']} · ${s['clicks']}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AnzeilColors.signalText(context),
                              ),
                            ),
                          ),
                          Checkbox(
                            value: done,
                            activeColor: AnzeilColors.green,
                            onChanged: (v) => _toggleCheck(id, v ?? false),
                          ),
                        ],
                      ),
                      Text(s['title'] as String, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(s['summary'] as String, style: TextStyle(fontSize: 12.5, color: AnzeilColors.muted(context))),
                      const SizedBox(height: 10),
                      ...stepsList.asMap().entries.map(
                            (e) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text('${e.key + 1}) ${e.value}', style: const TextStyle(fontSize: 12.5)),
                            ),
                          ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _connectStep(BuildContext context, {required String num, required String title, required String body}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: AnzeilColors.signal,
            foregroundColor: AnzeilColors.ink,
            child: Text(num, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(body, style: TextStyle(fontSize: 12.5, color: AnzeilColors.muted(context))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
