import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_client.dart';
import '../../theme/anzeil_theme.dart';
import 'tabs/erp_tab.dart';
import 'tabs/godown_tab.dart';
import 'tabs/home_crm_tab.dart';
import 'tabs/more_tab.dart';
import 'tabs/workforce_tab.dart';

class HomeShell extends StatefulWidget {
  final GranitesApiClient api;
  const HomeShell({super.key, required this.api});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _index = 0;
  int _reconnectGeneration = 0;
  bool _wasReachable = false;

  @override
  void initState() {
    super.initState();
    _wasReachable = widget.api.serverReachable;
    WidgetsBinding.instance.addObserver(this);
    widget.api.addListener(_onApiChanged);
  }

  void _onApiChanged() {
    final now = widget.api.serverReachable;
    if (now && !_wasReachable && mounted) {
      setState(() => _reconnectGeneration++);
    }
    _wasReachable = now;
  }

  @override
  void dispose() {
    widget.api.removeListener(_onApiChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.api.smartDiscover(silent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.api.isDark;
    final mods = widget.api.moduleEnabled;
    final entries = <(Widget, NavigationDestination)>[
      if (mods['crm'] != false)
        (
          HomeCrmTab(key: ValueKey('crm-$_reconnectGeneration'), api: widget.api),
          NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard, color: AnzeilColors.signalText(context)),
            label: 'CRM',
          ),
        ),
      if (mods['godown'] != false)
        (
          GodownTab(key: ValueKey('godown-$_reconnectGeneration'), api: widget.api),
          NavigationDestination(
            icon: const Icon(Icons.warehouse_outlined),
            selectedIcon: Icon(Icons.warehouse, color: AnzeilColors.signalText(context)),
            label: widget.api.godownLabel,
          ),
        ),
      if (mods['erp'] != false)
        (
          ErpTab(key: ValueKey('erp-$_reconnectGeneration'), api: widget.api),
          NavigationDestination(
            icon: const Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long, color: AnzeilColors.signalText(context)),
            label: 'ERP',
          ),
        ),
      if (mods['workforce'] != false)
        (
          WorkforceTab(key: ValueKey('workforce-$_reconnectGeneration'), api: widget.api),
          NavigationDestination(
            icon: const Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups, color: AnzeilColors.signalText(context)),
            label: 'Staff',
          ),
        ),
      (
        MoreTab(key: ValueKey('more-$_reconnectGeneration'), api: widget.api),
        NavigationDestination(
          icon: const Icon(Icons.tune_outlined),
          selectedIcon: Icon(Icons.tune, color: AnzeilColors.signalText(context)),
          label: 'More',
        ),
      ),
    ];

    final safeIndex = _index.clamp(0, entries.length - 1);
    final pages = entries.map((e) => e.$1).toList();
    final destinations = entries.map((e) => e.$2).toList();
    final logoUrl = '${widget.api.serverUrl}/api/brand/logo?v=${widget.api.brandVersion}';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).cardColor,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 14,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AnzeilColors.ink,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AnzeilColors.signal.withValues(alpha: 0.45)),
              ),
              child: widget.api.hasCustomLogo
                  ? Image.network(
                      logoUrl,
                      height: 22,
                      width: 22,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Image.asset('assets/anzeil/badge-final.png', height: 22),
                    )
                  : Image.asset('assets/anzeil/badge-final.png', height: 22),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.api.companyName,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '${widget.api.transportLabel}${widget.api.latencyMs != null ? ' · ${widget.api.latencyMs}ms' : ''}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: widget.api.serverReachable
                          ? AnzeilColors.greenText(context)
                          : AnzeilColors.amberText(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isDark ? 'Switch to Light Theme' : 'Switch to Dark Theme',
            icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, size: 20),
            onPressed: () => widget.api.setTheme(!isDark),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: IndexedStack(index: safeIndex, children: pages)),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
            ),
            child: Semantics(
              link: true,
              label: '${widget.api.crmName} — Made by Anzeilworks',
              child: InkWell(
                onTap: () => launchUrl(Uri.parse('https://anzeilworks.in/'), mode: LaunchMode.externalApplication),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          '${widget.api.crmName} & ERP',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: AnzeilColors.muted(context)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Made by Anzeilworks',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AnzeilColors.signalText(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        backgroundColor: Theme.of(context).cardColor,
        indicatorColor: AnzeilColors.signal.withValues(alpha: 0.2),
        onDestinationSelected: (idx) => setState(() => _index = idx),
        destinations: destinations,
      ),
    );
  }
}
