import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../theme/anzeil_theme.dart';

class GodownTab extends StatefulWidget {
  final GranitesApiClient api;
  const GodownTab({super.key, required this.api});

  @override
  State<GodownTab> createState() => _GodownTabState();
}

class _GodownTabState extends State<GodownTab> {
  bool _loading = true;
  String _search = '';
  String _category = '';
  List<Map<String, dynamic>> _items = [];
  Map<String, dynamic> _summary = {};
  List<String> _categories = const [
    '',
    'Granite',
    'Vitrified Tile',
    'Porcelain Tile',
    'Ceramic Tile',
    'Marble',
    'Quartz',
    'Wall Tile',
    'Floor Tile',
  ];
  final Set<String> _expanded = {};
  Timer? _searchDebounce;
  int _loadEpoch = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final epoch = ++_loadEpoch;
    setState(() => _loading = true);
    try {
      final res = await widget.api.callMethod('granites_crm.api.godown.get_godown_stock', {
        'search': _search,
        'category': _category,
      });
      if (!mounted || epoch != _loadEpoch) return;
      final backendCats = ((res as Map?)?['categories'] as List? ?? [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty);
      final merged = <String>{'', ..._categories.where((e) => e.isNotEmpty), ...backendCats};
      setState(() {
        _items = ((res)?['items'] as List? ?? []).cast<Map<String, dynamic>>();
        _summary = Map<String, dynamic>.from((res)?['summary'] ?? {});
        _categories = merged.toList();
      });
    } catch (e) {
      if (mounted && epoch == _loadEpoch) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted && epoch == _loadEpoch) setState(() => _loading = false);
    }
  }

  Future<void> _adjust(String name, double delta) async {
    try {
      await widget.api.callMethod('granites_crm.api.godown.adjust_godown_qty', {'name': name, 'delta': delta});
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _openAddDetailDialog(Map<String, dynamic> item) async {
    final keyCtrl = TextEditingController();
    final valCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        title: Text('Add Detail · ${item['item_name']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: keyCtrl, decoration: const InputDecoration(labelText: 'Detail Name (e.g. Quarry Origin)')),
            const SizedBox(height: 10),
            TextField(controller: valCtrl, decoration: const InputDecoration(labelText: 'Detail Value')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AnzeilColors.signal, foregroundColor: AnzeilColors.ink),
            onPressed: () async {
              final dName = keyCtrl.text.trim();
              final dVal = valCtrl.text.trim();
              if (dName.isEmpty || dVal.isEmpty) return;
              Navigator.pop(ctx);
              try {
                await widget.api.callMethod('granites_crm.api.godown.add_stock_detail', {
                  'name': item['name'],
                  'detail_name': dName,
                  'detail_value': dVal,
                });
                _load();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
                }
              }
            },
            child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    keyCtrl.dispose();
    valCtrl.dispose();
  }

  Future<void> _openAddStockSheet() async {
    final nameCtrl = TextEditingController();
    final skuCtrl = TextEditingController();
    final bayCtrl = TextEditingController(text: 'Main Godown - Bay A');
    final qtyCtrl = TextEditingController(text: '50');
    final rateCtrl = TextEditingController(text: '350');
    String cat = 'Granite';
    String unit = 'Slabs';
    final catChoices = _categories.where((c) => c.isNotEmpty).toList();
    if (!catChoices.contains(cat) && catChoices.isNotEmpty) {
      cat = catChoices.first;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Insert New Godown Stock', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tile / Granite Name *')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: skuCtrl, decoration: const InputDecoration(labelText: 'SKU Code'))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: cat,
                        decoration: const InputDecoration(labelText: 'Category'),
                        items: catChoices.map((c) => DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (v) => setS(() => cat = v ?? cat),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Qty'))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: unit,
                        decoration: const InputDecoration(labelText: 'Unit'),
                        items: ['Slabs', 'Boxes', 'Sq. Ft', 'Pieces'].map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                        onChanged: (v) => setS(() => unit = v ?? 'Slabs'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: rateCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Rate ₹'))),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: bayCtrl, decoration: const InputDecoration(labelText: 'Godown / Bay')),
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
                      final itemName = nameCtrl.text.trim();
                      if (itemName.isEmpty) return;
                      final skuCode = skuCtrl.text.trim();
                      final bay = bayCtrl.text.trim();
                      final qtyVal = double.tryParse(qtyCtrl.text) ?? 0;
                      final rateVal = double.tryParse(rateCtrl.text) ?? 0;
                      Navigator.pop(ctx);
                      try {
                        await widget.api.callMethod('granites_crm.api.godown.save_godown_stock', {
                          'doc': {
                            'item_name': itemName,
                            'sku_code': skuCode,
                            'category': cat,
                            'godown_location': bay,
                            'quantity': qtyVal,
                            'unit': unit,
                            'rate': rateVal,
                            'reorder_level': 15,
                          }
                        });
                        _load();
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
                        }
                      }
                    },
                    child: const Text('Save Stock', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    nameCtrl.dispose();
    skuCtrl.dispose();
    bayCtrl.dispose();
    qtyCtrl.dispose();
    rateCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) {
                    _search = v;
                    _searchDebounce?.cancel();
                    _searchDebounce = Timer(const Duration(milliseconds: 300), _load);
                  },
                  decoration: const InputDecoration(
                    hintText: 'Search tile, SKU, bay...',
                    prefixIcon: Icon(Icons.search, size: 18),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AnzeilColors.signal,
                  foregroundColor: AnzeilColors.ink,
                  minimumSize: const Size(88, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _openAddStockSheet,
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Stock', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            itemCount: _categories.length,
            separatorBuilder: (context, index) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              final c = _categories[idx];
              final selected = _category == c;
              return ChoiceChip(
                label: Text(c.isEmpty ? 'All (${_summary['total_skus'] ?? 0})' : c, style: const TextStyle(fontSize: 12)),
                selected: selected,
                selectedColor: AnzeilColors.signal.withValues(alpha: 0.2),
                onSelected: (_) {
                  setState(() => _category = c);
                  _load();
                },
              );
            },
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AnzeilColors.signal,
            onRefresh: _load,
            child: _loading && _items.isEmpty
                ? const Center(child: CircularProgressIndicator(color: AnzeilColors.signal))
                : _items.isEmpty
                    ? ListView(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(36),
                            child: Column(
                              children: [
                                Icon(Icons.warehouse_outlined, size: 38, color: AnzeilColors.muted(context)),
                                const SizedBox(height: 8),
                                Text(
                                  _search.trim().isNotEmpty || _category.isNotEmpty
                                      ? 'No matching godown stock items.'
                                      : 'No godown stock items yet.',
                                  style: TextStyle(color: AnzeilColors.muted(context), fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(14),
                        itemCount: _items.length,
                        itemBuilder: (_, idx) => _stockCard(_items[idx]),
                      ),
          ),
        ),
      ],
    );
  }

  Widget _stockCard(Map<String, dynamic> item) {
    final qty = (item['quantity'] as num? ?? 0).toDouble();
    final reorder = (item['reorder_level'] as num? ?? 0).toDouble();
    final out = qty <= 0;
    final low = !out && qty <= reorder;
    final statusText = out ? 'Out' : low ? 'Low' : 'In Stock';
    final statusIcon = out
        ? Icons.error_outline
        : low
            ? Icons.warning_amber_rounded
            : Icons.check_circle_outline;
    final statusColor = out
        ? AnzeilColors.redText(context)
        : low
            ? AnzeilColors.amberText(context)
            : AnzeilColors.greenText(context);
    final rawAccent = out ? AnzeilColors.red : low ? AnzeilColors.amber : AnzeilColors.green;

    final details = (item['other_details'] as List? ?? []).cast<Map<String, dynamic>>();
    final isExp = _expanded.contains(item['name']);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (out || low)
              ? statusColor.withValues(alpha: 0.6)
              : Theme.of(context).dividerColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item['item_name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                    const SizedBox(height: 2),
                    Text(
                      '${item['sku_code'] ?? '-'} · ${item['category']} · ${item['godown_location']}',
                      style: TextStyle(fontSize: 12, color: AnzeilColors.muted(context)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                item['rate'] != null ? formatInr(item['rate'] as num) : '',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AnzeilColors.signalText(context),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: rawAccent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, size: 14, color: statusColor),
                    const SizedBox(width: 4),
                    Text(
                      '${formatInr(qty, withSymbol: false)} ${item['unit']} · $statusText',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: statusColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Decrease ${item['item_name']} quantity by 1',
                icon: const Icon(Icons.remove_circle_outline, size: 22),
                onPressed: () => _adjust(item['name'].toString(), -1),
              ),
              IconButton(
                tooltip: 'Increase ${item['item_name']} quantity by 1',
                icon: Icon(Icons.add_circle_outline, size: 22, color: AnzeilColors.signalText(context)),
                onPressed: () => _adjust(item['name'].toString(), 1),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
                onPressed: () {
                  setState(() {
                    if (isExp) {
                      _expanded.remove(item['name']);
                    } else {
                      _expanded.add(item['name'].toString());
                    }
                  });
                },
                icon: Icon(isExp ? Icons.expand_less : Icons.expand_more, size: 18),
                label: Text('Details (${details.length})', style: const TextStyle(fontSize: 12)),
              ),
            ],
          ),
          if (isExp) ...[
            const Divider(),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ...details.map(
                  (d) => Chip(
                    label: Text('${d['detail_name']}: ${d['detail_value']}', style: const TextStyle(fontSize: 11.5)),
                  ),
                ),
                ActionChip(
                  avatar: Icon(Icons.add, size: 15, color: AnzeilColors.signalText(context)),
                  label: const Text('Add Detail', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                  onPressed: () => _openAddDetailDialog(item),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
