import '../../core/api/collider_api.dart';
import '../../core/drafts.dart';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../core/vision/vision_kit.dart';
import '../../models/model_def.dart';
import '../../models/theme_def.dart';
import '../../models/ticker_item.dart';
import '../browser/models/browser_tab.dart';
import '../drawers/history_drawer.dart';
import '../smartgen/models/smartgen_models.dart';

enum ActiveWorkSurface {
  chat,
  smartgen,
  market,
  themes,
  browser,
  files,
}

enum SideNavTab { local, global }

/// REQ-21 contextual panel beside the rail — the visionOS menu panel
/// (visionOS Apps 97:34752 "Home / People / Environments"): a glass panel of
/// icon-circle rows, selected row lit as a capsule; content follows the surface.
class ContextualSideNav extends StatefulWidget {
  final ActiveWorkSurface activeSurface;

  // AI Chat props
  final ModelCategory activeCategory;
  final List<String> selectedModelIds;
  final Map<String, List<ConversationHistorySession>> localHistory;
  final List<ConversationHistorySession> globalHistory;
  final String consensusRatio;
  final String consensusSummary;
  final String? expandedModelId;
  final ValueChanged<ModelCategory> onSelectCategory;
  final ValueChanged<String> onToggleModel;
  final ValueChanged<ConversationHistorySession> onSelectSession;
  final VoidCallback onOpenConsensus;
  final VoidCallback onNewConversation;
  final String chatSection; // history | models

  // Smart Gen props
  final String activeSmartGenView;
  final String activeSmartGenBoardType;
  final List<SmartCard> smartGenCards;
  final ValueChanged<String>? onSelectSmartGenView;
  final ValueChanged<String>? onSelectSmartGenBoardType;
  final ValueChanged<String>? onSelectSmartGenCardId;

  // Market props
  final String activeMarketCategory;
  final ValueChanged<String>? onSelectMarketCategory;
  final ValueChanged<String>? onMarketSearchChanged;

  // Themes props
  final String activeThemeSection;
  final List<WallpaperTheme> themesList;
  final WallpaperTheme? currentTheme;
  final ValueChanged<String>? onSelectThemeSection;
  final ValueChanged<WallpaperTheme>? onSelectTheme;

  // Browser props
  final List<BrowserTab>? browserTabs;
  final String? activeBrowserTabId;
  final String browserSearchEngine;
  final ValueChanged<String>? onSelectBrowserTab;
  final ValueChanged<String>? onCloseBrowserTab;
  final ValueChanged<String>? onSelectBrowserSearchEngine;
  final ValueChanged<String>? onBrowserWebSearch;
  final VoidCallback? onClearBrowserCache;

  // Files props
  final String activeFilesCategory;
  final List<ColliderFile> filesList;
  final ValueChanged<String>? onSelectFilesCategory;
  final ValueChanged<ColliderFile>? onSelectFile;

  // Live ticker matches for chat search
  final List<TickerItem> tickerItems;
  final ValueChanged<String>? onSelectTickerModel;

  final ValueChanged<ActiveWorkSurface>? onRequestSwitchSurface;
  final VoidCallback onPaneInteraction;
  final VoidCallback? onClose;

  const ContextualSideNav({
    super.key,
    this.activeSurface = ActiveWorkSurface.chat,
    required this.activeCategory,
    required this.selectedModelIds,
    required this.localHistory,
    required this.globalHistory,
    required this.consensusRatio,
    required this.consensusSummary,
    required this.expandedModelId,
    required this.onSelectCategory,
    required this.onToggleModel,
    required this.onSelectSession,
    required this.onOpenConsensus,
    required this.onNewConversation,
    this.chatSection = 'history',
    this.activeSmartGenView = 'cards',
    this.activeSmartGenBoardType = 'kanban',
    this.smartGenCards = const [],
    this.onSelectSmartGenView,
    this.onSelectSmartGenBoardType,
    this.onSelectSmartGenCardId,
    this.activeMarketCategory = 'discover',
    this.onSelectMarketCategory,
    this.onMarketSearchChanged,
    this.activeThemeSection = 'gallery',
    this.themesList = const [],
    this.currentTheme,
    this.onSelectThemeSection,
    this.onSelectTheme,
    this.browserTabs,
    this.activeBrowserTabId,
    this.browserSearchEngine = 'google',
    this.onSelectBrowserTab,
    this.onCloseBrowserTab,
    this.onSelectBrowserSearchEngine,
    this.onBrowserWebSearch,
    this.onClearBrowserCache,
    this.activeFilesCategory = 'all',
    this.filesList = const [],
    this.onSelectFilesCategory,
    this.onSelectFile,
    this.tickerItems = const [],
    this.onSelectTickerModel,
    this.onRequestSwitchSurface,
    required this.onPaneInteraction,
    this.onClose,
  });

