import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../theme/anzeil_theme.dart';

class ErpTab extends StatefulWidget {
  final GranitesApiClient api;
  const ErpTab({super.key, required this.api});

  @override
  State<ErpTab> createState() => _ErpTabState();
}

class _ErpTabState extends State<ErpTab> {
  bool _loading = true;
  String _tab = 'quotations';
  Map<String, dynamic> _data = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await widget.api.callMethod('granites_crm.api.erp.get_erp_overview', {'tab': _tab});
      if (mounted && res is Map) {
        setState(() => _data = Map<String, dynamic>.from(res));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _quoteWa(String qName) async {
    try {
      final res = await widget.api.callMethod('granites_crm.api.automation.trigger_booking_whatsapp', {
        'booking_ref': qName,
        'source_doctype': 'Quotation',
        'mode': 'Confirmation',
      });
      final inner = (res as Map?)?['result'] as Map?;
      if (!mounted) return;
      final blocked = inner?['blocked_dpdp'] == true;
      final sent = inner?['sent'] == true;
      final msg = blocked
          ? 'DPDP Blocked: ${inner?['reason'] ?? 'No consent'}'
          : sent
              ? 'WhatsApp sent (${inner?['channel'] ?? 'WhatsApp'})'
              : 'WhatsApp not sent: ${inner?['reason'] ?? inner?['status'] ?? 'Failed'}';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _quoteToInvoice(String qName) async {
    try {
      final res = await widget.api.callMethod('granites_crm.api.erp.convert_quotation_to_invoice', {
        'quotation_name': qName,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Created Invoice ${(res as Map?)?['name']}')));
      }
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _payInvoice(String invName) async {
    try {
      final res = await widget.api.callMethod('granites_crm.api.erp.pay_invoice_quick', {
        'invoice_name': invName,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Payment ${(res as Map?)?['name']} recorded')));
      }
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = (_data['summary'] as Map? ?? {});
    final rows = ((_data[_tab] as List?) ?? []).cast<Map<String, dynamic>>();

    return RefreshIndicator(
      color: AnzeilColors.signal,
      onRefresh: _load,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _statCard(
                          'Invoiced',
                          formatInrCompact(summary['total_invoiced'] as num? ?? 0),
                          AnzeilColors.greenText(context),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _statCard(
                          'Outstanding',
                          formatInrCompact(summary['total_outstanding'] as num? ?? 0),
                          AnzeilColors.signalText(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final t in const [
                          ('quotations', 'Quotations'),
                          ('sales_invoices', 'Invoices'),
                          ('items', 'Items'),
                          ('customers', 'Customers'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(t.$2, style: const TextStyle(fontSize: 12)),
                              selected: _tab == t.$1,
                              selectedColor: AnzeilColors.signal.withValues(alpha: 0.2),
                              onSelected: (_) => setState(() => _tab = t.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
          if (_loading && rows.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator(color: AnzeilColors.signal)),
            )
          else if (rows.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.receipt_long_outlined, size: 36, color: AnzeilColors.muted(context)),
                      const SizedBox(height: 8),
                      Text(
                        'No records in ${_tab.replaceAll('_', ' ')}.',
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
                itemCount: rows.length,
                itemBuilder: (_, idx) => _erpCard(rows[idx]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _statCard(String label, String val, Color accent) {
    return Container(
      padding: const EdgeInsets.all(12),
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
        children: [
          Text(label, style: TextStyle(fontSize: 11.5, color: AnzeilColors.muted(context))),
          const SizedBox(height: 4),
          Text(
            val,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _erpCard(Map<String, dynamic> r) {
    if (_tab == 'quotations') {
      final status = (r['status'] ?? '').toString();
      final canConvert = !const {'Ordered', 'Cancelled', 'Lost', 'Expired'}.contains(status);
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
                    r['name'].toString(),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  status,
                  style: TextStyle(fontSize: 11.5, color: AnzeilColors.signalText(context), fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text((r['customer_name'] ?? r['party_name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
            const SizedBox(height: 4),
            Text(
              formatInr(r['grand_total'] as num?),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AnzeilColors.greenText(context),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(88, 48)),
                  onPressed: () => _quoteWa(r['name'].toString()),
                  child: const Text('WhatsApp', style: TextStyle(fontSize: 12)),
                ),
                if (canConvert)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AnzeilColors.signal,
                      foregroundColor: AnzeilColors.ink,
                      minimumSize: const Size(96, 48),
                    ),
                    onPressed: () => _quoteToInvoice(r['name'].toString()),
                    child: const Text('→ Invoice', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    if (_tab == 'sales_invoices') {
      final out = (r['outstanding_amount'] as num? ?? 0).toDouble();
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
                  Text('${r['name']} · ${r['status']}', style: TextStyle(fontSize: 12, color: AnzeilColors.muted(context))),
                  const SizedBox(height: 3),
                  Text((r['customer_name'] ?? r['customer'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 3),
                  Text(
                    'Total: ${formatInr(r['grand_total'] as num?)} · Due: ${formatInr(out)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            if (out > 0 && r['docstatus'] == 1) ...[
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AnzeilColors.signal,
                  foregroundColor: AnzeilColors.ink,
                  minimumSize: const Size(72, 48),
                ),
                onPressed: () => _payInvoice(r['name'].toString()),
                child: const Text('Pay', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ],
        ),
      );
    }

    if (_tab == 'items') {
      return ListTile(
        title: Text((r['item_name'] ?? r['item_code']).toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('${r['item_code']} · ${r['stock_uom']}'),
        trailing: Text(
          formatInr(r['standard_rate'] as num?),
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: AnzeilColors.signalText(context),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      );
    }

    return ListTile(
      title: Text((r['customer_name'] ?? r['name']).toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text('${r['customer_type'] ?? 'Company'} · ${r['mobile_no'] ?? '-'}'),
    );
  }
}
