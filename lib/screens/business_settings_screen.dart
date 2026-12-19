import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n_ext.dart';
import '../models/payment_method.dart';
import '../router/routes.dart';
import '../services/api_client.dart';
import '../state/auth_state.dart';
import '../utils/locale_format.dart';
import '../widgets/admin_sidebar.dart';
import '../widgets/error_dialog.dart';
import '../widgets/form_page.dart';

/// Country, currency, tax, time zone and payment methods in one place.
/// Choosing a country only fills in the other fields; nothing is saved until
/// Save is pressed.
class BusinessSettingsScreen extends StatefulWidget {
  const BusinessSettingsScreen({super.key});

  @override
  State<BusinessSettingsScreen> createState() => _BusinessSettingsScreenState();
}

class _Country {
  final String currency;
  final double vatPercent;
  final String timeZone;
  const _Country(this.currency, this.vatPercent, this.timeZone);
}

const _countries = <String, _Country>{
  'EG': _Country('EGP', 14, 'Africa/Cairo'),
  'SA': _Country('SAR', 15, 'Asia/Riyadh'),
  'AE': _Country('AED', 5, 'Asia/Dubai'),
  'KW': _Country('KWD', 0, 'Asia/Kuwait'),
  'QA': _Country('QAR', 0, 'Asia/Qatar'),
  'BH': _Country('BHD', 10, 'Asia/Bahrain'),
  'OM': _Country('OMR', 5, 'Asia/Muscat'),
  'JO': _Country('JOD', 16, 'Asia/Amman'),
};

