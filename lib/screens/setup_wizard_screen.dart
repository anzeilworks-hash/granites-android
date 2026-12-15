import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/api_client.dart';
import '../theme/anzeil_theme.dart';

class SetupWizardScreen extends StatefulWidget {
  final GranitesApiClient api;
  const SetupWizardScreen({super.key, required this.api});

  @override
  State<SetupWizardScreen> createState() => _SetupWizardScreenState();
}

class _SetupWizardScreenState extends State<SetupWizardScreen> {
  static const _mediaChannel = MethodChannel('in.anzeilworks.granites_android/media_picker');

  int _step = 0;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  final _companyCtrl = TextEditingController(text: 'Granites 24/7');
  final _crmCtrl = TextEditingController(text: 'Granites 24/7 CRM');
  final _erpCtrl = TextEditingController(text: 'Granites 24/7 ERP');
  final _godownCtrl = TextEditingController(text: 'Godown');
  final _taglineCtrl = TextEditingController(text: 'Tiles, Slabs & Business Operations Suite');
  final _pwdCtrl = TextEditingController();

  bool _darkTheme = true;
  String _numberSystem = 'indian';
  bool _demoMode = false;
  bool _hasCustomLogo = false;
  String _lanUrl = '';
  String _deviceToken = '';

  Map<String, bool> _modules = {
    'crm': true,
    'godown': true,
    'erp': true,
    'workforce': true,
    'automation': true,
    'dpdp': true,
  };

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  @override
  void dispose() {
    _companyCtrl.dispose();
    _crmCtrl.dispose();
    _erpCtrl.dispose();
    _godownCtrl.dispose();
    _taglineCtrl.dispose();
    _pwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadConfig() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.api.callMethod('anzeil.setup.get_config');
      if (mounted && res is Map) {
        final cfg = Map<String, dynamic>.from((res['config'] as Map?) ?? {});
        final pairing = Map<String, dynamic>.from((res['pairing'] as Map?) ?? {});
        _companyCtrl.text = (cfg['company_name'] ?? widget.api.companyName).toString();
        _crmCtrl.text = (cfg['crm_name'] ?? widget.api.crmName).toString();
        _erpCtrl.text = (cfg['erp_name'] ?? widget.api.erpName).toString();
        _godownCtrl.text = (cfg['godown_label'] ?? widget.api.godownLabel).toString();
        _taglineCtrl.text = (cfg['tagline'] ?? _taglineCtrl.text).toString();
        _darkTheme = (cfg['theme'] ?? 'dark') != 'light';
        _numberSystem = (cfg['number_system'] ?? 'indian').toString();
        _demoMode = cfg['demo_mode'] == true;
        _hasCustomLogo = (cfg['logo_filename'] ?? '').toString().isNotEmpty;
        _lanUrl = (pairing['primary_lan_url'] ?? widget.api.serverUrl).toString();
        _deviceToken = (pairing['device_token'] ?? widget.api.deviceToken).toString();

        if (cfg['modules'] is Map) {
          final m = cfg['modules'] as Map;
          _modules = {
            'crm': m['crm'] != false,
            'godown': m['godown'] != false,
            'erp': m['erp'] != false,
            'workforce': m['workforce'] != false,
            'automation': m['automation'] != false,
            'dpdp': m['dpdp'] != false,
          };
        }
      }
    } catch (e) {
      if (mounted) {
        _error = 'Using offline defaults (${e.toString().replaceFirst('Exception: ', '')})';
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickAndUploadLogo() async {
    try {
      final res = await _mediaChannel.invokeMethod<dynamic>('pickLogoImage');
      if (res == null || res is! Map) return;
      setState(() => _saving = true);
      await widget.api.callMethod('anzeil.setup.upload_logo', {
        'filename': res['filename'] ?? 'logo.png',
        'data_url': res['data_url'],
      });
      await widget.api.refreshBrandManifest();
      if (mounted) {
        setState(() => _hasCustomLogo = true);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Custom logo uploaded!')));
      }
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Logo picker is available on Android devices.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resetLogo() async {
    setState(() => _saving = true);
    try {
      await widget.api.callMethod('anzeil.setup.reset_logo');
      await widget.api.refreshBrandManifest();
      if (mounted) {
        setState(() => _hasCustomLogo = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Reset to default Anzeilworks logo')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveAll({bool closeAfter = false}) async {
    setState(() => _saving = true);
    try {
      await widget.api.callMethod('anzeil.setup.save_config', {
        'config': {
          'setup_completed': true,
          'company_name': _companyCtrl.text.trim(),
          'crm_name': _crmCtrl.text.trim(),
          'erp_name': _erpCtrl.text.trim(),
          'godown_label': _godownCtrl.text.trim(),
          'tagline': _taglineCtrl.text.trim(),
          'theme': _darkTheme ? 'dark' : 'light',
          'number_system': _numberSystem,
          'demo_mode': _demoMode,
          'modules': _modules,
          if (_pwdCtrl.text.trim().isNotEmpty) 'new_admin_password': _pwdCtrl.text.trim(),
        }
      });
      await widget.api.setTheme(_darkTheme);
      await widget.api.refreshBrandManifest();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Setup saved across Desktop & APK!')));
        if (closeAfter) Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final logoUrl = '${widget.api.serverUrl}/api/brand/logo?v=${widget.api.brandVersion}';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Setup Wizard', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        backgroundColor: Theme.of(context).cardColor,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_error != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    color: AnzeilColors.amber.withValues(alpha: 0.14),
                    child: Text(_error!, style: TextStyle(fontSize: 12, color: AnzeilColors.amberText(context))),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                  child: Row(
                    children: ['1. Names', '2. Logo', '3. Modules', '4. Wi-Fi'].asMap().entries.map((e) {
                      final active = e.key == _step;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: InkWell(
                            onTap: () => setState(() => _step = e.key),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: active ? AnzeilColors.signal.withValues(alpha: 0.18) : Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: active ? AnzeilColors.signal : Theme.of(context).dividerColor,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                e.value,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: active ? AnzeilColors.signalText(context) : AnzeilColors.muted(context),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_step == 0) ...[
                        TextField(controller: _companyCtrl, decoration: const InputDecoration(labelText: 'Company Name')),
                        const SizedBox(height: 10),
                        TextField(controller: _crmCtrl, decoration: const InputDecoration(labelText: 'CRM Title')),
                        const SizedBox(height: 10),
                        TextField(controller: _erpCtrl, decoration: const InputDecoration(labelText: 'ERP Section Name')),
                        const SizedBox(height: 10),
                        TextField(controller: _godownCtrl, decoration: const InputDecoration(labelText: 'Godown / Stock Label')),
                        const SizedBox(height: 10),
                        TextField(controller: _taglineCtrl, decoration: const InputDecoration(labelText: 'Tagline')),
                        const SizedBox(height: 12),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Dark Ink Theme'),
                          value: _darkTheme,
                          activeThumbColor: AnzeilColors.signal,
                          onChanged: (v) => setState(() => _darkTheme = v),
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: _numberSystem,
                          decoration: const InputDecoration(labelText: 'Number Format'),
                          items: const [
                            DropdownMenuItem(value: 'indian', child: Text('Indian Number System (₹ Lakhs/Crores)')),
                            DropdownMenuItem(value: 'international', child: Text('International (125,000)')),
                          ],
                          onChanged: (v) => setState(() => _numberSystem = v ?? 'indian'),
                        ),
                      ],
                      if (_step == 1) ...[
                        const Text('Company Logo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        Text(
                          'Upload PNG, JPG, WebP, or SVG (< 2 MB). Updates both Web CRM & Android APK automatically.',
                          style: TextStyle(fontSize: 12.5, color: AnzeilColors.muted(context)),
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: Container(
                            width: 112,
                            height: 112,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AnzeilColors.ink,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AnzeilColors.signal.withValues(alpha: 0.5)),
                            ),
                            child: _hasCustomLogo
                                ? Image.network(
                                    logoUrl,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => Image.asset('assets/anzeil/badge-final.png'),
                                  )
                                : Image.asset('assets/anzeil/badge-final.png'),
                          ),
                        ),
                        const SizedBox(height: 18),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AnzeilColors.signal,
                            foregroundColor: AnzeilColors.ink,
                            minimumSize: const Size.fromHeight(48),
                          ),
                          onPressed: _saving ? null : _pickAndUploadLogo,
                          icon: const Icon(Icons.upload_file),
                          label: const Text('Pick Logo From Phone', style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                          onPressed: _saving ? null : _resetLogo,
                          child: const Text('Reset to Default Anzeilworks Mark'),
                        ),
                      ],
                      if (_step == 2) ...[
                        const Text('Choose Modules', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        ...[
                          ('crm', 'CRM Sales Pipeline', 'Leads, Deals, Contacts, Tasks'),
                          ('godown', '${_godownCtrl.text} Stock + Custom Details', 'Inventory counts & arbitrary user columns'),
                          ('erp', '${_erpCtrl.text} & Billing', 'Quotations, Orders, Invoices, Quick Pay'),
                          ('workforce', 'Employees & Daily Attendance', 'Staff shifts & 1-click attendance'),
                          ('automation', 'WhatsApp Reminders & Alerts', 'Booking, low-stock & attendance reminders'),
                          ('dpdp', 'DPDP Act 2023 Vault', 'Opt-in consent, export & erasure'),
                        ].map(
                          (item) => SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(item.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(item.$3, style: const TextStyle(fontSize: 12)),
                            value: _modules[item.$1] != false,
                            activeThumbColor: AnzeilColors.signal,
                            onChanged: (v) => setState(() => _modules[item.$1] = v),
                          ),
                        ),
                        const Divider(),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Load Sample Indian Granite Demo Data', style: TextStyle(fontWeight: FontWeight.w700)),
                          value: _demoMode,
                          activeThumbColor: AnzeilColors.signal,
                          onChanged: (v) => setState(() => _demoMode = v),
                        ),
                      ],
                      if (_step == 3) ...[
                        TextField(
                          controller: _pwdCtrl,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'New Admin Password (optional)',
                            hintText: 'Leave blank to keep existing password',
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Theme.of(context).dividerColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Active Wireless Connection', style: TextStyle(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 6),
                              Text('Server URL: ${_lanUrl.isEmpty ? widget.api.serverUrl : _lanUrl}',
                                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                              if (_deviceToken.isNotEmpty)
                                Text('Device Token: $_deviceToken',
                                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5)),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      if (_step > 0)
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                            onPressed: () => setState(() => _step--),
                            child: const Text('Back'),
                          ),
                        ),
                      if (_step > 0) const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AnzeilColors.signal,
                            foregroundColor: AnzeilColors.ink,
                            minimumSize: const Size.fromHeight(48),
                          ),
                          onPressed: _saving
                              ? null
                              : () {
                                  if (_step < 3) {
                                    setState(() => _step++);
                                  } else {
                                    _saveAll(closeAfter: true);
                                  }
                                },
                          child: Text(
                            _saving
                                ? 'Saving...'
                                : (_step < 3 ? 'Next Step' : 'Save & Apply Setup'),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
