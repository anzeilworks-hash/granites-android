import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_client.dart';
import '../../theme/anzeil_theme.dart';

class WorkforceTab extends StatefulWidget {
  final GranitesApiClient api;
  const WorkforceTab({super.key, required this.api});

  @override
  State<WorkforceTab> createState() => _WorkforceTabState();
}

class _WorkforceTabState extends State<WorkforceTab> {
  bool _loading = true;
  String _segment = 'attendance';
  List<Map<String, dynamic>> _roster = [];
  Map<String, dynamic> _attSummary = {};
  List<Map<String, dynamic>> _employees = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        widget.api.callMethod('granites_crm.api.workforce.get_attendance'),
        widget.api.callMethod('granites_crm.api.workforce.get_employees'),
      ]);
      if (!mounted) return;
      setState(() {
        _roster = ((results[0] as Map?)?['roster'] as List? ?? []).cast<Map<String, dynamic>>();
        _attSummary = Map<String, dynamic>.from((results[0] as Map?)?['summary'] ?? {});
        _employees = ((results[1] as Map?)?['employees'] as List? ?? []).cast<Map<String, dynamic>>();
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _mark(String emp, String status) async {
    try {
      await widget.api.callMethod('granites_crm.api.workforce.mark_attendance', {
        'employee': emp,
        'status': status,
      });
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _markAllPresent() async {
    try {
      await widget.api.callMethod('granites_crm.api.workforce.bulk_mark_attendance', {'status': 'Present'});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Marked unmarked active staff Present')));
      }
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeList = _segment == 'attendance' ? _roster : _employees;

    return RefreshIndicator(
      color: AnzeilColors.signal,
      onRefresh: _load,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: 'attendance', label: Text('Attendance')),
                            ButtonSegment(value: 'employees', label: Text('Employees')),
                          ],
                          selected: {_segment},
                          onSelectionChanged: (v) => setState(() => _segment = v.first),
                        ),
                      ),
                      if (_segment == 'attendance') ...[
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AnzeilColors.signal,
                            foregroundColor: AnzeilColors.ink,
                            minimumSize: const Size(88, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: _markAllPresent,
                          child: const Text('All Present', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_segment == 'attendance') ...[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _pill('Present', '${_attSummary['present'] ?? 0}', AnzeilColors.greenText(context)),
                          _pill('Half Day', '${_attSummary['half_day'] ?? 0}', AnzeilColors.amberText(context)),
                          _pill('Absent', '${_attSummary['absent'] ?? 0}', AnzeilColors.redText(context)),
                          _pill('Leave', '${_attSummary['on_leave'] ?? 0}', AnzeilColors.muted(context)),
                          _pill('Unmarked', '${_attSummary['unmarked'] ?? 0}', AnzeilColors.signalText(context)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
          if (_loading && activeList.isEmpty)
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
                      Icon(Icons.groups_outlined, size: 36, color: AnzeilColors.muted(context)),
                      const SizedBox(height: 8),
                      Text(
                        _segment == 'attendance' ? 'No attendance roster entries today.' : 'No staff records found.',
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
                itemBuilder: (_, idx) => _segment == 'attendance'
                    ? _attendanceCard(activeList[idx])
                    : _employeeCard(activeList[idx]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pill(String label, String val, Color c) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: AnzeilColors.muted(context))),
          const SizedBox(width: 6),
          Text(
            val,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: c,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _attendanceCard(Map<String, dynamic> r) {
    final status = (r['status'] ?? 'Unmarked').toString();
    final statusColor = status == 'Present'
        ? AnzeilColors.greenText(context)
        : AnzeilColors.signalText(context);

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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text((r['employee_name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                    Text('${r['department']} · ${r['shift']}', style: TextStyle(fontSize: 12, color: AnzeilColors.muted(context))),
                  ],
                ),
              ),
              Text(status, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: statusColor)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final st in [
                ('Present', 'P', AnzeilColors.greenText(context)),
                ('Half Day', 'HD', AnzeilColors.amberText(context)),
                ('Absent', 'A', AnzeilColors.redText(context)),
                ('On Leave', 'L', AnzeilColors.muted(context)),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Semantics(
                      button: true,
                      label: 'Mark ${r['employee_name']} as ${st.$1}',
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: status == st.$1 ? st.$3.withValues(alpha: 0.16) : null,
                          side: BorderSide(color: status == st.$1 ? st.$3 : Theme.of(context).dividerColor),
                          minimumSize: const Size.fromHeight(48),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        onPressed: () => _mark(r['employee'].toString(), st.$1),
                        child: Text(st.$2, style: TextStyle(fontWeight: FontWeight.w800, color: status == st.$1 ? st.$3 : null)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _employeeCard(Map<String, dynamic> e) {
    final phone = (e['phone'] ?? '').toString();
    final wage = (e['daily_wage'] as num?)?.toDouble() ?? 0.0;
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
                Text((e['employee_name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                Text('${e['role_designation']} · ${e['department']}', style: TextStyle(fontSize: 12, color: AnzeilColors.muted(context))),
                Text(
                  wage > 0 ? '${formatInr(wage)}/day · ${e['status']}' : '${e['status'] ?? 'Active'}',
                  style: TextStyle(
                    fontSize: 12,
                    color: AnzeilColors.signalText(context),
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          if (phone.isNotEmpty)
            IconButton(
              tooltip: 'Call ${e['employee_name']} ($phone)',
              icon: Icon(Icons.phone_outlined, color: AnzeilColors.signalText(context)),
              onPressed: () => launchUrl(Uri.parse('tel:${phone.replaceAll(RegExp(r'\s+'), '')}'), mode: LaunchMode.externalApplication),
            ),
        ],
      ),
    );
  }
}
