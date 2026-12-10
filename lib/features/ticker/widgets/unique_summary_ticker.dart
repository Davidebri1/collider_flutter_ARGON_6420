import 'package:material_ui/material_ui.dart';
import '../../../core/vision/vision_kit.dart';
import '../../../models/model_def.dart';
import '../../../models/ticker_item.dart';

/// Compact recognizable badge name/abbreviation for column vote badges & composer ribbon.
String modelShortBadge(ModelDef def) {
  final id = def.id.toLowerCase();
  final label = def.label;
  if (id.contains('bolt')) return 'Bolt';
  if (id.contains('super')) return 'Super';
  if (id.contains('ultra')) return 'Ultra';
  if (id.contains('nano') && id.contains('nemotron')) return 'Nano';
  if (id.contains('lightning')) return 'Light';
  if (id.contains('mistral')) return 'Mistral';
  if (id.contains('minimax')) return 'MM3.1';
  if (id.contains('step-5') || id.contains('stepfun')) return 'Step 5';
  if (id.contains('gpt-oss')) return 'GPT OSS';
  if (id.contains('glm')) return 'GLM';
  if (id.contains('gpt-5-nano')) return 'GPT-5N';
  if (id.contains('gemini-3-6')) return 'G3.6';
  if (id.contains('grok')) return 'Grok';
  if (id.contains('deepseek')) return 'DS-V3';
  if (id.contains('qwen')) return 'Qwen';
  if (id.contains('llama')) return 'Llama';
  if (def.short.isNotEmpty && def.short.length <= 7) return def.short;
  final parts = label.trim().split(RegExp(r'\s+'));
  return parts.length > 1 ? parts.last : label;
}

