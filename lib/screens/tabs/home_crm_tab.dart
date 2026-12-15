import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_client.dart';
import '../../theme/anzeil_theme.dart';

class HomeCrmTab extends StatefulWidget {
  final GranitesApiClient api;
  const HomeCrmTab({super.key, required this.api});

  @override
  State<HomeCrmTab> createState() => _HomeCrmTabState();
}

class _HomeCrmTabState extends State<HomeCrmTab> {
  bool _loading = true;
  String _segment = 'deals';
  String _search = '';
  String? _notice;

  List<Map<String, dynamic>> _leads = [];
  List<Map<String, dynamic>> _deals = [];
  Map<String, dynamic> _godownSummary = {};
  Map<String, dynamic> _erpSummary = {};
  Map<String, dynamic> _attSummary = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<T?> _safe<T>(Future<T> future, List<String> warnings, String label) async {
    try {
      return await future;
    } catch (e) {
      warnings.add('$label: ${e.toString().replaceFirst('Exception: ', '')}');
      return null;
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _notice = null;
    });
    final warnings = <String>[];
    final results = await Future.wait([
      _safe(
        widget.api.getList('CRM Lead', fields: [
          'name',
          'lead_name',
          'first_name',
          'organization',
          'status',
          'lead_temperature',
          'mobile_no',
          'source',
        ]),
        warnings,
        'Leads',
      ),
      _safe(
        widget.api.getList('CRM Deal', fields: [
          'name',
          'organization_name',
          'organization',
          'status',
          'deal_value',
          'expected_deal_value',
          'next_step',
        ]),
        warnings,
        'Deals',
      ),
      _safe(widget.api.callMethod('granites_crm.api.godown.get_godown_stock'), warnings, 'Godown'),
      _safe(widget.api.callMethod('granites_crm.api.erp.get_erp_overview', {'tab': 'quotations'}), warnings, 'ERP'),
      _safe(widget.api.callMethod('granites_crm.api.workforce.get_attendance'), warnings, 'Attendance'),
    ]);
    if (!mounted) return;
    setState(() {
      if (results[0] is List) _leads = (results[0] as List).cast<Map<String, dynamic>>();
      if (results[1] is List) _deals = (results[1] as List).cast<Map<String, dynamic>>();
      if (results[2] is Map) {
        _godownSummary = Map<String, dynamic>.from((results[2] as Map)['summary'] ?? {});
      }
      if (results[3] is Map) {
        _erpSummary = Map<String, dynamic>.from((results[3] as Map)['summary'] ?? {});
      }
      if (results[4] is Map) {
        _attSummary = Map<String, dynamic>.from((results[4] as Map)['summary'] ?? {});
      }
      if (warnings.isNotEmpty) {
        _notice = warnings.first;
      }
      _loading = false;
    });
  }

  Future<void> _openAddLeadSheet() async {
    final nameCtrl = TextEditingController();
    final orgCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    String temp = 'Warm';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('New Inquiry / Lead', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Contact Name *')),
                const SizedBox(height: 10),
                TextField(controller: orgCtrl, decoration: const InputDecoration(labelText: 'Company / Builder')),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Mobile / WhatsApp'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: temp,
                  decoration: const InputDecoration(labelText: 'Temperature'),
                  items: ['Hot', 'Warm', 'Cold'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                  onChanged: (v) => setS(() => temp = v ?? 'Warm'),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AnzeilColors.signal,
                      foregroundColor: AnzeilColors.ink,
                      minimumSize: const Size.fromHeight(48),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () async {
                      if (nameCtrl.text.trim().isEmpty) return;
                      final firstName = nameCtrl.text.trim();
                      final org = orgCtrl.text.trim();
                      final phone = phoneCtrl.text.trim();
                      Navigator.pop(ctx);
                      try {
                        await widget.api.callMethod('frappe.client.insert', {
                          'doc': {
                            'doctype': 'CRM Lead',
                            'first_name': firstName,
                            'organization': org,
                            'mobile_no': phone,
                            'lead_temperature': temp,
                            'status': 'New',
                          }
                        });
                        _load();
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
                        }
                      }
                    },
                    child: const Text('Save Lead', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    nameCtrl.dispose();
    orgCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _launchPhone(String phone) async {
    final clean = phone.replaceAll(RegExp(r'\s+'), '');
    if (clean.isEmpty) return;
    await launchUrl(Uri.parse('tel:$clean'), mode: LaunchMode.externalApplication);
  }

  Future<void> _launchWa(String phone) async {
    var digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) digits = '91$digits';
    if (digits.isEmpty) return;
    await launchUrl(Uri.parse('https://wa.me/$digits'), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.trim().toLowerCase();
    final filteredDeals = _deals.where((d) {
      if (q.isEmpty) return true;
      return '${d['organization_name']} ${d['organization']} ${d['status']}'.toLowerCase().contains(q);
    }).toList();
    final filteredLeads = _leads.where((l) {
      if (q.isEmpty) return true;
      return '${l['lead_name']} ${l['first_name']} ${l['organization']} ${l['status']}'.toLowerCase().contains(q);
    }).toList();

    final activeList = _segment == 'deals' ? filteredDeals : filteredLeads;

    return RefreshIndicator(
      color: AnzeilColors.signal,
      onRefresh: _load,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_notice != null) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AnzeilColors.amber.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AnzeilColors.amberText(context).withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, size: 16, color: AnzeilColors.amberText(context)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _notice!,
                              style: TextStyle(fontSize: 12, color: AnzeilColors.amberText(context)),
                            ),
                          ),
                          TextButton(onPressed: _load, child: const Text('Retry')),
                        ],
                      ),
                    ),
                  ],
                  GridView.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      mainAxisExtent: 74,
                    ),
                    itemCount: 4,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemBuilder: (_, idx) {
                      switch (idx) {
                        case 0:
                          return _kpi('CRM Pipeline', '${_deals.length} Deals · ${_leads.length} Leads', AnzeilColors.signalText(context));
                        case 1:
                          return _kpi('ERP Invoiced', formatInrCompact(_erpSummary['total_invoiced'] as num? ?? 0), AnzeilColors.greenText(context));
                        case 2:
                          return _kpi('Godown Stock', '${_godownSummary['total_skus'] ?? 0} SKUs (${_godownSummary['low_stock_count'] ?? 0} Low)', AnzeilColors.amberText(context));
                        default:
                          return _kpi('Staff Present', '${_attSummary['present'] ?? 0} / ${_attSummary['total_employees'] ?? 0} Today', AnzeilColors.signalText(context));
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: 'deals', label: Text('Deals')),
                            ButtonSegment(value: 'leads', label: Text('Leads')),
                          ],
                          selected: {_segment},
                          onSelectionChanged: (v) => setState(() => _segment = v.first),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AnzeilColors.signal,
                          foregroundColor: AnzeilColors.ink,
                          minimumSize: const Size(88, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _openAddLeadSheet,
                        icon: const Icon(Icons.add, size: 17),
                        label: const Text('Lead', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    onChanged: (v) => setState(() => _search = v),
                    decoration: const InputDecoration(
                      hintText: 'Search leads, builders, or stages...',
                      prefixIcon: Icon(Icons.search, size: 18),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
          if (_loading && _deals.isEmpty && _leads.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator(color: AnzeilColors.signal)),
            )
          else if (activeList.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.inbox_outlined, size: 36, color: AnzeilColors.muted(context)),
                      const SizedBox(height: 8),
                      Text(
                        _search.trim().isNotEmpty
                            ? 'No matching ${_segment == 'deals' ? 'deals' : 'leads'} found.'
                            : 'No ${_segment == 'deals' ? 'deals' : 'leads'} yet.',
                        style: TextStyle(color: AnzeilColors.muted(context), fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              sliver: SliverList.builder(
                itemCount: activeList.length,
                itemBuilder: (_, idx) => _segment == 'deals'
                    ? _dealCard(activeList[idx])
                    : _leadCard(activeList[idx]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _kpi(String label, String val, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border(
          top: BorderSide(color: accent, width: 2.5),
          left: BorderSide(color: Theme.of(context).dividerColor),
          right: BorderSide(color: Theme.of(context).dividerColor),
          bottom: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: AnzeilColors.muted(context)),
          ),
          const SizedBox(height: 4),
          Text(
            val,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dealCard(Map<String, dynamic> d) {
    final val = (d['deal_value'] ?? d['expected_deal_value'] ?? 0) as num;
    final status = (d['status'] ?? '').toString();
    final isWon = status == 'Won';
    final badgeColor = isWon ? AnzeilColors.greenText(context) : AnzeilColors.signalText(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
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
              Expanded(
                child: Text(
                  (d['organization_name'] ?? d['organization'] ?? d['name']).toString(),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (isWon ? AnzeilColors.green : AnzeilColors.signal).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  status,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: badgeColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            formatInr(val),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AnzeilColors.signalText(context),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if ((d['next_step'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Next: ${d['next_step']}',
              style: TextStyle(fontSize: 12, color: AnzeilColors.muted(context)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _leadCard(Map<String, dynamic> l) {
    final phone = (l['mobile_no'] ?? '').toString();
    final temp = (l['lead_temperature'] ?? '').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (l['lead_name'] ?? l['first_name'] ?? l['name']).toString(),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                ),
                const SizedBox(height: 2),
                Text(
                  '${l['organization'] ?? 'Direct'} · ${l['status']}${temp.isNotEmpty ? ' ($temp)' : ''}',
                  style: TextStyle(fontSize: 12, color: AnzeilColors.muted(context)),
                ),
              ],
            ),
          ),
          if (phone.isNotEmpty) ...[
            IconButton(
              tooltip: 'Call $phone',
              icon: Icon(Icons.phone_outlined, size: 20, color: AnzeilColors.signalText(context)),
              onPressed: () => _launchPhone(phone),
            ),
            IconButton(
              tooltip: 'WhatsApp $phone',
              icon: Icon(Icons.chat_bubble_outline, size: 20, color: AnzeilColors.greenText(context)),
              onPressed: () => _launchWa(phone),
            ),
          ],
        ],
      ),
    );
  }
}