class _BusinessSettingsScreenState extends State<BusinessSettingsScreen> {
  bool _loading = true;
  bool _saving = false;
  String? _loadError;
  String? _country;
  String? _currency;
  String? _timeZone;
  bool _taxRegistered = true;
  bool _pricesWithoutVat = false;
  final _vat = TextEditingController();
  String _savedCurrency = '';
  String _savedVat = '';
  List<AdminPaymentMethodView> _methods = const [];
  final _busy = <int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _vat.dispose();
    super.dispose();
  }

  String? get _token => context.read<AuthState>().token;

  static String _percent(num fraction) {
    // 0.14 * 100 is not exactly 14 in binary: round before looking.
    final v = (fraction * 10000).round() / 100;
    return v == v.roundToDouble() ? '${v.round()}' : '$v';
  }

  Future<void> _load() async {
    final token = _token;
    if (token == null) return;
    setState(() { _loading = true; _loadError = null; });
    try {
      final api = ApiClient();
      final info = await api.getOrganizationInfo(token);
      final rows = await api.getOrganizationProperties(token);
      final props = {
        for (final r in rows) '${r['key']}': '${r['value'] ?? ''}'
      };
      final methods = mounted && context.read<AuthState>().canManagePaymentMethods
          ? await api.getCompanyPaymentMethods(token)
          : const <AdminPaymentMethodView>[];
      if (!mounted) return;
      setState(() {
        _currency = _savedCurrency = '${info['currency'] ?? ''}';
        _vat.text = _savedVat = _percent((info['vatRate'] as num?) ?? 0);
        _country = _countries.containsKey(props['country']) ? props['country'] : null;
        _timeZone = props['time_zone'] ?? 'Africa/Cairo';
        _taxRegistered = props['tax_registered'] != 'false';
        _pricesWithoutVat = props['prices_exclude_vat'] == 'true';
        _methods = methods;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _loadError = '$e'; _loading = false; });
    }
  }

  void _chooseCountry(String? code) {
    final c = _countries[code];
    if (c == null) return;
    setState(() {
      _country = code;
      _currency = c.currency;
      _timeZone = c.timeZone;
      _vat.text = _percent(c.vatPercent / 100);
      _taxRegistered = c.vatPercent > 0;
    });
  }

  Future<void> _save() async {
    final token = _token;
    if (token == null) return;
    final l = context.l;
    final percent = double.tryParse(_vat.text.trim().replaceAll(',', '.'));
    if (percent == null || percent < 0 || percent > 100) {
      await showErrorDialog(context, l.bsVatInvalid);
      return;
    }
    setState(() => _saving = true);
    try {
      final api = ApiClient();
      // Only what changed: a new rate or currency is copied to every branch.
      final info = <String, dynamic>{
        if (_currency != _savedCurrency) 'currency': _currency,
        if (_percent(percent / 100) != _savedVat) 'vatRate': percent / 100,
      };
      if (info.isNotEmpty) await api.patchOrganizationInfo(token, info);
      await api.putOrganizationProperties(token, {
        if (_country != null) 'country': _country!,
        'time_zone': _timeZone ?? 'Africa/Cairo',
        'tax_registered': '$_taxRegistered',
        'prices_exclude_vat': '$_pricesWithoutVat',
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.bsSaved)));
      await _load();
    } catch (e) {
      if (mounted) await showErrorDialog(context, '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggle(AdminPaymentMethodView method, bool on) async {
    final token = _token;
    if (token == null) return;
    setState(() => _busy.add(method.id));
    try {
      final api = ApiClient();
      await api.updateCompanyPaymentMethod(method.id, {'active': on}, token: token);
      final methods = await api.getCompanyPaymentMethods(token);
      if (mounted) setState(() => _methods = methods);
    } catch (e) {
      if (mounted) await showErrorDialog(context, '$e');
    } finally {
      if (mounted) setState(() => _busy.remove(method.id));
    }
  }

  String _countryName(String code) {
    final l = context.l;
    return switch (code) {
      'EG' => l.bsCountryEG,
      'SA' => l.bsCountrySA,
      'AE' => l.bsCountryAE,
      'KW' => l.bsCountryKW,
      'QA' => l.bsCountryQA,
      'BH' => l.bsCountryBH,
      'OM' => l.bsCountryOM,
      _ => l.bsCountryJO,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const AdminSidebar(currentRoute: Routes.businessSettings),
        Expanded(child: _page(context)),
      ]),
    );
  }

  Widget _page(BuildContext context) {
    final l = context.l;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_loadError != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SelectableText(_loadError!),
          const SizedBox(height: 12),
          FilledButton(onPressed: _load, child: Text(l.bsRetry)),
        ]),
      );
    }
    final currencies = {
      for (final c in _countries.values) c.currency, 'USD', 'EUR',
      if (_currency != null && _currency!.isNotEmpty) _currency!,
    }.toList();
    final zones = {
      for (final c in _countries.values) c.timeZone, 'UTC',
      if (_timeZone != null) _timeZone!,
    }.toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
        child: Row(children: [
          Text(l.navBusinessSettings,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const Spacer(),
          FilledButton(onPressed: _saving ? null : _save, child: Text(l.bsSave)),
        ]),
      ),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: kFormMaxWidth),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                FormSectionLabel(l.bsCountrySection),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('country$_country'),
                  initialValue: _country,
                  decoration: InputDecoration(
                      labelText: l.bsCountry, helperText: l.bsCountryHelp, helperMaxLines: 3),
                  items: [
                    for (final code in _countries.keys)
                      DropdownMenuItem(value: code, child: Text(_countryName(code))),
                  ],
                  onChanged: _chooseCountry,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('currency$_currency'),
                  initialValue: currencies.contains(_currency) ? _currency : null,
                  decoration: InputDecoration(labelText: l.bsCurrency),
                  items: [
                    for (final c in currencies) DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() => _currency = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('zone$_timeZone'),
                  initialValue: _timeZone,
                  decoration: InputDecoration(labelText: l.bsTimeZone),
                  items: [
                    for (final z in zones) DropdownMenuItem(value: z, child: Text(z)),
                  ],
                  onChanged: (v) => setState(() => _timeZone = v),
                ),
                const SizedBox(height: 24),
                FormSectionLabel(l.bsTaxSection),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.bsTaxRegistered),
                  subtitle: Text(l.bsTaxRegisteredHelp),
                  value: _taxRegistered,
                  onChanged: (v) => setState(() => _taxRegistered = v),
                ),
                TextField(
                  controller: _vat,
                  enabled: _taxRegistered,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: l.bsVatRate, suffixText: '%', helperText: l.bsVatHelp),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.bsPricesWithoutVat),
                  value: _pricesWithoutVat,
                  onChanged: (v) => setState(() => _pricesWithoutVat = v),
                ),
                if (context.read<AuthState>().canManagePaymentMethods) ...[
                  const SizedBox(height: 24),
                  FormSectionLabel(l.navPaymentMethods),
                  Text(l.bsPaymentsHelp, style: Theme.of(context).textTheme.bodySmall),
                  for (final m in _methods)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(nameFor(m.displayName, languageOf(context)) ?? m.key),
                      subtitle: m.available || m.unavailableReason == null
                          ? null
                          : Text(l.bsPaymentNeedsSetup),
                      value: m.effectiveActive,
                      onChanged: _busy.contains(m.id) ? null : (v) => _toggle(m, v),
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      icon: const Icon(Icons.key_outlined),
                      label: Text(l.bsPaymentKeys),
                      onPressed: () => Navigator.of(context).pushNamed(Routes.companyPayments),
                    ),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}