String _fallbackSummaryFromConversation(TickerItem item) {
  for (int i = item.conversation.length - 1; i >= 0; i--) {
    final m = item.conversation[i];
    if (m.sender == 'model' && m.text.trim().isNotEmpty) {
      var clean = m.text
          .replaceAll(RegExp(r'\*\*|__|`'), '')
          .replaceFirst(RegExp(r'^\s*(#+|[-*>])\s+'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final sent = RegExp(r'^(.{12,130}?[.!?])(?:\s|$)').firstMatch(clean);
      if (sent != null) return sent.group(1)!.trim();
      return clean.length > 120 ? '${clean.substring(0, 117).trimRight()}...' : clean;
    }
  }
  return '';
}

/// One unique simplified latest-message takeaway paired with the models holding that position.
class UniqueSummaryGroup {
  final String summary;
  final List<TickerItem> items;

  const UniqueSummaryGroup({required this.summary, required this.items});
}

/// Groups active [TickerItem] responses by unique simplified latest-message takeaway.
/// Uses the Consensus Summary Agent's objective `serverGroups` when available,
/// sorting largest agreement first so the majority position sits prominently at column 0.
List<UniqueSummaryGroup> groupUniqueSummaries(
  List<TickerItem> items, {
  List<List<String>> serverGroups = const [],
  Map<String, String> serverSummaries = const {},
}) {
  if (items.isEmpty) return const [];
  final byId = <String, TickerItem>{for (final it in items) it.modelDef.id: it};
  final assigned = <String>{};
  final result = <UniqueSummaryGroup>[];

  String effectiveSummary(TickerItem it) {
    final srv = (serverSummaries[it.modelDef.id] ?? '').trim();
    if (srv.isNotEmpty) return srv;
    final direct = it.summary.trim();
    if (direct.isNotEmpty) return direct;
    return _fallbackSummaryFromConversation(it);
  }

  if (serverGroups.isNotEmpty) {
    for (final rawGroup in serverGroups) {
      final matched = <TickerItem>[];
      String? header;
      for (final mid in rawGroup) {
        final item = byId[mid];
        if (item == null || !assigned.add(mid)) continue;
        matched.add(item);
        final candidate = effectiveSummary(item);
        if ((header == null || header.isEmpty) && candidate.isNotEmpty) {
          header = candidate;
        }
      }
      if (matched.isNotEmpty) {
        result.add(UniqueSummaryGroup(
          summary: (header != null && header.isNotEmpty) ? header : 'Generating summary…',
          items: matched,
        ));
      }
    }
  }

  final remaining = [for (final it in items) if (!assigned.contains(it.modelDef.id)) it];
  final groups = <String, List<TickerItem>>{};
  final displaySummary = <String, String>{};

  String normalize(String s) {
    final lower = s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return lower.replaceAll(RegExp(r'[^a-z0-9 ]'), '').trim();
  }

  for (final item in remaining) {
    final raw = effectiveSummary(item);
    if (raw.isEmpty) {
      final pendingKey = item.isStreaming ? '__pending_streaming' : '__pending_ready';
      displaySummary[pendingKey] = item.isStreaming ? 'Generating summary…' : 'Awaiting response';
      (groups[pendingKey] ??= []).add(item);
      continue;
    }
    final norm = normalize(raw);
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

  for (final entry in groups.entries) {
    result.add(UniqueSummaryGroup(summary: displaySummary[entry.key]!, items: entry.value));
  }

  result.sort((a, b) => b.items.length.compareTo(a.items.length));
  return result;
}

/// Side-by-side columnar viewpoints on equal hierarchical footing:
/// - High-contrast editorial `Consensus` badge pinned on the winning majority column
/// - Ratio indicator (`3/6`, `2/6`) instead of raw counts
/// - Interactive Group Selector Toggle (lit elevated vs dim recessed) syncing to composer ribbon
/// - Color-coded short model badges beneath each summary header.
class UniqueSummaryTicker extends StatelessWidget {
  final List<TickerItem> items;
  final List<List<String>> serverGroups;
  final Map<String, String> serverSummaries;
  final String? expandedModelId;
  final Set<String> excludedGroupModelIds;
  final ValueChanged<String> onTapModelChip;
  final ValueChanged<List<String>>? onToggleGroup;
  final VoidCallback? onOpenConsensusMap;
  final bool compact;
  final bool edgeFade;
  final int maxPerRow;

  const UniqueSummaryTicker({
    super.key,
    required this.items,
    this.serverGroups = const [],
    this.serverSummaries = const {},
    this.expandedModelId,
    this.excludedGroupModelIds = const {},
    required this.onTapModelChip,
    this.onToggleGroup,
    this.onOpenConsensusMap,
    this.compact = false,
    this.edgeFade = true,
    this.maxPerRow = 3,
  });

  @override
  Widget build(BuildContext context) {
    final groups = groupUniqueSummaries(
      items,
      serverGroups: serverGroups,
      serverSummaries: serverSummaries,
    );
    if (groups.isEmpty) return const SizedBox.shrink();

    final totalModels = items.length;
    final hasAnyFinished = items.any((it) => it.summary.trim().isNotEmpty || _fallbackSummaryFromConversation(it).isNotEmpty);

    Widget buildColumn(int index, UniqueSummaryGroup g) {
      final groupIds = [for (final it in g.items) it.modelDef.id];
      final bool isGroupSelected = groupIds.any((id) => !excludedGroupModelIds.contains(id));
      final bool isWinner = index == 0 && totalModels > 1 && hasAnyFinished;
      final String ratioLabel = '${g.items.length}/$totalModels';

      return AnimatedOpacity(
        duration: VMotion.fast,
        curve: Curves.easeOutCubic,
        opacity: isGroupSelected ? 1.0 : 0.44,
        child: AnimatedContainer(
          duration: VMotion.fast,
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.fromLTRB(compact ? 7 : 8, 5, compact ? 7 : 8, 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: isGroupSelected ? const Color(0x16FFFFFF) : const Color(0x06000000),
            border: Border.all(
              color: isWinner && isGroupSelected
                  ? const Color(0x42FFFFFF)
                  : (isGroupSelected ? const Color(0x1EFFFFFF) : const Color(0x0FFFFFFF)),
              width: isWinner ? 0.85 : 0.6,
            ),
            boxShadow: isGroupSelected
                ? [
                    BoxShadow(
                      color: const Color(0x28000000),
                      blurRadius: isWinner ? 14 : 8,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Column Top Meta: Winner editorial `Consensus` badge + ratio (`3/6`) + Group Selector Toggle
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (isWinner)
                          VPress(
                            onTap: onOpenConsensusMap,
                            tooltip: 'View viewpoint map',
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0A0A0D),
                                borderRadius: BorderRadius.circular(VRadius.full),
                                border: Border.all(color: const Color(0x99FFFFFF), width: 0.75),
                                boxShadow: const [
                                  BoxShadow(color: Color(0x44FFFFFF), blurRadius: 8, spreadRadius: -1),
                                  BoxShadow(color: Color(0x99000000), blurRadius: 6, offset: Offset(0, 2)),
                                ],
                              ),
                              child: Text(
                                'Consensus',
                                style: VType.caption(
                                  weight: FontWeight.w700,
                                  color: Colors.white,
                                ).copyWith(
                                  fontSize: compact ? 9.8 : 10.6,
                                  height: 1.15,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            ),
                          ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: isWinner ? const Color(0x28FFFFFF) : const Color(0x14FFFFFF),
                            borderRadius: BorderRadius.circular(VRadius.full),
                          ),
                          child: Text(
                            ratioLabel,
                            style: VType.caption(
                              weight: FontWeight.w600,
                              color: isWinner ? Colors.white : VColors.textSecondary,
                            ).copyWith(
                              fontSize: compact ? 10.0 : 10.8,
                              height: 1.15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onToggleGroup != null) ...[
                    const SizedBox(width: 4),
                    VPress(
                      onTap: () => onToggleGroup!(groupIds),
                      tooltip: isGroupSelected ? 'Exclude group from reply' : 'Include group in reply',
                      child: AnimatedContainer(
                        duration: VMotion.fast,
                        width: 22,
                        height: 14,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(VRadius.full),
                          color: isGroupSelected ? const Color(0xD9FFFFFF) : const Color(0x26FFFFFF),
                          boxShadow: isGroupSelected
                              ? const [BoxShadow(color: Color(0x66FFFFFF), blurRadius: 8)]
                              : null,
                        ),
                        child: AnimatedAlign(
                          duration: VMotion.fast,
                          curve: Curves.easeOutCubic,
                          alignment: isGroupSelected ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isGroupSelected ? const Color(0xFF0A0A0D) : const Color(0x88FFFFFF),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 5),
              // Summary Header Text (flows cleanly inside column card)
              Text(
                g.summary,
                style: VType.body(
                  color: isGroupSelected ? VColors.textPrimary : VColors.textSecondary,
                  weight: FontWeight.w500,
                ).copyWith(
                  fontSize: compact ? 11.4 : 12.0,
                  height: 1.24,
                ),
              ),
              const SizedBox(height: 5),
              // Colored Model Abbreviation Badges
              Wrap(
                spacing: 4,
                runSpacing: 4,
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
        ),
      );
    }

    // Establish hierarchy across side-by-side columns; wrap cleanly into additional rows below (never scroll horizontally).
    // When split beside an open ConversationView (`compact`), give each group the full left column width so text stays readable;
    // in Home columnar view, show 2-3 columns side-by-side horizontally.
    final int perRow = compact ? 1 : (groups.length <= 1 ? 1 : groups.length.clamp(1, maxPerRow));
    final rowsList = <List<int>>[];
    for (int i = 0; i < groups.length; i += perRow) {
      rowsList.add([for (int j = i; j < i + perRow && j < groups.length; j++) j]);
    }

    return ClipRect(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!compact && onOpenConsensusMap != null && totalModels > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 1, 2, 5),
                child: Row(
                  children: [
                    Text(
                      '$totalModels models',
                      style: VType.caption(color: VColors.textTertiary, weight: FontWeight.w500).copyWith(fontSize: 10.8),
                    ),
                    const Spacer(),
                    VPress(
                      onTap: onOpenConsensusMap,
                      tooltip: 'Viewpoint Map',
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0x18FFFFFF),
                          borderRadius: BorderRadius.circular(VRadius.full),
                          border: Border.all(color: const Color(0x2EFFFFFF), width: 0.6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.hub_outlined, size: 12, color: VColors.textPrimary),
                            const SizedBox(width: 4),
                            Text(
                              'Map',
                              style: VType.caption(weight: FontWeight.w600, color: VColors.textPrimary).copyWith(fontSize: 10.8),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            for (int r = 0; r < rowsList.length; r++) ...[
              if (r > 0) const SizedBox(height: 6),
              if (perRow == 1)
                buildColumn(rowsList[r][0], groups[rowsList[r][0]])
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int c = 0; c < rowsList[r].length; c++) ...[
                      if (c > 0) const SizedBox(width: 6),
                      Expanded(child: buildColumn(rowsList[r][c], groups[rowsList[r][c]])),
                    ],
                    if (rowsList[r].length < perRow)
                      for (int pad = rowsList[r].length; pad < perRow; pad++) ...[
                        const SizedBox(width: 6),
                        const Spacer(),
                      ],
                  ],
                ),
            ],
          ],
        ),
      ),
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
    final hue = item.modelDef.providerColor;
    final badgeName = modelShortBadge(item.modelDef);
    return VPress(
      onTap: onTap,
      tooltip: item.modelDef.label,
      child: AnimatedContainer(
        duration: VMotion.fast,
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(horizontal: compact ? 6.5 : 7.5, vertical: compact ? 3 : 3.5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(VRadius.full),
          color: selected
              ? Color.alphaBlend(hue.withValues(alpha: 0.36), const Color(0x55121622))
              : Color.alphaBlend(hue.withValues(alpha: 0.16), const Color(0x38121622)),
          border: Border.all(
            color: selected ? hue.withValues(alpha: 0.92) : hue.withValues(alpha: 0.45),
            width: selected ? 1.0 : 0.65,
          ),
          boxShadow: selected
              ? [BoxShadow(color: hue.withValues(alpha: 0.38), blurRadius: 8, spreadRadius: -1)]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: compact ? 5.5 : 6.5,
              height: compact ? 5.5 : 6.5,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: item.isStreaming ? hue.withValues(alpha: 0.72) : hue,
                boxShadow: [BoxShadow(color: hue.withValues(alpha: 0.55), blurRadius: 5)],
              ),
            ),
            Text(
              badgeName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: VType.caption(
                weight: selected ? FontWeight.w700 : FontWeight.w600,
                color: Colors.white,
              ).copyWith(
                fontSize: compact ? 10.5 : 11.2,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
