import 'package:material_ui/material_ui.dart';
import '../../../core/vision/vision_kit.dart';
import '../../../models/ticker_item.dart';

/// One unique simplified latest-message takeaway paired with the models holding that position.
class UniqueSummaryGroup {
  final String summary;
  final List<TickerItem> items;

  const UniqueSummaryGroup({required this.summary, required this.items});
}

/// Groups active [TickerItem] responses by unique simplified latest-message takeaway.
/// Models that share an identical or near-identical takeaway share one header and list
/// their clickable model chips directly beneath it.
List<UniqueSummaryGroup> groupUniqueSummaries(List<TickerItem> items) {
  final groups = <String, List<TickerItem>>{};
  final displaySummary = <String, String>{};

  String normalize(String s) {
    final lower = s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return lower.replaceAll(RegExp(r'[^a-z0-9 ]'), '').trim();
  }

  for (final item in items) {
    final raw = item.summary.trim();
    if (raw.isEmpty) {
      final pendingKey = '__pending_${item.modelDef.id}';
      displaySummary[pendingKey] = item.isStreaming ? 'Thinking…' : 'Open conversation…';
      (groups[pendingKey] ??= []).add(item);
      continue;
    }
    final norm = normalize(raw);
    // Match exact normalized key or high prefix/token overlap (>=80%) so shared meanings merge cleanly.
    String? matchedKey;
    if (groups.containsKey(norm)) {
      matchedKey = norm;
    } else {
      final wordsA = norm.split(' ').where((w) => w.length > 2).toSet();
      if (wordsA.isNotEmpty) {
        for (final existingKey in groups.keys) {
          if (existingKey.startsWith('__pending_')) continue;
          final wordsB = existingKey.split(' ').where((w) => w.length > 2).toSet();
          if (wordsB.isEmpty) continue;
          final inter = wordsA.intersection(wordsB).length;
          final minLen = wordsA.length < wordsB.length ? wordsA.length : wordsB.length;
          if (minLen >= 4 && inter / minLen >= 0.80) {
            matchedKey = existingKey;
            break;
          }
        }
      }
    }
    final key = matchedKey ?? norm;
    displaySummary.putIfAbsent(key, () => raw);
    (groups[key] ??= []).add(item);
  }

  return [
    for (final entry in groups.entries)
      UniqueSummaryGroup(summary: displaySummary[entry.key]!, items: entry.value),
  ];
}

/// New Ticker layout:
/// - Unique simplified latest-message summary headers
/// - Clickable colored full-name Model Vote Chips listed directly beneath each header
/// - Vertical scroller handles >2–3 viewpoints seamlessly with zero numeric counts.
class UniqueSummaryTicker extends StatelessWidget {
  final List<TickerItem> items;
  final String? expandedModelId;
  final ValueChanged<String> onTapModelChip;
  final bool compact;
  final bool edgeFade;

  const UniqueSummaryTicker({
    super.key,
    required this.items,
    this.expandedModelId,
    required this.onTapModelChip,
    this.compact = false,
    this.edgeFade = true,
  });

  @override
  Widget build(BuildContext context) {
    final groups = groupUniqueSummaries(items);
    final list = ListView.separated(
      shrinkWrap: true,
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: groups.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final g = groups[i];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                g.summary,
                style: VOneLine.rowStyle.copyWith(
                  color: VColors.textPrimary,
                  fontSize: compact ? 10.5 : 11.2,
                  fontWeight: FontWeight.w500,
                  height: 1.32,
                ),
              ),
              const SizedBox(height: 5),
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: [
                  for (final item in g.items)
                    _ModelVoteChip(
                      item: item,
                      selected: item.modelDef.id == expandedModelId,
                      compact: compact,
                      onTap: () => onTapModelChip(item.modelDef.id),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );

    if (!edgeFade) return list;
    return EdgeFade(
      fadeHeight: 12,
      focus: FadeFocus.top,
      child: list,
    );
  }
}

class _ModelVoteChip extends StatelessWidget {
  final TickerItem item;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  const _ModelVoteChip({
    required this.item,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = item.modelDef.providerColor;
    final labelColor = Color.lerp(VColors.textPrimary, accent, selected ? 0.55 : 0.25) ?? VColors.textPrimary;
    return VPress(
      onTap: onTap,
      tooltip: item.modelDef.label,
      child: AnimatedContainer(
        duration: VMotion.fast,
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 8, vertical: compact ? 3 : 4),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.20) : accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(VRadius.full),
          border: Border.all(
            color: selected ? accent.withValues(alpha: 0.65) : accent.withValues(alpha: 0.26),
            width: selected ? 0.9 : 0.6,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.only(right: 5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent,
                boxShadow: selected ? [BoxShadow(color: accent.withValues(alpha: 0.65), blurRadius: 5)] : null,
              ),
            ),
            Flexible(
              child: Text(
                item.modelDef.label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: VType.caption(color: labelColor, weight: selected ? FontWeight.w600 : FontWeight.w500)
                    .copyWith(fontSize: compact ? 9.6 : 10.2, height: 1.15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
