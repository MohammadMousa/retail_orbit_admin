import 'dart:async';
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n_ext.dart';
import '../router/routes.dart';
import '../services/api_client.dart';
import '../state/auth_state.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/admin_sidebar.dart';
import '../widgets/error_dialog.dart';

/// Backups kept on the server: make one, save a copy, bring one back.
class BackupsScreen extends StatefulWidget {
  const BackupsScreen({super.key});

  @override
  State<BackupsScreen> createState() => _BackupsScreenState();
}

class _BackupsScreenState extends State<BackupsScreen> {
  bool _loading = true;
  bool _working = false;
  List<Map<String, dynamic>> _items = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  String? get _token => context.read<AuthState>().token;

  Future<void> _load() async {
    final token = _token;
    if (token == null) return;
    try {
      final items = await ApiClient().getBackups(token);
      if (mounted) setState(() { _items = items; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      await showErrorDialog(context, '$e');
    }
  }

  Future<void> _run(Future<void> Function(String token) action) async {
    final token = _token;
    if (token == null) return;
    setState(() => _working = true);
    try {
      await action(token);
    } catch (e) {
      if (mounted) await showErrorDialog(context, '$e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _create() => _run((token) async {
        await ApiClient().createBackup(token);
        await _load();
      });

  Future<void> _download(String name) => _run((token) async {
        final bytes = await ApiClient().downloadBackup(token, name);
        final url = html.Url.createObjectUrlFromBlob(
            html.Blob([bytes], 'application/octet-stream'));
        html.AnchorElement(href: url)
          ..setAttribute('download', name)
          ..click();
        html.Url.revokeObjectUrl(url);
      });

  Future<void> _upload() async {
    final picked = await FilePicker.platform.pickFiles(withData: true);
    final bytes = picked?.files.firstOrNull?.bytes;
    if (bytes == null || !mounted) return;
    await _run((token) async {
      await ApiClient().uploadBackup(token, bytes);
      await _load();
    });
  }

  Future<void> _restore(String name) async {
    final l = context.l;
    final typed = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          icon: Icon(Icons.warning_amber_rounded,
              color: Theme.of(ctx).colorScheme.error, size: 32),
          title: Text(l.bkRestoreTitle),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(l.bkRestoreWarning(name)),
              const SizedBox(height: 12),
              TextField(
                controller: typed,
                autofocus: true,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(labelText: l.bkTypeRestore),
                onChanged: (_) => setDialog(() {}),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error),
              onPressed: typed.text.trim() == 'RESTORE'
                  ? () => Navigator.pop(ctx, true)
                  : null,
              child: Text(l.bkRestore),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await _run((token) async {
      await ApiClient().restoreBackup(token, name);
      if (!mounted) return;
      // The restore ends every session, this one included.
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: Text(l.bkRestored),
          content: Text(l.bkSignInAgain),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l.ok)),
          ],
        ),
      );
      if (!mounted) return;
      context.read<AuthState>().logout();
      unawaited(Navigator.of(context)
          .pushNamedAndRemoveUntil(Routes.login, (_) => false));
    });
  }

  String _size(num bytes) => bytes >= 1024 * 1024
      ? '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB'
      : '${(bytes / 1024).ceil()} KB';

  String _when(String iso) {
    final at = DateTime.tryParse(iso)?.toLocal();
    if (at == null) return iso;
    final m = MaterialLocalizations.of(context);
    return '${m.formatMediumDate(at)}  ${TimeOfDay.fromDateTime(at).format(context)}';
  }

  String _kind(String name) => name.startsWith('before-restore')
      ? context.l.bkBeforeRestore
      : name.startsWith('uploaded')
          ? context.l.bkUploaded
          : context.l.bkBackup;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const AdminSidebar(currentRoute: Routes.backups),
        Expanded(child: _page(context)),
      ]),
    );
  }

  Widget _page(BuildContext context) {
    final l = context.l;
    if (_loading) return const Center(child: CircularProgressIndicator());
    return ListView(padding: const EdgeInsets.all(16), children: [
      Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(l.navBackups, style: Theme.of(context).textTheme.titleLarge),
        FilledButton.icon(
          onPressed: _working ? null : _create,
          icon: const Icon(Icons.save_outlined),
          label: Text(l.bkBackupNow),
        ),
        OutlinedButton.icon(
          onPressed: _working ? null : _upload,
          icon: const Icon(Icons.upload_file_outlined),
          label: Text(l.bkUpload),
        ),
        if (_working)
          const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
      ]),
      const SizedBox(height: 8),
      Text(l.bkHelp),
      const SizedBox(height: 16),
      if (_items.isEmpty) Text(l.bkNone),
      for (final item in _items)
        Card(
          child: ListTile(
            leading: const Icon(Icons.inventory_2_outlined),
            title: Text('${_kind('${item['name']}')}  ·  ${_when('${item['createdAt']}')}'),
            subtitle: Directionality(
              textDirection: TextDirection.ltr,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('${item['name']}  ·  ${_size(item['size'] as num)}'),
              ),
            ),
            trailing: Wrap(spacing: 4, children: [
              IconButton(
                tooltip: l.bkDownload,
                icon: const Icon(Icons.download_outlined),
                onPressed: _working ? null : () => _download('${item['name']}'),
              ),
              IconButton(
                tooltip: l.bkRestore,
                icon: const Icon(Icons.settings_backup_restore),
                onPressed: _working ? null : () => _restore('${item['name']}'),
              ),
              IconButton(
                tooltip: l.delete,
                icon: const Icon(Icons.delete_outline),
                onPressed: _working
                    ? null
                    : () async {
                        final token = _token;
                        if (token == null) return;
                        final gone = await confirmAndDelete(context,
                            title: l.bkDeleteTitle,
                            message: '${item['name']}',
                            action: () => ApiClient().deleteBackup(token, '${item['name']}'));
                        if (gone) await _load();
                      },
              ),
            ]),
          ),
        ),
    ]);
  }
}