  @override
  State<ContextualSideNav> createState() => _ContextualSideNavState();
}

class _ContextualSideNavState extends State<ContextualSideNav> {
  SideNavTab _chatTab = SideNavTab.global;
  final TextEditingController _chatSearchCtrl = Drafts.text('sidenav.search');
  String _chatQuery = '';
  String _globalSearchFilter = 'all';

  @override
  void dispose() {
    super.dispose();
  }

  List<ConversationHistorySession> _sessions() {
    final q = _chatQuery.toLowerCase().trim();
    final source = _local ? (widget.localHistory[widget.expandedModelId] ?? const <ConversationHistorySession>[]) : widget.globalHistory;
    if (q.isEmpty) return source;
    return source
        .where((s) =>
            s.title.toLowerCase().contains(q) ||
            s.summary.toLowerCase().contains(q) ||
            s.messages.any((m) => m.text.toLowerCase().contains(q)))
        .toList();
  }

  /// Local is the open card's own history; there is no Local without an open card.
  bool get _local => widget.expandedModelId != null && _chatTab == SideNavTab.local;

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isMobile = size.width < 768;
    final isGlobalSearch = widget.activeSurface == ActiveWorkSurface.chat && widget.chatSection == 'search';
    final width = isMobile
        ? (isGlobalSearch ? math.min(264.0, size.width - 92) : math.min(220.0, size.width - 104))
        : (isGlobalSearch ? 296.0 : 260.0);
    final maxHeight = math.min(isGlobalSearch ? 480.0 : 440.0, size.height * (isGlobalSearch ? 0.62 : 0.52));

    // History / Global Search / Models header title
    final history = widget.activeSurface == ActiveWorkSurface.chat && widget.chatSection == 'history';
    final title = switch (widget.activeSurface) {
      ActiveWorkSurface.chat => isGlobalSearch ? 'Global Search' : (history ? 'History' : 'Models'),
      ActiveWorkSurface.smartgen => 'Smart Gen Search',
      ActiveWorkSurface.market => 'Discover Search',
      ActiveWorkSurface.themes => 'Theme Studio',
      ActiveWorkSurface.browser => 'Web Browser',
      ActiveWorkSurface.files => 'Files Search',
    };

