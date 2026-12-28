import 'package:flutter/material.dart';

import '../../app_language.dart';
import '../../models.dart';
import '../widgets/cover_image.dart';

class MergedEpisodeList extends StatelessWidget {
  const MergedEpisodeList({
    super.key,
    required this.choices,
    required this.current,
    required this.onSelected,
    this.padding = const EdgeInsets.fromLTRB(16, 4, 16, 24),
  });

  final List<DramaSeason> choices;
  final String current;
  final ValueChanged<DramaSeason> onSelected;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => ListView.separated(
    padding: padding,
    itemCount: choices.length,
    separatorBuilder: (_, _) => const SizedBox(height: 8),
    itemBuilder: (context, index) => _tile(context, choices[index]),
  );

  Widget _tile(BuildContext context, DramaSeason season) {
    final colors = Theme.of(context).colorScheme;
    final selected = season.drama.id == current;
    final source = SourceSite.byId(season.drama.source).name;
    final foreground = selected ? colors.onPrimaryContainer : colors.onSurface;
    return Material(
      color: selected ? colors.primaryContainer : colors.surfaceContainer,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: selected ? null : () => onSelected(season),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
          child: Row(
            spacing: 12,
            children: [
              SizedBox(
                width: 54,
                height: 81,
                child: DramaCover(
                  drama: season.drama,
                  radius: 9,
                  details: false,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 5,
                  children: [
                    Text(
                      season.drama.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        color: foreground,
                      ),
                    ),
                    Text(
                      source,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: selected
                            ? colors.onPrimaryContainer.withValues(alpha: .78)
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    tr('当前'),
                    style: TextStyle(
                      color: colors.onPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
