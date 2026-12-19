import 'package:flutter/material.dart';

import '../l10n/l10n_ext.dart';
import '../utils/localized_name.dart';

import 'framed_card.dart';
import 'product_image.dart';

/// Compact framed category item: thumbnail, name in both languages, edit icon.
class CategoryCard extends StatelessWidget {
  final String nameEn;
  final String nameAr;
  final int? imageResourceId;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  const CategoryCard({
    super.key,
    required this.nameEn,
    required this.nameAr,
    required this.imageResourceId,
    required this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // The interface language's name leads; the other one sits under it.
    final arabicFirst = uiLanguage == 'ar' && nameAr.isNotEmpty;
    final title = arabicFirst ? nameAr : nameEn;
    final other = arabicFirst ? (nameEn == nameAr ? '' : nameEn) : nameAr;
    return FramedCard(
      onTap: onTap,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 48,
              height: 48,
              child: imageResourceId != null
                  ? ProductImage(imageResourceId: imageResourceId, fit: BoxFit.cover)
                  : Container(
                      color: scheme.surfaceContainerHighest,
                      child: Icon(Icons.category_outlined,
                          color: scheme.onSurfaceVariant, size: 24),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                if (other.isNotEmpty)
                  Text(other,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: arabicFirst ? TextDirection.ltr : TextDirection.rtl,
                      style: TextStyle(fontSize: 12, color: scheme.outline)),
              ],
            ),
          ),
          Icon(Icons.edit_outlined, size: 18, color: scheme.onSurfaceVariant),
          if (onDelete != null)
            IconButton(
              icon: Icon(Icons.delete_outline, size: 18, color: scheme.error),
              tooltip: context.l.delete,
              visualDensity: VisualDensity.compact,
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}