    // Only as large as what it holds: the chat lists shrink to their rows.
    final hug = widget.activeSurface == ActiveWorkSurface.chat && !isGlobalSearch;
    final body = AnimatedSwitcher(
      duration: VMotion.base,
      child: KeyedSubtree(key: ValueKey('${widget.activeSurface}-${widget.chatSection}-$_local'), child: _content()),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SizedBox(
        width: width,
        height: hug ? null : maxHeight,
        child: VGlass(
          material: VMaterial.elevated,
          radius: 20,
          padding: const EdgeInsets.fromLTRB(10, 8, 8, 10),
          child: Column(
            mainAxisSize: hug ? MainAxisSize.min : MainAxisSize.max,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 28,
                child: Row(
                  children: [
                    const SizedBox(width: 2),
                    Expanded(
                      child: history && widget.expandedModelId != null
                          ? Align(alignment: Alignment.centerLeft, child: _historyTabs())
                          : Text(title, maxLines: 1, style: VType.callout(weight: FontWeight.w600)),
                    ),
                    if (widget.onClose != null)
                      VCircleButton(icon: Icons.close_rounded, size: 26, tooltip: 'Close', onTap: widget.onClose),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              hug ? Flexible(child: body) : Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content() => switch (widget.activeSurface) {
        ActiveWorkSurface.chat => _chat(),
        ActiveWorkSurface.smartgen => _smartGen(),
        ActiveWorkSurface.market => _market(),
        ActiveWorkSurface.themes => _themes(),
        ActiveWorkSurface.browser => _browser(),
        ActiveWorkSurface.files => _files(),
      };

  // ---------------- AI Chat ----------------
  Widget _historyTabs() {
    Widget tab(SideNavTab t, String label) => VPress(
          onTap: () => setState(() => _chatTab = t),
          child: AnimatedContainer(
            duration: VMotion.fast,
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _chatTab == t ? const Color(0x29FFFFFF) : Colors.transparent,
              borderRadius: BorderRadius.circular(VRadius.full),
            ),
            child: Text(label, style: VType.callout(weight: FontWeight.w600, color: _chatTab == t ? VColors.textPrimary : VColors.textSecondary)),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [tab(SideNavTab.local, 'Local'), tab(SideNavTab.global, 'Global')]);
  }

  Widget _chat() {
    if (widget.chatSection == 'models') return _models();
    if (widget.chatSection == 'search') return _globalSearch();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VSearchField(controller: _chatSearchCtrl, hint: 'Filter conversations…', height: 32, onChanged: (v) => setState(() => _chatQuery = v)),
        const SizedBox(height: 4),
        Flexible(child: _history()),
      ],
    );
  }

  Widget _globalSearch() {
    final q = _chatQuery.toLowerCase().trim();
    const filters = [
      ('all', 'All'),
      ('chats', 'Chats'),
      ('smartgen', 'Smart Gen'),
      ('files', 'Files'),
      ('apps', 'Apps'),
    ];
    final wantAll = _globalSearchFilter == 'all';
    final wantChats = wantAll || _globalSearchFilter == 'chats';
    final wantSmartGen = wantAll || _globalSearchFilter == 'smartgen';
    final wantFiles = wantAll || _globalSearchFilter == 'files';
    final wantApps = wantAll || _globalSearchFilter == 'apps';

    final liveThreads = !wantChats
        ? const <TickerItem>[]
        : widget.tickerItems.where((t) {
            if (q.isEmpty) return true;
            return t.modelDef.label.toLowerCase().contains(q) ||
                t.summary.toLowerCase().contains(q) ||
                t.conversation.any((m) => m.text.toLowerCase().contains(q));
          }).toList();

    final seenIds = <String>{};
    final matchedSessions = <ConversationHistorySession>[];
    if (wantChats) {
      for (final s in [
        ...widget.globalHistory,
        for (final list in widget.localHistory.values) ...list,
      ]) {
        if (!seenIds.add(s.id)) continue;
        if (q.isEmpty ||
            s.title.toLowerCase().contains(q) ||
            s.summary.toLowerCase().contains(q) ||
            s.messages.any((m) => m.text.toLowerCase().contains(q))) {
          matchedSessions.add(s);
        }
      }
    }

    final matchedCards = !wantSmartGen
        ? const <SmartCard>[]
        : widget.smartGenCards.where((c) {
            if (q.isEmpty) return true;
            return c.title.toLowerCase().contains(q) ||
                c.status.toLowerCase().contains(q) ||
                c.assignee.toLowerCase().contains(q) ||
                c.tags.any((tag) => tag.toLowerCase().contains(q)) ||
                c.values.values.any((v) => v.toString().toLowerCase().contains(q));
          }).toList();

    final matchedFiles = !wantFiles
        ? const <ColliderFile>[]
        : widget.filesList.where((f) {
            if (q.isEmpty) return true;
            return f.name.toLowerCase().contains(q) ||
                f.kind.toLowerCase().contains(q) ||
                f.source.toLowerCase().contains(q) ||
                f.model.toLowerCase().contains(q);
          }).toList();

    const appEntries = [
      ('Smart Gen Workspace', Icons.auto_awesome_mosaic_rounded, ActiveWorkSurface.smartgen),
      ('Files & Library', Icons.folder_rounded, ActiveWorkSurface.files),
      ('Theme Gallery', Icons.palette_rounded, ActiveWorkSurface.themes),
      ('App Discover', Icons.apps_rounded, ActiveWorkSurface.market),
      ('Web Browser', Icons.public_rounded, ActiveWorkSurface.browser),
    ];
    final matchedApps = !wantApps
        ? const <(String, IconData, ActiveWorkSurface)>[]
        : appEntries.where((a) => q.isEmpty || a.$1.toLowerCase().contains(q)).toList();

    final matchedThemes = !wantApps
        ? const <WallpaperTheme>[]
        : widget.themesList.where((t) {
            if (q.isEmpty) return false;
            return t.name.toLowerCase().contains(q) ||
                t.creator.toLowerCase().contains(q) ||
                t.collection.toLowerCase().contains(q);
          }).toList();

    Widget sectionHdr(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 3),
          child: Text(
            text.toUpperCase(),
            style: VType.metaCaption(color: VColors.textTertiary, weight: FontWeight.w700),
          ),
        );

    final hasResults = liveThreads.isNotEmpty ||
        matchedSessions.isNotEmpty ||
        matchedCards.isNotEmpty ||
        matchedFiles.isNotEmpty ||
        matchedApps.isNotEmpty ||
        matchedThemes.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VSearchField(
          controller: _chatSearchCtrl,
          hint: 'Search chats, cards, files, apps…',
          height: 32,
          onChanged: (v) => setState(() => _chatQuery = v),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 5,
          runSpacing: 5,
          children: [
            for (final f in filters)
              VPress(
                onTap: () => setState(() => _globalSearchFilter = f.$1),
                child: AnimatedContainer(
                  duration: VMotion.fast,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _globalSearchFilter == f.$1 ? const Color(0x30FFFFFF) : const Color(0x12FFFFFF),
                    borderRadius: BorderRadius.circular(VRadius.full),
                    border: Border.all(
                      color: _globalSearchFilter == f.$1 ? const Color(0x55FFFFFF) : const Color(0x18FFFFFF),
                      width: 0.75,
                    ),
                  ),
                  child: Text(
                    f.$2,
                    maxLines: 1,
                    softWrap: false,
                    style: VType.metaCaption(
                      weight: FontWeight.w600,
                      color: _globalSearchFilter == f.$1 ? VColors.textPrimary : VColors.textSecondary,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: !hasResults
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
                  child: Text(
                    q.isEmpty ? 'Type to stream results across Collider' : 'No matching $_globalSearchFilter results',
                    style: VType.caption(color: VColors.textTertiary),
                  ),
                )
              : EdgeFade(
                  fadeHeight: 10,
                  child: ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.zero,
                    children: [
                      if (liveThreads.isNotEmpty) ...[
                        sectionHdr('Active Threads (${liveThreads.length})'),
                        for (final t in liveThreads.take(6))
                          VSidebarItem(
                            icon: Icons.bolt_rounded,
                            label: t.summary.trim().isNotEmpty
                                ? '${t.modelDef.label}: ${t.summary.trim()}'
                                : t.conversation.any((m) => m.sender == 'model' && m.text.trim().isNotEmpty)
                                    ? '${t.modelDef.label}: ${t.conversation.lastWhere((m) => m.sender == 'model' && m.text.trim().isNotEmpty).text.trim()}'
                                    : t.modelDef.label,
                            selected: widget.expandedModelId == t.modelDef.id,
                            onTap: () => widget.onSelectTickerModel?.call(t.modelDef.id),
                          ),
                      ],
                      if (matchedSessions.isNotEmpty) ...[
                        sectionHdr('Chats (${matchedSessions.length})'),
                        for (final s in matchedSessions.take(6))
                          VSidebarItem(
                            icon: Icons.chat_bubble_outline_rounded,
                            label: s.title.isEmpty ? s.summary : s.title,
                            selected: false,
                            onTap: () => widget.onSelectSession(s),
                          ),
                      ],
                      if (matchedCards.isNotEmpty) ...[
                        sectionHdr('Smart Gen (${matchedCards.length})'),
                        for (final c in matchedCards.take(6))
                          VSidebarItem(
                            icon: Icons.style_rounded,
                            label: c.title.isEmpty ? 'Untitled Card' : c.title,
                            selected: false,
                            onTap: () {
                              widget.onRequestSwitchSurface?.call(ActiveWorkSurface.smartgen);
                              widget.onSelectSmartGenCardId?.call(c.id);
                            },
                          ),
                      ],
                      if (matchedFiles.isNotEmpty) ...[
                        sectionHdr('Files (${matchedFiles.length})'),
                        for (final f in matchedFiles.take(6))
                          VSidebarItem(
                            icon: f.kind == 'image'
                                ? Icons.image_outlined
                                : (f.kind == 'audio' ? Icons.music_note_rounded : Icons.description_outlined),
                            label: f.name,
                            selected: false,
                            onTap: () {
                              widget.onRequestSwitchSurface?.call(ActiveWorkSurface.files);
                              widget.onSelectFile?.call(f);
                            },
                          ),
                      ],
                      if (matchedApps.isNotEmpty) ...[
                        sectionHdr('Apps & Surfaces'),
                        for (final a in matchedApps)
                          VSidebarItem(
                            icon: a.$2,
                            label: a.$1,
                            selected: false,
                            onTap: () => widget.onRequestSwitchSurface?.call(a.$3),
                          ),
                      ],
                      if (matchedThemes.isNotEmpty) ...[
                        sectionHdr('Themes (${matchedThemes.length})'),
                        for (final t in matchedThemes.take(5))
                          VSidebarItem(
                            icon: Icons.wallpaper_rounded,
                            label: t.name,
                            selected: widget.currentTheme?.id == t.id,
                            onTap: () {
                              widget.onSelectTheme?.call(t);
                              widget.onRequestSwitchSurface?.call(ActiveWorkSurface.themes);
                            },
                          ),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  /// The models that can answer, by name. A tick marks the ones a question goes to.
  Widget _models() {
    final cats = [
      for (final c in ModelCategory.values)
        if (ModelRoster.forCategory(c).isNotEmpty) c,
    ];
    final cat = cats.contains(widget.activeCategory) || cats.isEmpty ? widget.activeCategory : cats.first;
    final models = ModelRoster.forCategory(cat);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // A category appears only when it has a model that works; one category needs no tabs.
        if (cats.length > 1) ...[
          GestureDetector(
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() < 120) return;
              final next = (cats.indexOf(cat) + (v < 0 ? 1 : -1)).clamp(0, cats.length - 1);
              widget.onPaneInteraction();
              widget.onSelectCategory(cats[next]);
            },
            child: VSegmented(
              ornament: false,
              labels: [for (final c in cats) _cap(c.name)],
              active: cats.indexOf(cat),
              onSelect: (i) {
                widget.onPaneInteraction();
                widget.onSelectCategory(cats[i]);
              },
            ),
          ),
          const SizedBox(height: VSpace.xs),
        ],
        Flexible(
          child: EdgeFade(
            fadeHeight: 10,
            child: ListView(
              shrinkWrap: true,
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                for (final m in models)
                  VPress(
                    onTap: () {
                      widget.onPaneInteraction();
                      widget.onToggleModel(m.id);
                    },
                    child: Container(
                      color: Colors.transparent,
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              m.label,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.fade,
                              style: VType.callout(
                                weight: FontWeight.w500,
                                color: widget.selectedModelIds.contains(m.id) ? VColors.textPrimary : VColors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 18,
                            child: widget.selectedModelIds.contains(m.id) ? const Icon(Icons.check_rounded, size: 17, color: VColors.textPrimary) : null,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _history() {
    final sessions = _sessions();
    if (sessions.isEmpty) {
      // PRD R21: No empty box when nothing matches. A miss shows nothing, not a message.
      return const SizedBox.shrink();
    }
    return HistoryRows(sessions: sessions, onSelect: widget.onSelectSession);
  }

  // ---------------- Smart Gen ----------------
  Widget _smartGen() {
    final q = _chatQuery.toLowerCase().trim();
    const views = [
      ('cards', 'Cards', Icons.style_rounded),
      ('boards', 'Boards', Icons.dashboard_rounded),
      ('canvas', 'Canvas', Icons.crop_free_rounded),
      ('genie', 'Smart Genie', Icons.assistant_rounded),
    ];
    const boards = [
      ('kanban', 'Kanban'),
      ('calendar', 'Calendar'),
      ('notebook', 'Notebook'),
      ('photo', 'Photo Album'),
      ('storyboard', 'Storyboard'),
      ('vision', 'Vision Board'),
      ('swimlane', 'Swimlanes'),
      ('desk', 'Portfolio Desk'),
      ('us_map', 'US Map'),
      ('world_map', 'World Map'),
    ];
    final matchingCards = q.isEmpty
        ? widget.smartGenCards.take(5).toList()
        : widget.smartGenCards
            .where((c) =>
                c.title.toLowerCase().contains(q) ||
                c.assignee.toLowerCase().contains(q) ||
                c.values.values.any((v) => v.toString().toLowerCase().contains(q)) ||
                c.tags.any((t) => t.toLowerCase().contains(q)))
            .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VSearchField(controller: _chatSearchCtrl, hint: 'Search cards, tags, views…', height: 32, onChanged: (v) => setState(() => _chatQuery = v)),
        const SizedBox(height: 6),
        Expanded(
          child: EdgeFade(
            fadeHeight: 12,
            child: ListView(
              physics: const BouncingScrollPhysics(),
              children: [
                if (matchingCards.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(q.isEmpty ? 'Recent Cards' : 'Matching Cards (${matchingCards.length})', style: VType.metaCaption(color: VColors.textTertiary, weight: FontWeight.w600)),
                  ),
                  for (final c in matchingCards.take(8))
                    VSidebarItem(
                      icon: Icons.sticky_note_2_outlined,
                      label: c.title,
                      selected: false,
                      onTap: () => widget.onSelectSmartGenCardId?.call(c.id),
                    ),
                  const Padding(padding: EdgeInsets.symmetric(vertical: VSpace.xs), child: Divider(height: 0.5, color: VColors.borderLight)),
                ],
                for (final v in views)
                  if (q.isEmpty || v.$2.toLowerCase().contains(q))
                    VSidebarItem(
                      icon: v.$3,
                      label: v.$2,
                      selected: widget.activeSmartGenView == v.$1,
                      onTap: () => widget.onSelectSmartGenView?.call(v.$1),
                    ),
                const Padding(padding: EdgeInsets.symmetric(vertical: VSpace.xs), child: Divider(height: 0.5, color: VColors.borderLight)),
                for (final b in boards)
                  if (q.isEmpty || b.$2.toLowerCase().contains(q))
                    VSidebarItem(
                      icon: Icons.view_kanban_outlined,
                      label: b.$2,
                      selected: widget.activeSmartGenBoardType == b.$1,
                      onTap: () => widget.onSelectSmartGenBoardType?.call(b.$1),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------------- Market ----------------
  Widget _market() {
    final q = _chatQuery.toLowerCase().trim();
    const views = [('discover', 'Discover', Icons.explore_outlined), ('gallery', 'My Gallery', Icons.collections_outlined)];
    const looks = ['All Looks', 'Cinematic', 'Architectural', 'Iridescent Glass', 'Bioluminescent', 'Editorial Art'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VSearchField(
          controller: _chatSearchCtrl,
          hint: 'Search Discover prompts & looks…',
          height: 32,
          onChanged: (v) {
            setState(() => _chatQuery = v);
            widget.onMarketSearchChanged?.call(v);
          },
        ),
        const SizedBox(height: 6),
        Expanded(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            children: [
              for (final v in views)
                if (q.isEmpty || v.$2.toLowerCase().contains(q))
                  VSidebarItem(
                    icon: v.$3,
                    label: v.$2,
                    selected: widget.activeMarketCategory == v.$1,
                    onTap: () => widget.onSelectMarketCategory?.call(v.$1),
                  ),
              const Padding(padding: EdgeInsets.symmetric(vertical: VSpace.xs), child: Divider(height: 0.5, color: VColors.borderLight)),
              for (final lk in looks)
                if (q.isEmpty || lk.toLowerCase().contains(q))
                  VSidebarItem(
                    icon: Icons.auto_awesome_outlined,
                    label: lk,
                    selected: false,
                    onTap: () => widget.onMarketSearchChanged?.call(lk == 'All Looks' ? '' : lk),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------- Themes ----------------
  Widget _themes() {
    final q = _chatQuery.toLowerCase().trim();
    const sections = [
      ('gallery', 'Theme Gallery', Icons.collections_rounded),
      ('premium', 'Premium Theme Market', Icons.workspace_premium_rounded),
    ];
    final matches = [
      for (final t in widget.themesList)
        if (q.isEmpty || t.name.toLowerCase().contains(q) || t.collection.toLowerCase().contains(q)) t,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VSearchField(controller: _chatSearchCtrl, hint: 'Search wallpapers & packs…', height: 32, onChanged: (v) => setState(() => _chatQuery = v)),
        const SizedBox(height: 6),
        Expanded(
          child: EdgeFade(
            fadeHeight: 10,
            child: ListView(
              physics: const BouncingScrollPhysics(),
              children: [
                for (final s in sections)
                  if (q.isEmpty || s.$2.toLowerCase().contains(q))
                    VSidebarItem(
                      icon: s.$3,
                      label: s.$2,
                      selected: widget.activeThemeSection == s.$1,
                      onTap: () => widget.onSelectThemeSection?.call(s.$1),
                    ),
                if (matches.isNotEmpty) ...[
                  const Padding(padding: EdgeInsets.symmetric(vertical: VSpace.xs), child: Divider(height: 0.5, color: VColors.borderLight)),
                  for (final t in matches)
                    VSidebarItem(
                      icon: Icons.wallpaper_rounded,
                      label: t.name,
                      selected: widget.currentTheme?.id == t.id,
                      onTap: () => widget.onSelectTheme?.call(t),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------------- Browser ----------------
  Widget _browser() {
    final q = _chatQuery.toLowerCase().trim();
    final tabs = (widget.browserTabs ?? const <BrowserTab>[])
        .where((t) => q.isEmpty || t.title.toLowerCase().contains(q) || t.url.toLowerCase().contains(q))
        .toList();
    const engines = [('google', 'Google'), ('duckduckgo', 'DuckDuckGo'), ('bing', 'Bing')];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VSearchField(controller: _chatSearchCtrl, hint: 'Search tabs or web…', height: 32, onChanged: (v) => setState(() => _chatQuery = v)),
        const SizedBox(height: 6),
        Expanded(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            children: [
              if (q.isNotEmpty && widget.onBrowserWebSearch != null)
                VSidebarItem(
                  icon: Icons.travel_explore_rounded,
                  label: 'Web search: $_chatQuery',
                  selected: true,
                  onTap: () => widget.onBrowserWebSearch!(_chatQuery.trim()),
                ),
              for (final t in tabs)
                VSidebarItem(
                  icon: t.isModelAssigned ? Icons.terminal_rounded : Icons.person_outline_rounded,
                  label: t.title.isEmpty ? t.url : t.title,
                  selected: widget.activeBrowserTabId == t.id,
                  onTap: () => widget.onSelectBrowserTab?.call(t.id),
                  trailing: widget.onCloseBrowserTab == null
                      ? null
                      : VCircleButton(icon: Icons.close_rounded, size: 24, tooltip: 'Close tab', onTap: () => widget.onCloseBrowserTab!(t.id)),
                ),
              if (widget.onSelectBrowserSearchEngine != null) ...[
                const Padding(padding: EdgeInsets.symmetric(vertical: VSpace.xs), child: Divider(height: 0.5, color: VColors.borderLight)),
                for (final e in engines)
                  VSidebarItem(
                    icon: Icons.search_rounded,
                    label: '${e.$2} Engine',
                    selected: widget.browserSearchEngine == e.$1,
                    onTap: () => widget.onSelectBrowserSearchEngine!(e.$1),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ---------------- Files ----------------
  Widget _files() {
    final q = _chatQuery.toLowerCase().trim();
    const categories = ['All', 'Documents', 'Code', 'Images', 'Audio', 'Video', 'Artifacts'];
    final matchedFiles = q.isEmpty
        ? widget.filesList.take(8).toList()
        : widget.filesList
            .where((f) =>
                f.name.toLowerCase().contains(q) ||
                f.kind.toLowerCase().contains(q) ||
                f.source.toLowerCase().contains(q) ||
                f.model.toLowerCase().contains(q))
            .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VSearchField(controller: _chatSearchCtrl, hint: 'Search files by name or model…', height: 32, onChanged: (v) => setState(() => _chatQuery = v)),
        const SizedBox(height: 6),
        Expanded(
          child: EdgeFade(
            fadeHeight: 10,
            child: ListView(
              physics: const BouncingScrollPhysics(),
              children: [
                if (matchedFiles.isNotEmpty) ...[
                  for (final f in matchedFiles.take(10))
                    VSidebarItem(
                      icon: f.kind == 'image'
                          ? Icons.image_outlined
                          : (f.kind == 'audio' ? Icons.music_note_rounded : Icons.description_outlined),
                      label: f.name,
                      selected: false,
                      onTap: () => widget.onSelectFile?.call(f),
                    ),
                  const Padding(padding: EdgeInsets.symmetric(vertical: VSpace.xs), child: Divider(height: 0.5, color: VColors.borderLight)),
                ],
                for (final c in categories)
                  if (q.isEmpty || c.toLowerCase().contains(q))
                    VSidebarItem(
                      icon: Icons.folder_rounded,
                      label: c,
                      selected: widget.activeFilesCategory.toLowerCase() == c.toLowerCase(),
                      onTap: () => widget.onSelectFilesCategory?.call(c.toLowerCase()),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
