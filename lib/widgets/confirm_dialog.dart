import 'package:flutter/material.dart';

import '../l10n/l10n_ext.dart';

Future<bool> confirmDialog(BuildContext context,
    {required String title, required String message, required String action}) async {
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.l.cancel)),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
          ],
        ),
      ) ==
      true;
}
