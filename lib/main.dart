import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'core/vision/vision_kit.dart';
import 'core/api/collider_api.dart';
import 'features/music/music_widget.dart';
import 'core/audio/music_player.dart';
import 'models/model_def.dart';
import 'models/theme_def.dart';
import 'models/ticker_item.dart';
import 'features/ticker/widgets/model_pill.dart';
import 'features/ticker/widgets/consensus_row.dart';
import 'features/ticker/widgets/unique_summary_ticker.dart';
import 'features/ticker/widgets/conversation_view.dart';
import 'features/ticker/widgets/message_zoom_overlay.dart';
import 'features/ticker/widgets/research_document.dart';
import 'features/ticker/widgets/local_history_pane.dart';
import 'features/prompt/floating_prompt.dart';
import 'features/nav/permanent_nav_bar.dart';
import 'features/nav/side_nav_rail.dart';
import 'features/nav/contextual_side_nav.dart';
import 'features/apps/apps_popup_pane.dart';
import 'features/wallpaper/widgets/windowless_theme_scroller.dart';
import 'features/drawers/settings_drawer.dart';
import 'features/consensus/consensus_webview.dart';
import 'features/smartgen/screens/smartgen_screen.dart';
import 'features/smartgen/state/smartgen_store.dart';
import 'features/market/screens/market_screen.dart';
import 'features/upgrade/screens/upgrade_screen.dart';
import 'features/skills/screens/skills_screen.dart';
import 'features/files/screens/files_screen.dart';
import 'features/documents/documents_screen.dart';
import 'core/voice/voice.dart';
import 'features/browser/models/browser_tab.dart';
import 'features/browser/screens/in_app_browser_sheet.dart';
import 'features/theme/premium_theme_market_view.dart';
import 'features/theme/theme_living_media.dart';
import 'features/theme/theme_pack_store.dart';
import 'features/media/generations_pane.dart';
import 'core/media/theme_blur_cache.dart';
import 'core/media/theme_cloud.dart';
import 'features/drawers/history_pane.dart';
import 'core/media/theme_media_bundle.dart';
import 'core/drafts.dart';
import 'core/platform/open_url.dart';
import 'package:device_preview/device_preview.dart';
import 'package:device_preview/presets.dart';

Future<void> main() async {
  DevicePreviewBindingMixin.latchConfiguration(
    initialSimulation: DevicePresets.iPhone16Pro.resolve(),
  );
  DevicePreview.enable(
    enabled: true,
    padding: const EdgeInsets.all(12),
  );
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  ThemeCloud.instance.init();
  ConsensusWebView.preload();
  SmartGenStore.instance.load();
  await Drafts.load();
  runApp(const ColliderApp());
}

class ColliderApp extends StatelessWidget {
  const ColliderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Collider',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF07080B),
        textTheme: ThemeData.dark().textTheme.apply(fontFamily: GoogleFonts.publicSans().fontFamily),
      ),
      builder: (context, child) =>
          MaterialUiCompatibilityBridge(child: DefaultAssetBundle(bundle: ThemeMediaAssetBundle.instance, child: child!)),
      home: const ColliderHomeScreen(),
    );
  }
}

class ColliderHomeScreen extends StatefulWidget {
  const ColliderHomeScreen({super.key});

  @override
  State<ColliderHomeScreen> createState() => _ColliderHomeScreenState();
}

class _ColliderHomeScreenState extends State<ColliderHomeScreen> {
  WallpaperTheme _currentTheme = WallpaperCatalog.defaultTheme;
  WallpaperTheme _savedThemeBeforePreview = WallpaperCatalog.defaultTheme;
  bool _isInputFocused = false;

  void _onFocusChanged() {
    final primary = FocusManager.instance.primaryFocus;
    final isInput = primary != null && primary.context?.widget is EditableText;
    if (isInput != _isInputFocused && mounted) {
      setState(() => _isInputFocused = isInput);
    }
  }

  final List<String> _selectedModelIds = [
    'free/gpt-5-nano',
    'free/gemini-3-6-flash-lite',
    'free/mistral-small',
    'pro/claude-3-7-sonnet',
    'image/flux-1-1-pro',
    'free/qwen-3-6-27b',
    'free/minimax-m3',
    'free/laguna-s-2-1',
    'pro/mistral-large',
  ];

  ModelCategory _activeCategory = ModelCategory.general;
  String _aspect = '9:16';
  int _count = 4;
  bool _mediaExpanded = false;
  int _mediaRefresh = 0;

  String? _activeDrawer;
  ModelDef? _localHistoryModel;
  TickerMessage? _zoomedMessage;
  ModelDef? _zoomedModelDef;
  final Set<String> _expandedModelIds = {};
  final Set<String> _excludedGroupModelIds = {};
  final Set<String> _mutedRibbonModelIds = {};
  bool _ribbonCollapsed = false;
  bool _userClosedSideBySide = false;
  bool _isComposerSummoned = true;
  bool _isMobileSideNavOpen = false;
  String _currentPrompt = '';

  String _consensusRatio = 'Consensus';
  String _consensusSummary = '';
  bool _isConsensusGenerating = false;

  AskMode _mode = AskMode.chat;
  bool _incognito = false;
  bool _autosave = true;
  bool _liveVideoWallpaper = false;
  bool _busy = false;
  DateTime? _promptTime;
  final Map<String, JobState> _jobsById = {};
  String? _currentJobId;
  Offset? _musicPos;

  late List<TickerItem> _tickerItems;
  late List<ConversationHistorySession> _globalHistorySessions;
  late Map<String, List<ConversationHistorySession>> _localHistorySessions;
  late List<BrowserTab> _browserTabs;

  String _smartGenView = 'boards';
  int _smartGenNewCardTrigger = 0;
  String _smartGenBoardType = 'kanban';
  String _marketCategory = 'discover';
  String _themeSection = 'gallery';
  String _filesCategory = 'all';
  String _filesPlace = 'home';
  String? _docUrl;
  bool _voiceChat = false;
  String _voicePhase = '';
  bool _musicHeldForVoice = false;
  String? _docName;
  String _chatSection = 'search';
  String _marketSearchQuery = '';
  String _smartGenSearchQuery = '';
  String? _smartGenHighlightCardId;
  String _browserSearchEngine = 'google';
  List<ColliderFile> _cachedFiles = const [];

  /// The rail ornament shows on the resting canvas and durable work surfaces (hidden during full-screen Premium CoverFlow).
  bool get _railVisible {
    if (_browserOpen) return false;
    const surfaces = {null, 'market', 'themes'};
    return surfaces.contains(_activeDrawer);
  }

  ActiveWorkSurface get _currentActiveSurface {
    if (_activeDrawer == 'smartgen') return ActiveWorkSurface.smartgen;
    if (_activeDrawer == 'market') return ActiveWorkSurface.market;
    if (_activeDrawer == 'themes' || _activeDrawer == 'premium') return ActiveWorkSurface.themes;
    if (_activeDrawer == 'files') return ActiveWorkSurface.files;
    return ActiveWorkSurface.chat;
  }

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocusChanged);
    ThemeBlurCache.instance.setActiveTheme(_currentTheme);
    final qp = Uri.base.queryParameters;
    final d = qp['drawer'];
    if (d == 'premium' ||
        (d == 'theme' && qp['market'] == '1') ||
        (d == 'market' && qp['sub'] == 'themes')) {
      _activeDrawer = 'premium';
    } else if (d == 'theme' || d == 'themes') {
      _activeDrawer = 'themes';
    } else if (d == 'smart_gen' || d == 'smartgen' || d == 'notes') {
      _activeDrawer = 'smartgen';
    } else if (d == 'music') {
      _activeDrawer = 'files';
      _filesPlace = 'music';
    } else if (d == 'browser') {
      _activeDrawer = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _openBrowserForTab('user_default'));
    } else if (d == 'config') {
      _activeDrawer = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => openUrl('/config'));
    } else if (d != null) {
      _activeDrawer = d;
    }
    if (qp['composer'] == '1') _isComposerSummoned = true;
    if (qp['rail'] == '1') _isMobileSideNavOpen = true;
    if (qp['view'] != null) _smartGenView = qp['view']!;
    _initializeTickerItems();
    _initializeHistorySessions();
    _initializeBrowserTabs();
    _boot();
    if (qp['zoom'] == '1' && _tickerItems.isNotEmpty) {
      _zoomedMessage = _tickerItems.first.conversation.last;
      _zoomedModelDef = _tickerItems.first.modelDef;
    }
    if (qp['local'] == '1' && _tickerItems.isNotEmpty) {
      _localHistoryModel = _tickerItems.first.modelDef;
    }
    if (qp['expand'] == '1') {
      if (_tickerItems.isNotEmpty) _expandedModelIds.add(_tickerItems.first.modelDef.id);
    }
    if (qp['browser'] == '1') {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openBrowserForTab('user_default'));
    }
  }

  @override
  void dispose() {
    ThemeCloud.instance.removeListener(_applyConfiguredStartingTheme);
    FocusManager.instance.removeListener(_onFocusChanged);
    super.dispose();
  }

  void _initializeTickerItems() {
    _tickerItems = [];
  }

  String _ago(DateTime t) {
    if (t.year <= 1971) return 'Saved';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes}m ago';
    if (d.inDays < 1) return '${d.inHours}h ago';
    if (d.inDays == 1) return 'Yesterday';
    return '${d.inDays}d ago';
  }

  bool _userPickedTheme = false;

  void _applyConfiguredStartingTheme() {
    if (_userPickedTheme || !mounted) return;
    final targetId = ColliderApi.instance.startingThemeId;
    final all = [...WallpaperCatalog.freeThemes, ...ThemeCloud.instance.themes];
    final match = all.where((t) => t.id == targetId).firstOrNull;
    if (match != null && match.id != _currentTheme.id) {
      setState(() {
        _currentTheme = match;
        _savedThemeBeforePreview = match;
      });
      ThemeBlurCache.instance.setActiveTheme(match);
    }
  }

  Future<void> _boot() async {
    final ok = await ColliderApi.instance.loadRoster();
    if (!mounted || !ok) return;
    _applyConfiguredStartingTheme();
    ThemeCloud.instance.addListener(_applyConfiguredStartingTheme);
    ColliderApi.instance.files().then((map) {
      if (!mounted) return;
      setState(() {
        _cachedFiles = [for (final list in map.values) ...list];
      });
    });
    SmartGenStore.instance.syncAutonomousCards();
    final seen = <String>{};
    final live = <String>[
      for (final m in ModelRoster.allModels.where((m) => !m.isMedia))
        if (seen.add(m.desc)) m.id,
    ];
    setState(() {
      _selectedModelIds
        ..clear()
        ..addAll(live.take(6))
        ..addAll(ModelRoster.forCategory(ModelCategory.image).take(1).map((m) => m.id));
    });
    await _reloadHistory(restoreLatest: true);
    final qp = Uri.base.queryParameters;
    if (qp['mode'] != null) {
      _mode = AskMode.values.firstWhere((m) => m.wire == qp['mode'], orElse: () => AskMode.chat);
    }
    if (qp['ask'] != null && qp['ask']!.trim().isNotEmpty) _onSendPrompt(qp['ask']!);
    if (qp['music'] == '1') {
      _ensureMusicQueue();
    }
    if (_tickerItems.isNotEmpty) {
      setState(() {
        if (qp['expand'] == '1') _expandedModelIds.add(_tickerItems.first.modelDef.id);
        if (qp['local'] == '1') _localHistoryModel = _tickerItems.first.modelDef;
        if (qp['zoom'] == '1') {
          _zoomedMessage = _tickerItems.first.conversation.last;
          _zoomedModelDef = _tickerItems.first.modelDef;
        }
      });
    }
  }

  List<TickerMessage> _messagesFromResult(JobState j, String mid, ModelResult r) {
    if (r.messages.isNotEmpty) {
      return [
        for (var i = 0; i < r.messages.length; i++)
          TickerMessage(
            id: '${j.id}_${mid}_$i',
            sender: (r.messages[i]['role'] ?? 'user') == 'user' ? 'user' : 'model',
            text: r.messages[i]['content'] ?? '',
            timestamp: j.created.add(Duration(seconds: i)),
          ),
      ];
    }
    return [
      TickerMessage(id: '${j.id}_u', sender: 'user', text: j.prompt, timestamp: j.created),
      if (r.text.isNotEmpty) TickerMessage(id: '${j.id}_$mid', sender: 'model', text: r.text, timestamp: j.created),
    ];
  }

  Future<void> _reloadHistory({bool restoreLatest = false, bool forceRefresh = false}) async {
    final hist = await ColliderApi.instance.history(forceRefresh: forceRefresh);
    if (!mounted) return;
    setState(() {
      for (final j in hist) {
        _jobsById[j.id] = j;
      }
      _globalHistorySessions = [for (final j in hist) _sessionFromJob(j)];
      final local = <String, List<ConversationHistorySession>>{};
      for (final j in hist) {
        j.results.forEach((mid, r) {
          if (r.status != 'done') return;
          final sumText = r.line.isNotEmpty ? r.line : r.essence;
          (local[mid] ??= []).add(ConversationHistorySession(
            id: '${j.id}_$mid',
            title: autoNameConversationTitle(j.prompt, sumText),
            targetModelId: mid,
            relativeTime: _ago(j.created),
            timestamp: j.created,
            summary: sumText,
            modelIds: [mid],
            messages: _messagesFromResult(j, mid, r),
          ));
        });
      }
      _localHistorySessions = local;
      if (restoreLatest && hist.isNotEmpty && _tickerItems.isEmpty) _applyJob(hist.first, restored: true);
    });
  }

  ConversationHistorySession _sessionFromJob(JobState j) {
    final firstEssence = j.results.values.map((r) => r.essence).firstWhere((e) => e.isNotEmpty, orElse: () => '');
    final firstWithMsgs = j.results.entries.where((e) => e.value.messages.isNotEmpty).firstOrNull;
    final summaryText = j.consensus.line.isNotEmpty ? j.consensus.line : (j.consensus.summary.isNotEmpty ? j.consensus.summary : firstEssence);
    return ConversationHistorySession(
      id: j.id,
      title: autoNameConversationTitle(j.prompt, summaryText),
      relativeTime: _ago(j.created),
      timestamp: j.created,
      summary: summaryText,
      modelIds: j.results.keys.toList(),
      messages: firstWithMsgs != null
          ? _messagesFromResult(j, firstWithMsgs.key, firstWithMsgs.value)
          : [
              TickerMessage(id: '${j.id}_u', sender: 'user', text: j.prompt, timestamp: j.created),
              if (j.consensus.summary.isNotEmpty) TickerMessage(id: '${j.id}_c', sender: 'model', text: j.consensus.summary, timestamp: j.created),
            ],
    );
  }

  void _applyJob(JobState j, {bool restored = false}) {
    _jobsById[j.id] = j;
    _currentJobId = j.id;
    _currentPrompt = j.prompt;
    _promptTime = j.created;
    final items = <TickerItem>[];
    j.results.forEach((mid, r) {
      final def = ModelRoster.ensureById(mid);
      final prev = _tickerItems.where((t) => t.modelDef.id == mid).toList();
      final waiting = r.status == 'pending' && r.text.isEmpty;
      final serverConv = _messagesFromResult(j, mid, r);
      final usePrevConv = !restored && prev.isNotEmpty && prev.first.conversation.length > serverConv.length;
      final conv = usePrevConv
          ? [
              ...prev.first.conversation.where((m) => !m.id.startsWith('${j.id}_draft_')),
              if (r.text.isNotEmpty && (prev.first.conversation.isEmpty || prev.first.conversation.last.sender == 'user'))
                TickerMessage(id: '${j.id}_draft_$mid', sender: 'model', text: r.text, timestamp: j.created),
            ]
          : serverConv;
      final fallbackLine = r.text.isNotEmpty ? _plain(r.text.split('\n').firstWhere((l) => l.trim().isNotEmpty, orElse: () => r.text)) : '';
      final lineClean = r.line.trim();
      final lineEndsSentence = lineClean.isNotEmpty && RegExp(r'[.!?]["\x27)]*$').hasMatch(lineClean);
      final itemSummary = r.status == 'error'
          ? ''
          : (lineClean.isNotEmpty && (lineEndsSentence || r.essence.isEmpty)
              ? lineClean
              : (r.essence.isNotEmpty ? _plain(r.essence) : fallbackLine));
      items.add(TickerItem(
        modelDef: def,
        relativeTime: restored ? _ago(j.created) : 'just now',
        summary: itemSummary,
        conversationTitle: autoNameConversationTitle(j.prompt, itemSummary),
        isStreaming: waiting,
        isIsolated: prev.isNotEmpty && prev.first.isIsolated && !restored,
        conversation: conv,
      ));
    });
    _tickerItems = items;
    if (j.sources.isNotEmpty) {
      _browserTabs = [
        _browserTabs.first,
        for (var i = 0; i < j.sources.length; i++)
          BrowserTab(
            id: 'src_$i',
            title: '${j.sources[i]['title'] ?? ''}',
            url: '${j.sources[i]['url'] ?? ''}',
            isModelAssigned: true,
            modelName: 'Source ${i + 1}',
          ),
      ];
    }
    if (restored) {
      // Only mark models that actually answered as active/lit; unanswered models are dimmed below
      final answeredIds = j.results.entries
          .where((e) => e.value.status == 'done' && e.value.text.isNotEmpty)
          .map((e) => e.key)
          .toList();
      if (answeredIds.isNotEmpty) {
        final mediaIds = _selectedModelIds.where((id) => ModelRoster.byId(id)?.isMedia ?? false).toList();
        _selectedModelIds
          ..clear()
          ..addAll(answeredIds)
          ..addAll(mediaIds);
        if (!_userClosedSideBySide &&
            (_expandedModelIds.isEmpty || !answeredIds.contains(_expandedModelIds.first))) {
          _expandedModelIds
            ..clear()
            ..add(answeredIds.first);
        }
      }
    }
    if (!_userClosedSideBySide && _expandedModelIds.isEmpty && _tickerItems.isNotEmpty) {
      _expandedModelIds.add(_tickerItems.first.modelDef.id);
    }
    final c = j.consensus;
    _isConsensusGenerating = !j.done;
    _consensusRatio = (c.status == 'done' || j.done) && c.score.isNotEmpty ? c.score : 'Consensus';
    _consensusSummary = c.line.isNotEmpty || !_lineFailed.contains(j.id) ? c.line : c.summary;
    if (j.done && _needsLines(j)) _ensureLines(j);
  }

  /// Full sentiment sentence budget so short mobile columns never trigger mid-sentence clipping.
  int get _lineChars => 140;

  final Set<String> _lineAsked = {};
  final Set<String> _lineFailed = {};

  bool _needsLines(JobState j) {
    final n = _lineChars;
    return j.results.values.any((r) => r.status == 'done' && r.text.isNotEmpty && (r.line.isEmpty || r.line.length > n + 6)) ||
        (j.consensus.status == 'done' && (j.consensus.line.isEmpty || j.consensus.line.length > n + 6));
  }

  Future<void> _ensureLines(JobState j) async {
    if (!_lineAsked.add(j.id)) return;
    final fresh = await ColliderApi.instance.lines(j.id, _lineChars);
    if (!mounted) return;
    setState(() {
      if (fresh == null) {
        _lineFailed.add(j.id);
      } else {
        _jobsById[j.id] = fresh;
      }
      if (_currentJobId == j.id) _applyJob(fresh ?? j, restored: true);
    });
  }

  void _initializeHistorySessions() {
    _globalHistorySessions = [
      ConversationHistorySession(
        id: 'sess_default_1',
        title: 'Quantum Computing vs Classical Physics',
        relativeTime: '2h ago',
        timestamp: DateTime.now().subtract(const Duration(hours: 2)),
        summary: 'Comparison of qubit superposition with classical bit states across algorithms.',
        modelIds: ['free/gpt-5-nano', 'pro/claude-3-7-sonnet'],
        messages: [
          TickerMessage(id: 'sd1_u', sender: 'user', text: 'Quantum Computing vs Classical Physics', timestamp: DateTime.now().subtract(const Duration(hours: 2))),
          TickerMessage(id: 'sd1_m', sender: 'model', text: 'Quantum computation utilizes superposition and entanglement to solve discrete optimization and prime factorization exponentially faster than classical Turing machines.', timestamp: DateTime.now().subtract(const Duration(hours: 2, minutes: -1))),
        ],
      ),
      ConversationHistorySession(
        id: 'sess_default_2',
        title: 'VisionOS Spatial Design Foundations',
        relativeTime: '5h ago',
        timestamp: DateTime.now().subtract(const Duration(hours: 5)),
        summary: 'Windowless UI, optical glass shaders, and dynamic depth-of-field hierarchy.',
        modelIds: ['free/gemini-3-6-flash-lite', 'pro/claude-3-7-sonnet'],
        messages: [
          TickerMessage(id: 'sd2_u', sender: 'user', text: 'VisionOS Spatial Design Foundations', timestamp: DateTime.now().subtract(const Duration(hours: 5))),
          TickerMessage(id: 'sd2_m', sender: 'model', text: 'Spatial user interfaces anchor into physical environments using real-time refraction, resting glass materials, and non-destructive contextual overlays.', timestamp: DateTime.now().subtract(const Duration(hours: 5, minutes: -1))),
        ],
      ),
    ];
    _localHistorySessions = {};
  }

  void _initializeBrowserTabs() {
    _browserTabs = [
      BrowserTab(id: 'user_default', title: 'Search', url: 'https://www.google.com/', isUserControlling: true),
    ];
  }

  static String _plain(String s) => s.replaceAll(RegExp(r'\*\*|__|`'), '').replaceFirst(RegExp(r'^\s*(#+|[-*>])\s+'), '').trim();

  void _closeAllPanes() {
    _activeDrawer = null;
    _localHistoryModel = null;
    _zoomedMessage = null;
    _zoomedModelDef = null;
    _isMobileSideNavOpen = false;
  }

  void _requestSwitchSurface(String? targetDrawer) {
    _proceedSwitchSurface(targetDrawer);
  }

  void _proceedSwitchSurface(String? targetDrawer) {
    setState(() {
      if ((_activeDrawer == 'themes' || _activeDrawer == 'premium') &&
          targetDrawer != 'themes' &&
          targetDrawer != 'premium' &&
          _locked(_currentTheme)) {
        _currentTheme = _savedThemeBeforePreview;
      }
      _closeAllPanes();
      _activeDrawer = targetDrawer;
      _isComposerSummoned = (targetDrawer == null);
      if (targetDrawer == 'themes' || targetDrawer == 'premium') {
        if (!_locked(_currentTheme)) {
          _savedThemeBeforePreview = _currentTheme;
        }
      }
    });
  }

  void _openDrawer(String drawer) {
    if (drawer == 'files') _filesPlace = 'home';
    _requestSwitchSurface(drawer);
  }

  void _openDocument([String? url, String? name]) {
    _docUrl = url;
    _docName = name;
    _requestSwitchSurface('documents');
  }

  void _setVoiceChat(bool on) {
    setState(() {
      _voiceChat = on;
      _voicePhase = '';
    });
    final music = MusicPlayer.instance;
    if (on) {
      _musicHeldForVoice = music.playing;
      if (music.playing) music.toggle();
      _voiceTurn();
    } else {
      Voice.instance.cancelListening();
      Voice.instance.stopSpeaking();
      if (_musicHeldForVoice && !music.playing) music.toggle();
      _musicHeldForVoice = false;
    }
  }

  Future<void> _voiceTurn() async {
    if (!_voiceChat || _voicePhase.isNotEmpty || _busy) return;
    setState(() => _voicePhase = 'listening');
    final said = await Voice.instance.listen();
    if (!mounted || !_voiceChat) return;
    if (said == null) {
      setState(() => _voicePhase = '');
      return;
    }
    setState(() => _voicePhase = 'thinking');
    await _onSendPrompt(said);
    if (!mounted || !_voiceChat) return;
    final j = _currentJobId == null ? null : _jobsById[_currentJobId];
    final answer = (j?.consensus.summary.isNotEmpty ?? false) ? j!.consensus.summary : _consensusSummary;
    if (answer.isNotEmpty) {
      setState(() => _voicePhase = 'speaking');
      await Voice.instance.speak(answer);
    }
    if (!mounted || !_voiceChat) return;
    setState(() => _voicePhase = '');
    _voiceTurn();
  }

  void _onMic() {
    switch (_voicePhase) {
      case 'listening':
        Voice.instance.finishListening();
      case 'speaking':
        Voice.instance.stopSpeaking();
      case '':
        _voiceTurn();
    }
  }

  void _ensureMusicQueue() {
    final p = MusicPlayer.instance;
    if (p.queue.isNotEmpty) return;
    WallpaperTheme target = _currentTheme;
    if (target.tracks.isEmpty) {
      final withTracks = ThemeCloud.instance.themes.where((t) => t.tracks.isNotEmpty).firstOrNull;
      if (withTracks != null) target = withTracks;
    }
    final songs = MusicPlayer.forTheme(target);
    if (songs.isNotEmpty) {
      setState(() {
        p
          ..queue = songs
          ..queueId = target.id
          ..index = 0;
      });
    }
  }

  /// Opens the Music Player: queues ambient tracks for the top MusicWidget bar AND opens Files > Music.
  void _openMusic() {
    _ensureMusicQueue();
    _filesPlace = 'music';
    _requestSwitchSurface('files');
  }

  void _openHomeComposer() {
    setState(() {
      _closeAllPanes();
      _expandedModelIds.clear();
      _isComposerSummoned = true;
    });
  }

  void _toggleComposer() {
    setState(() {
      _closeAllPanes();
      _expandedModelIds.clear();
      _isComposerSummoned = !_isComposerSummoned;
    });
  }

  void _newConversation() {
    setState(() {
      _closeAllPanes();
      _expandedModelIds.clear();
      _excludedGroupModelIds.clear();
      _mutedRibbonModelIds.clear();
      _ribbonCollapsed = false;
      _currentJobId = null;
      _currentPrompt = '';
      _tickerItems = [];
      _consensusRatio = 'Consensus';
      _consensusSummary = '';
      _isConsensusGenerating = false;
      _isComposerSummoned = true;
    });
  }

  void _toggleGroupModels(List<String> groupModelIds) {
    setState(() {
      final currentlyIncluded = groupModelIds.any((id) => !_excludedGroupModelIds.contains(id));
      if (currentlyIncluded) {
        _excludedGroupModelIds.addAll(groupModelIds);
        _mutedRibbonModelIds.removeAll(groupModelIds);
      } else {
        _excludedGroupModelIds.removeAll(groupModelIds);
      }
    });
  }

  void _toggleRibbonModel(String id) {
    setState(() {
      if (_mutedRibbonModelIds.contains(id)) {
        _mutedRibbonModelIds.remove(id);
      } else {
        _mutedRibbonModelIds.add(id);
      }
    });
  }

  void _onTogglePill(String id) {
    final opening = !_expandedModelIds.contains(id);
    setState(() {
      _userClosedSideBySide = !opening;
      _expandedModelIds.clear();
      if (opening) _expandedModelIds.add(id);
    });
  }

  final GlobalKey _openKey = GlobalKey();

  String _conversationText(TickerItem it) => [
        for (final m in it.conversation) '${m.sender == 'user' ? 'You' : it.modelDef.label}:\n${m.text}',
      ].join('\n\n');

  Future<void> _sendText(String text) async {
    if (!await shareText(text)) await Clipboard.setData(ClipboardData(text: text));
  }

  Future<void> _openTextAsDocument(String title, String text, String model) async {
    final words = text.replaceAll(RegExp(r'[#*_`>\[\]\n]'), ' ').trim().split(RegExp(r'\s+')).take(6).join(' ');
    final name = await ColliderApi.instance.saveGenerated('$title - $words.md', text, model: model);
    if (name == null || !mounted) return;
    final all = await ColliderApi.instance.files(forceRefresh: true);
    final f = (all['generated'] ?? const <ColliderFile>[]).where((f) => f.name == name).firstOrNull;
    if (f == null || !mounted) return;
    setState(() {
      _zoomedMessage = null;
      _expandedModelIds.clear();
    });
    _openDocument(f.url, f.name);
  }

  Future<void> _onSendInlineReply(String modelId, String text, [List<String> files = const []]) async {
    final idx = _tickerItems.indexWhere((it) => it.modelDef.id == modelId);
    if (idx == -1 || text.trim().isEmpty) return;
    final now = DateTime.now();
    final activeJobId = _currentJobId;
    setState(() {
      final cur = _tickerItems[idx];
      _tickerItems[idx] = cur.copyWith(
        isIsolated: true,
        isStreaming: true,
        conversation: [...cur.conversation, TickerMessage(id: 'u${now.microsecondsSinceEpoch}', sender: 'user', text: text, timestamp: now)],
      );
    });
    final conv = _tickerItems[idx].conversation;
    final draftId = 'm${now.microsecondsSinceEpoch}';
    try {
      await for (final d in ColliderApi.instance.replyStream(
        model: modelId,
        mode: _mode,
        attachments: files,
        line: _lineChars,
        jobId: activeJobId,
        messages: [for (final m in conv) {'role': m.sender == 'user' ? 'user' : 'assistant', 'content': m.text}],
      )) {
        if (!mounted) return;
        setState(() {
          final i = _tickerItems.indexWhere((it) => it.modelDef.id == modelId);
          if (i == -1) return;
          final cur = _tickerItems[i];
          _tickerItems[i] = cur.copyWith(
            isStreaming: !d.done,
            relativeTime: d.done ? 'just now' : cur.relativeTime,
            summary: d.done && d.line.isNotEmpty ? d.line : cur.summary,
            conversation: [
              for (final m in cur.conversation)
                if (m.id != draftId) m,
              if (d.text.isNotEmpty) TickerMessage(id: draftId, sender: 'model', text: d.text, timestamp: DateTime.now()),
            ],
          );
          if (d.done && activeJobId != null && _jobsById.containsKey(activeJobId)) {
            final oldJob = _jobsById[activeJobId]!;
            final oldRes = oldJob.results[modelId];
            if (oldRes != null) {
              final updatedResults = Map<String, ModelResult>.from(oldJob.results);
              updatedResults[modelId] = ModelResult(
                'done',
                d.text,
                d.line.isNotEmpty ? d.line : oldRes.essence,
                null,
                d.line.isNotEmpty ? d.line : oldRes.line,
                d.messages.isNotEmpty
                    ? d.messages
                    : [for (final m in _tickerItems[i].conversation) {'role': m.sender == 'user' ? 'user' : 'assistant', 'content': m.text}],
              );
              _jobsById[activeJobId] = JobState(
                oldJob.id,
                oldJob.prompt,
                oldJob.mode,
                oldJob.stage,
                oldJob.done,
                updatedResults,
                oldJob.consensus,
                oldJob.sources,
                oldJob.created,
              );
            }
          }
        });
        if (d.done) {
          ColliderApi.instance.cachedHistory = null;
          await _reloadHistory(forceRefresh: true);
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        final i = _tickerItems.indexWhere((it) => it.modelDef.id == modelId);
        if (i != -1) _tickerItems[i] = _tickerItems[i].copyWith(isStreaming: false, summary: '');
      });
    }
  }

  Future<void> _onSendImage(String prompt, [List<String> files = const []]) async {
    var models = _selectedModelIds.where((id) => ModelRoster.byId(id)?.categories.contains(ModelCategory.image) ?? false).toList();
    if (models.isEmpty) models = ModelRoster.forCategory(ModelCategory.image).take(1).map((m) => m.id).toList();
    if (models.isEmpty) return;
    final refs = [for (final f in files) f.contains('/') ? f : 'uploaded/$f'];
    setState(() => _isComposerSummoned = false);
    for (final m in models) {
      await ColliderApi.instance.make(prompt, 'image', model: m, references: refs, aspect: _aspect, count: _count);
    }
    if (mounted) setState(() => _mediaRefresh++);
  }

  void _toImageChat({String? text, String? reference}) {
    _requestSwitchSurface(null);
    setState(() {
      _activeCategory = ModelCategory.image;
      _isComposerSummoned = reference != null;
    });
    if (reference != null) FloatingPrompt.attach.value = reference;
    if (text != null) _onSendImage(text);
  }

  Future<void> _onSendPrompt(String prompt, [List<String> files = const []]) async {
    if (_activeCategory == ModelCategory.image) return _onSendImage(prompt, files);
    final baseModels = _selectedModelIds.where((id) {
      final d = ModelRoster.byId(id);
      return d != null && !d.isMedia;
    }).toList();
    if (baseModels.isEmpty) return;
    final now = DateTime.now();
    final continuingSessionId = (_tickerItems.isNotEmpty && _currentJobId != null) ? _currentJobId : null;
    final filteredModels = continuingSessionId == null
        ? baseModels
        : baseModels
            .where((id) => !_excludedGroupModelIds.contains(id) && !_mutedRibbonModelIds.contains(id))
            .toList();
    final models = filteredModels.isEmpty ? baseModels : filteredModels;
    final prevConvByModel = <String, List<TickerMessage>>{
      for (final t in _tickerItems) t.modelDef.id: List<TickerMessage>.from(t.conversation),
    };
    setState(() {
      _busy = true;
      _userClosedSideBySide = false;
      if (continuingSessionId == null) {
        _excludedGroupModelIds.clear();
        _mutedRibbonModelIds.clear();
      }
      if (_expandedModelIds.isEmpty || !models.contains(_expandedModelIds.first)) {
        _expandedModelIds
          ..clear()
          ..add(models.first);
      }
      _isComposerSummoned = true;
      _closeAllPanes();
      _currentPrompt = prompt;
      _promptTime = now;
      _isConsensusGenerating = true;
      _consensusRatio = 'Consensus';
      _consensusSummary = '';
      _tickerItems = [
        for (final id in models)
          TickerItem(
            modelDef: ModelRoster.byId(id)!,
            relativeTime: '',
            summary: '',
            conversationTitle: autoNameConversationTitle(prompt),
            isStreaming: true,
            conversation: [
              if (continuingSessionId != null && prevConvByModel.containsKey(id)) ...prevConvByModel[id]!,
              TickerMessage(id: 'u_${now.microsecondsSinceEpoch}_$id', sender: 'user', text: prompt, timestamp: now),
            ],
          ),
      ];
    });
    try {
      final id = await ColliderApi.instance.ask(
        prompt: prompt,
        models: models,
        mode: _mode,
        autosave: _autosave,
        incognito: _incognito,
        attachments: files,
        line: _lineChars,
        sessionId: continuingSessionId,
      );
      await for (final j in ColliderApi.instance.watch(id)) {
        if (!mounted) return;
        setState(() => _applyJob(j));
      }
      ColliderApi.instance.cachedHistory = null;
      await _reloadHistory(forceRefresh: true);
      SmartGenStore.instance.syncAutonomousCards();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isConsensusGenerating = false;
        _consensusSummary = '';
        _tickerItems = [for (final t in _tickerItems) t.copyWith(isStreaming: false, summary: '')];
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _loadAndExpandSession(ConversationHistorySession session) {
    final jobId = session.id.split('_').first;
    if (_jobsById.containsKey(jobId)) {
      setState(() {
        _closeAllPanes();
        _tickerItems = [];
        _applyJob(_jobsById[jobId]!, restored: true);
        _expandedModelIds.clear();
        final targetId = session.targetModelId ?? (_tickerItems.isNotEmpty ? _tickerItems.first.modelDef.id : null);
        if (targetId != null) {
          final targetDef = ModelRoster.byId(targetId);
          if (targetDef != null && !targetDef.categories.contains(_activeCategory) && targetDef.categories.isNotEmpty) {
            _activeCategory = targetDef.categories.first;
          }
          _expandedModelIds.add(targetId);
        }
      });
      return;
    }
    setState(() {
      _activeDrawer = null;
      _localHistoryModel = null;
      _zoomedMessage = null;
      _isMobileSideNavOpen = false;

      final targetId = session.targetModelId ?? (session.modelIds.isNotEmpty ? session.modelIds.first : _selectedModelIds.first);
      if (!_selectedModelIds.contains(targetId)) {
        _selectedModelIds.insert(0, targetId);
      }

      final targetDef = ModelRoster.ensureById(targetId);
      if (!targetDef.categories.contains(_activeCategory) && targetDef.categories.isNotEmpty) {
        _activeCategory = targetDef.categories.first;
      }

      final idx = _tickerItems.indexWhere((it) => it.modelDef.id == targetId);
      if (idx != -1) {
        _tickerItems[idx] = _tickerItems[idx].copyWith(
          conversation: session.messages,
          summary: session.summary,
          relativeTime: session.relativeTime,
        );
      } else {
        _tickerItems.insert(
          0,
          TickerItem(
            modelDef: targetDef,
            relativeTime: session.relativeTime,
            summary: session.summary,
            conversationTitle: session.title,
            conversation: session.messages,
          ),
        );
      }

      _userClosedSideBySide = false;
      _expandedModelIds.clear();
      _expandedModelIds.add(targetId);
    });
  }

  bool _browserOpen = false;

  List<Map<String, dynamic>> get _currentSources => _jobsById[_currentJobId]?.sources ?? const [];

  void _openBrowserForTab(String tabId) {
    setState(() {
      _activeDrawer = null;
      _browserOpen = true;
    });
    showDialog(
      context: context,
      barrierDismissible: true,
      barrierColor: VOverlay.scrim,
      builder: (ctx) {
        return InAppBrowserSheet(
          initialTabId: tabId,
          tabs: _browserTabs,
          incognito: _incognito,
          searchEngine: _browserSearchEngine,
          onSearchEngineChanged: (e) => setState(() => _browserSearchEngine = e),
          onTabUpdated: (updated) {
            setState(() {
              final idx = _browserTabs.indexWhere((t) => t.id == updated.id);
              if (idx != -1) _browserTabs[idx] = updated;
            });
          },
          onNewUserTab: (newTab) {
            setState(() {
              _browserTabs.add(newTab);
            });
          },
        );
      },
    ).then((_) {
      if (mounted) setState(() => _browserOpen = false);
    });
  }

  String _searchEngineUrl(String q) => switch (_browserSearchEngine) {
        'duckduckgo' => 'https://duckduckgo.com/?q=${Uri.encodeComponent(q)}',
        'bing' => 'https://www.bing.com/search?q=${Uri.encodeComponent(q)}',
        _ => 'https://www.google.com/search?q=${Uri.encodeComponent(q)}',
      };

  bool _locked(WallpaperTheme t) => ThemePackStore.instance.priceFor(t) != null && !ThemePackStore.instance.isUnlocked(t.id);

  Widget _buildSideNav({required bool isMobile}) {
    final surface = _currentActiveSurface;
    final String? railKey = switch (surface) {
      ActiveWorkSurface.chat => _activeDrawer == 'history' ? 'history' : (_isMobileSideNavOpen ? _chatSection : null),
      ActiveWorkSurface.smartgen => _smartGenView,
      ActiveWorkSurface.market => _marketCategory,
      ActiveWorkSurface.themes => _activeDrawer == 'premium' ? 'premium' : 'gallery',
      ActiveWorkSurface.browser => null,
      ActiveWorkSurface.files => _filesCategory,
    };

    void togglePanel(void Function() apply, bool same) {
      setState(() {
        apply();
        _isMobileSideNavOpen = same ? !_isMobileSideNavOpen : true;
      });
    }

    final rail = SideNavRail(
      surface: surface,
      activeKey: railKey,
      compact: isMobile,
      direction: Axis.vertical,
      onSelect: (key) {
        if (key == 'search') {
          togglePanel(() {
            if (surface == ActiveWorkSurface.chat) _chatSection = 'search';
          }, surface != ActiveWorkSurface.chat || _chatSection == 'search');
          return;
        }
        switch (surface) {
          case ActiveWorkSurface.chat:
            if (key == 'new') {
              _newConversation();
            } else if (key == 'history') {
              _openDrawer('history');
            } else {
              togglePanel(() => _chatSection = key, key == _chatSection);
            }
          case ActiveWorkSurface.smartgen:
            setState(() {
              _isMobileSideNavOpen = false;
              if (key == 'new') {
                _smartGenNewCardTrigger++;
              } else {
                _smartGenView = key;
              }
            });
          case ActiveWorkSurface.market:
            setState(() {
              _isMobileSideNavOpen = false;
              _marketCategory = key;
            });
          case ActiveWorkSurface.themes:
            setState(() {
              _isMobileSideNavOpen = false;
              _themeSection = key;
              _activeDrawer = key == 'gallery' ? 'themes' : key;
            });
          case ActiveWorkSurface.browser:
            if (key == 'tabs' || key == 'engine') {
              togglePanel(() {}, false);
            }
          case ActiveWorkSurface.files:
            setState(() {
              _isMobileSideNavOpen = false;
              _filesCategory = key;
            });
        }
      },
    );
    final drawer = _isMobileSideNavOpen
        ? ContextualSideNav(
            activeSurface: _currentActiveSurface,
            activeCategory: _activeCategory,
            selectedModelIds: _selectedModelIds,
            localHistory: _localHistorySessions,
            globalHistory: _globalHistorySessions,
            consensusRatio: _consensusRatio,
            consensusSummary: _consensusSummary,
            expandedModelId: _expandedModelIds.isNotEmpty ? _expandedModelIds.first : null,
            chatSection: _chatSection,
            onClose: () => setState(() => _isMobileSideNavOpen = false),
            onSelectCategory: (cat) => setState(() => _activeCategory = cat),
            onToggleModel: (modelId) {
              setState(() {
                if (_selectedModelIds.contains(modelId)) {
                  if (_selectedModelIds.length > 1) {
                    _selectedModelIds.remove(modelId);
                  }
                } else {
                  if (_selectedModelIds.length < 9) {
                    _selectedModelIds.add(modelId);
                  }
                }
              });
            },
            onSelectSession: (sess) => _loadAndExpandSession(sess),
            onOpenConsensus: () => _requestSwitchSurface('consensus'),
            onNewConversation: _newConversation,
            tickerItems: _tickerItems,
            onSelectTickerModel: (id) {
              setState(() {
                _isMobileSideNavOpen = false;
                _userClosedSideBySide = false;
                _expandedModelIds
                  ..clear()
                  ..add(id);
              });
            },
            activeSmartGenView: _smartGenView,
            activeSmartGenBoardType: _smartGenBoardType,
            smartGenCards: SmartGenStore.instance.allCards,
            onSelectSmartGenView: (v) => setState(() => _smartGenView = v),
            onSelectSmartGenBoardType: (b) => setState(() => _smartGenBoardType = b),
            onSelectSmartGenCardId: (cid) {
              setState(() {
                _isMobileSideNavOpen = false;
                _smartGenHighlightCardId = cid;
                _smartGenSearchQuery = '';
              });
            },
            activeMarketCategory: _marketCategory,
            onSelectMarketCategory: (c) => setState(() => _marketCategory = c),
            onMarketSearchChanged: (q) => setState(() => _marketSearchQuery = q),
            activeThemeSection: _themeSection,
            themesList: [
              ...WallpaperCatalog.freeThemes,
              ...WallpaperCatalog.premiumThemes,
            ],
            currentTheme: _currentTheme,
            onSelectThemeSection: (s) {
              setState(() {
                _themeSection = s;
                if (s == 'gallery') {
                  _activeDrawer = 'themes';
                } else if (s == 'premium') {
                  _activeDrawer = 'premium';
                }
              });
            },
            onSelectTheme: (t) {
              setState(() {
                _currentTheme = t;
                if (!_locked(t)) _savedThemeBeforePreview = t;
                ThemeBlurCache.instance.setActiveTheme(t);
              });
            },
            browserTabs: _browserTabs,
            activeBrowserTabId: 'user_default',
            browserSearchEngine: _browserSearchEngine,
            onSelectBrowserTab: (id) {
              setState(() => _isMobileSideNavOpen = false);
              _openBrowserForTab(id);
            },
            onCloseBrowserTab: (id) => setState(() => _browserTabs.removeWhere((t) => t.id == id)),
            onSelectBrowserSearchEngine: (eng) => setState(() => _browserSearchEngine = eng),
            onBrowserWebSearch: (q) {
              final url = _searchEngineUrl(q);
              setState(() {
                _isMobileSideNavOpen = false;
                if (_browserTabs.isNotEmpty) {
                  _browserTabs[0] = _browserTabs[0].copyWith(url: url, title: q);
                }
              });
              _openBrowserForTab(_browserTabs.isNotEmpty ? _browserTabs.first.id : 'user_default');
            },
            activeFilesCategory: _filesCategory,
            filesList: _cachedFiles,
            onSelectFilesCategory: (c) => setState(() => _filesCategory = c),
            onSelectFile: (f) {
              setState(() => _isMobileSideNavOpen = false);
              _openDocument(f.url, f.name);
            },
            onRequestSwitchSurface: (surface) {
              final target = switch (surface) {
                ActiveWorkSurface.chat => null,
                ActiveWorkSurface.smartgen => 'smartgen',
                ActiveWorkSurface.market => 'market',
                ActiveWorkSurface.themes => 'themes',
                ActiveWorkSurface.browser => null,
                ActiveWorkSurface.files => 'files',
              };
              _requestSwitchSurface(target);
            },
            onPaneInteraction: () {},
          )
        : null;

    if (isMobile) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: _activeDrawer == null ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          rail,
          if (drawer != null) ...[
            const SizedBox(width: 8),
            drawer,
          ],
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        rail,
        if (drawer != null) ...[
          const SizedBox(width: 10),
          drawer,
        ],
      ],
    );
  }

  bool _isPillActive(TickerItem it) => _selectedModelIds.contains(it.modelDef.id);

  /// The arrow under the model rows is open: the models not selected show, and a tap selects or removes a model.
  bool _choosing = false;

  /// Selects a model, or removes it (one stays selected; nine at most).
  void _toggleModel(String id) => setState(() {
        if (_selectedModelIds.contains(id)) {
          if (_selectedModelIds.length > 1) _selectedModelIds.remove(id);
          _expandedModelIds.remove(id);
        } else if (_selectedModelIds.length < 9) {
          _selectedModelIds.add(id);
        }
      });

  @override
  Widget build(BuildContext context) {
    // Include all models in the current category that have a response or are selected,
    // sorted with ACTIVE models at the top (lit) and INACTIVE models below (dimmed).
    // (1) every selected model has a row, whether or not it has spoken yet; (3) the others wait under the arrow.
    TickerItem rowFor(ModelDef d) =>
        _tickerItems.where((t) => t.modelDef.id == d.id).firstOrNull ?? TickerItem(modelDef: d, relativeTime: '', summary: '', conversation: const []);
    final roster = ModelRoster.forCategory(_activeCategory);
    final activeMap = <String, TickerItem>{};
    for (final t in _tickerItems) {
      if ((_selectedModelIds.contains(t.modelDef.id) || _expandedModelIds.contains(t.modelDef.id) || t.conversation.isNotEmpty || t.summary.isNotEmpty) &&
          t.modelDef.categories.contains(_activeCategory)) {
        activeMap[t.modelDef.id] = t;
      }
    }
    for (final id in _selectedModelIds) {
      final d = roster.where((m) => m.id == id).firstOrNull;
      if (d != null && !activeMap.containsKey(d.id)) {
        activeMap[d.id] = rowFor(d);
      }
    }
    final activePills = [
      for (final it in activeMap.values)
        if (it.summary.isNotEmpty || it.conversation.isNotEmpty || it.isStreaming) it,
      for (final it in activeMap.values)
        if (it.summary.isEmpty && it.conversation.isEmpty && !it.isStreaming) it,
    ];
    final idlePills = [for (final m in roster) if (!_selectedModelIds.contains(m.id) && !activeMap.containsKey(m.id)) rowFor(m)];

    final media = _activeCategory == ModelCategory.image;
    final isMobile = MediaQuery.of(context).size.width < 768;

    final rawOpenId = _expandedModelIds.isEmpty ? null : _expandedModelIds.first;
    final TickerItem? openItem = activePills.where((p) => p.modelDef.id == rawOpenId).firstOrNull ??
        (!_userClosedSideBySide && activePills.any((p) => p.conversation.length > 1)
            ? activePills.where((p) => p.conversation.length > 1).first
            : null);
    final openId = openItem?.modelDef.id;
    final sideBySide = openItem != null && !media;
    final railVisible = _railVisible;
    final modalOverlayOpen = _localHistoryModel != null ||
        _zoomedMessage != null ||
        const {'apps', 'settings', 'history', 'upgrade', 'skills', 'consensus'}.contains(_activeDrawer);
    final screenW = MediaQuery.sizeOf(context).width;
    final screenH = MediaQuery.sizeOf(context).height;
    // Fixed non-jumping spatial bounds: keep generous margins on all sides so Plane 0 wallpaper breathes.
    final availW = screenW - (isMobile ? 42.0 : (railVisible ? 164.0 : 56.0));
    final homeW = availW.clamp(300.0, isMobile ? 356.0 : 600.0);
    final leftColW = (homeW * 0.44).clamp(132.0, 236.0);
    final homeMaxH = (screenH * (media && _mediaExpanded ? 0.42 : 0.44)).clamp(260.0, 384.0);
    final currentJob = _currentJobId == null ? null : _jobsById[_currentJobId];
    final ribbonModels = [
      for (final item in activePills)
        (
          id: item.modelDef.id,
          shortLabel: modelShortBadge(item.modelDef),
          fullLabel: item.modelDef.label,
          color: item.modelDef.providerColor,
        ),
    ];

    final Widget conversation = AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0.03, 0), end: Offset.zero).animate(a),
          child: child,
        ),
      ),
      child: openItem == null
          ? const SizedBox.shrink(key: ValueKey('conv-empty'))
          : ConversationView(
              key: ValueKey('conv-${openItem.modelDef.id}'),
              item: openItem,
              fill: true,
              showComposer: false,
              onClose: () => setState(() {
                _userClosedSideBySide = true;
                _expandedModelIds.clear();
              }),
              onSendReply: (reply, files) => _onSendInlineReply(openItem.modelDef.id, reply, files),
              onOpenBrowser: () => _openBrowserForTab(_browserTabs.length > 1 ? _browserTabs[1].id : 'user_default'),
              onTapMessage: (msg) => setState(() {
                _zoomedMessage = msg;
                _zoomedModelDef = openItem.modelDef;
              }),
              onOpenLocalHistory: () => setState(() => _localHistoryModel = openItem.modelDef),
              voice: _voiceChat ? _voicePhase : null,
              onVoiceChat: _setVoiceChat,
              onMic: _onMic,
              onSend: () => _sendText(_conversationText(openItem)),
              onOpen: () => _openTextAsDocument(openItem.modelDef.label, _conversationText(openItem), openItem.modelDef.label),
            ),
    );

    // Side-by-side columnar viewpoints (no redundant Consensus preview row — Consensus crown & ratio sit directly on columns).
    final Widget rows = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: _choosing
              ? EdgeFade(
                  fadeHeight: 14,
                  focus: FadeFocus.top,
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final p in activePills)
                          ModelPill(
                            key: ValueKey('on-${p.modelDef.id}'),
                            item: p,
                            isActive: true,
                            isExpanded: false,
                            compact: openItem != null,
                            onToggleExpand: () => _toggleModel(p.modelDef.id),
                          ),
                        for (final p in idlePills)
                          ModelPill(
                            key: ValueKey('off-${p.modelDef.id}'),
                            item: p,
                            isActive: false,
                            isExpanded: false,
                            compact: openItem != null,
                            onToggleExpand: () => _toggleModel(p.modelDef.id),
                          ),
                      ],
                    ),
                  ),
                )
              : UniqueSummaryTicker(
                  items: activePills,
                  serverGroups: currentJob?.consensus.groups ?? const [],
                  serverSummaries: currentJob?.consensus.essences ?? const {},
                  expandedModelId: openId,
                  excludedGroupModelIds: _excludedGroupModelIds,
                  onTapModelChip: _onTogglePill,
                  onToggleGroup: _toggleGroupModels,
                  onOpenConsensusMap: () => setState(() => _activeDrawer = 'consensus'),
                  compact: openItem != null,
                ),
        ),
        if (idlePills.isNotEmpty || _choosing)
          VPress(
            onTap: () => setState(() => _choosing = !_choosing),
            child: SizedBox(
              height: 24,
              child: Center(
                child: AnimatedRotation(
                  turns: _choosing ? 0.5 : 0,
                  duration: VMotion.base,
                  curve: Curves.easeOutCubic,
                  child: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: VColors.textSecondary),
                ),
              ),
            ),
          ),
      ],
    );

    if (ThemeBlurCache.instance.activeAssetPath != _currentTheme.assetPath) {
    ThemeBlurCache.instance.setActiveTheme(_currentTheme);
    }
    final desktopSurfaceLeft = isMobile ? 0.0 : (_isMobileSideNavOpen ? 340.0 : 0.0);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ================= PLANE 0: BACKGROUND WALLPAPER =================
          Positioned.fill(
            child: RepaintBoundary(
              child: ThemeLivingBackdrop(
                theme: _currentTheme,
                preferVideo: _liveVideoWallpaper || _activeDrawer == 'themes' || _activeDrawer == 'premium',
                builderAmbient: _activeDrawer == 'premium',
              ),
            ),
          ),

          // Depth-of-Field (DOF) Optical Lens Bokeh (PRD R65):
          Builder(
            builder: (context) {
              final insets = MediaQuery.viewInsetsOf(context).bottom;
              final isKeyboardActive = insets > 0 || _isInputFocused;
              return IgnorePointer(
                child: TweenAnimationBuilder<double>(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  tween: Tween<double>(begin: 0.0, end: isKeyboardActive ? 18.0 : 0.0),
                  builder: (_, sigma, __) {
                    if (sigma <= 0.2) return const SizedBox.shrink();
                    return BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                      child: Container(
                        color: Colors.black.withValues(alpha: (sigma / 18.0) * 0.22),
                      ),
                    );
                  },
                ),
              );
            },
            ),

          // ================= PLANE 1: RESTING WORKSPACE =================
          Positioned.fill(
            bottom: MediaQuery.paddingOf(context).bottom + 74,
            child: Builder(builder: (context) {
              final resting = !_browserOpen &&
                  !(isMobile && _isMobileSideNavOpen) &&
                  !const {
                    'premium',
                    'themes',
                    'smartgen',
                    'market',
                    'files',
                    'consensus',
                    'documents',
                    'history',
                  }.contains(_activeDrawer);
              final plane1Interactive = resting && !modalOverlayOpen;
              return Visibility(
                visible: resting,
                maintainState: true,
                child: IgnorePointer(
                  ignoring: !plane1Interactive,
                  child: ExcludeFocus(
                    excluding: !plane1Interactive,
                    child: ExcludeSemantics(
                      excluding: !plane1Interactive,
                      child: TickerMode(
                        enabled: resting,
                        child: SafeArea(
                    bottom: false,
                    child: Stack(
                      fit: StackFit.expand,
                      clipBehavior: Clip.none,
                      children: [
                        // Consolidated single fixed-anchor Home wrapper: columns/split pane above + single end-to-end Composer + collapsible model ribbon below.
                        if (media || _tickerItems.isNotEmpty || _isComposerSummoned || _choosing || sideBySide)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 78,
                            child: Center(
                              child: Container(
                                width: homeW,
                                constraints: BoxConstraints(
                                  maxHeight: (_tickerItems.isEmpty && !sideBySide && !media && !_choosing)
                                      ? 148.0
                                      : homeMaxH,
                                ),
                                child: RepaintBoundary(
                                  child: VGlass(
                                    radius: VRadius.card,
                                    material: VMaterial.resting,
                                    padding: const EdgeInsets.all(VSpace.xs),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        if (media || _tickerItems.isNotEmpty || _choosing || sideBySide)
                                          Flexible(
                                            child: AnimatedSwitcher(
                                              duration: const Duration(milliseconds: 220),
                                              reverseDuration: const Duration(milliseconds: 180),
                                              switchInCurve: Curves.easeOutCubic,
                                              switchOutCurve: Curves.easeInCubic,
                                              child: media
                                                  ? GenerationsPane(
                                                      key: const ValueKey('home-media'),
                                                      aspect: _aspect,
                                                      count: _count,
                                                      onAspect: (a) => setState(() => _aspect = a),
                                                      onCount: (n) => setState(() => _count = n),
                                                      expanded: _mediaExpanded,
                                                      onToggleExpanded: () => setState(() => _mediaExpanded = !_mediaExpanded),
                                                      onRemix: (ref) => _toImageChat(reference: ref),
                                                      refresh: _mediaRefresh,
                                                    )
                                                  : sideBySide
                                                      ? SizedBox(
                                                          key: const ValueKey('home-split'),
                                                          height: (homeMaxH - 118.0).clamp(150.0, 232.0),
                                                          child: Row(
                                                            crossAxisAlignment: CrossAxisAlignment.stretch,
                                                            children: [
                                                              SizedBox(width: leftColW, child: rows),
                                                              Container(
                                                                width: 1,
                                                                margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
                                                                decoration: const BoxDecoration(
                                                                  gradient: LinearGradient(
                                                                    begin: Alignment.topCenter,
                                                                    end: Alignment.bottomCenter,
                                                                    colors: [Color(0x00FFFFFF), Color(0x24FFFFFF), Color(0x24FFFFFF), Color(0x00FFFFFF)],
                                                                    stops: [0, 0.15, 0.85, 1],
                                                                  ),
                                                                ),
                                                              ),
                                                              Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(4, 2, 4, 0), child: conversation)),
                                                            ],
                                                          ),
                                                        )
                                                      : Container(
                                                          key: const ValueKey('home-columns'),
                                                          constraints: BoxConstraints(maxHeight: (homeMaxH - 118.0).clamp(136.0, 210.0)),
                                                          child: rows,
                                                        ),
                                            ),
                                          ),
                                        if ((media || _tickerItems.isNotEmpty || _choosing || sideBySide) && _isComposerSummoned)
                                          const Padding(
                                            padding: EdgeInsets.symmetric(vertical: 5),
                                            child: TickerDivider(),
                                          ),
                                        if (_isComposerSummoned)
                                          FloatingPrompt(
                                            draftId: 'composer',
                                            embedded: true,
                                            summoned: true,
                                            busy: _busy,
                                            mode: _mode,
                                            incognito: _incognito,
                                            onMode: (m) => setState(() => _mode = m),
                                            onIncognito: (v) => setState(() => _incognito = v),
                                            onSubmitPrompt: (text, files) => _onSendPrompt(text, files),
                                            voice: _voiceChat ? _voicePhase : null,
                                            onVoiceChat: _setVoiceChat,
                                            onMic: _onMic,
                                            continuingTitle: (_tickerItems.isNotEmpty && _currentJobId != null) ? _currentPrompt : null,
                                            onNewConversation: _newConversation,
                                            onTuck: () => setState(() => _isComposerSummoned = false),
                                            topRibbon: (_tickerItems.isNotEmpty && !media && ribbonModels.isNotEmpty)
                                                ? ComposerModelRibbon(
                                                    models: ribbonModels,
                                                    hiddenByGroupIds: _excludedGroupModelIds,
                                                    mutedInRibbonIds: _mutedRibbonModelIds,
                                                    collapsed: _ribbonCollapsed,
                                                    onToggleCollapse: () => setState(() => _ribbonCollapsed = !_ribbonCollapsed),
                                                    onToggleModel: _toggleRibbonModel,
                                                  )
                                                : null,
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
              ),
              );
            }),
          ),

          // ================= PLANE 2: APPS POPUP PANE =================
          if (_activeDrawer == 'apps')
            Positioned.fill(
              child: AppsPopupPane(
                onClose: () => setState(() => _activeDrawer = null),
                themeArt: _currentTheme.assetPath,
                onOpenSmartGen: () => _requestSwitchSurface('smartgen'),
                onOpenDiscoverMarket: () => _requestSwitchSurface('market'),
                onOpenThemeGallery: () => _requestSwitchSurface('themes'),
                onOpenPremiumMarketplace: () => _requestSwitchSurface('premium'),
                onOpenFiles: () => _openDrawer('files'),
                onOpenDocuments: () => _openDocument(),
                onOpenMusicPlayer: _openMusic,
                onOpenBrowser: () => _openBrowserForTab('user_default'),
              ),
            ),

          // ================= PLANE 3: LOCAL MODEL HISTORY PANE =================
          if (_localHistoryModel != null)
            Positioned.fill(
              child: LocalHistoryPane(
                modelDef: _localHistoryModel!,
                sessions: _localHistorySessions[_localHistoryModel!.id] ?? const [],
                onSelectSession: (sess) => _loadAndExpandSession(sess),
                onClose: () => setState(() => _localHistoryModel = null),
              ),
            ),

          // ================= PLANE 4: MESSAGE ZOOM OVERLAY =================
          if (_zoomedMessage != null && _zoomedModelDef != null && _zoomedMessage!.sender == 'model' && _currentSources.isNotEmpty)
            Positioned.fill(
              child: ResearchDocument(
                message: _zoomedMessage!,
                modelName: _zoomedModelDef!.label,
                sources: _currentSources,
                onOpenSource: (i) => _openBrowserForTab('src_$i'),
                onClose: () => setState(() => _zoomedMessage = null),
              ),
            )
          else if (_zoomedMessage != null && _zoomedModelDef != null)
            Positioned.fill(
              child: MessageZoomOverlay(
                message: _zoomedMessage!,
                modelName: _zoomedModelDef!.label,
                conversationTitle: _currentPrompt.isNotEmpty ? _currentPrompt : _zoomedMessage!.text,
                providerColor: _zoomedModelDef!.providerColor,
                onClose: () => setState(() => _zoomedMessage = null),
                onOpen: () => _openTextAsDocument(_zoomedModelDef!.label, _zoomedMessage!.text, _zoomedModelDef!.label),
              ),
            ),

          // ================= PLANE 5: DRAWERS & DURABLE WORK SURFACES =================
          if (_activeDrawer == 'history')
            Positioned.fill(
              child: HistoryPane(
                sessions: _globalHistorySessions,
                job: (id) => _jobsById[id],
                onLoad: (sess) => _loadAndExpandSession(sess),
                onClose: () => setState(() => _activeDrawer = null),
                onUpdated: () => _reloadHistory(forceRefresh: true),
              ),
            ),

          Positioned.fill(
            child: IgnorePointer(
              ignoring: !const {'smartgen', 'market', 'files', 'documents'}.contains(_activeDrawer),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                reverseDuration: const Duration(milliseconds: 180),
                child: const {'smartgen', 'market', 'files', 'documents'}.contains(_activeDrawer)
                    ? const VScrim(key: ValueKey('drawer-scrim-on'))
                    : const SizedBox.shrink(key: ValueKey('drawer-scrim-off')),
              ),
            ),
          ),

          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: 84,
            child: IgnorePointer(
              ignoring: _activeDrawer != 'themes',
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                reverseDuration: const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _activeDrawer == 'themes'
                    ? WindowlessThemeScroller(
                        key: const ValueKey('drawer-themes'),
                        currentTheme: _currentTheme,
                        onLivePreview: (theme) {},
                        onConfirmTheme: (theme) => setState(() {
                          _userPickedTheme = true;
                          _currentTheme = theme;
                          _savedThemeBeforePreview = theme;
                          _activeDrawer = null;
                        }),
                        onCancel: () => setState(() {
                          _currentTheme = _savedThemeBeforePreview;
                          _activeDrawer = null;
                        }),
                        onUpgradeTier: () => setState(() => _activeDrawer = 'premium'),
                      )
                    : const SizedBox.shrink(key: ValueKey('drawer-themes-off')),
              ),
            ),
          ),

          Positioned.fill(
            child: IgnorePointer(
              ignoring: _activeDrawer != 'premium',
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                reverseDuration: const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _activeDrawer == 'premium'
                    ? GestureDetector(
                        key: const ValueKey('drawer-premium'),
                        behavior: HitTestBehavior.translucent,
                        onVerticalDragEnd: (d) {
                          if ((d.primaryVelocity ?? 0) > 300) {
                            setState(() {
                              if (_locked(_currentTheme)) _currentTheme = _savedThemeBeforePreview;
                              _activeDrawer = 'themes';
                            });
                          }
                        },
                        child: PremiumThemeMarketView(
                          currentTheme: _currentTheme,
                          active: _activeDrawer == 'premium',
                          onApplyTheme: (theme) => setState(() {
                            _userPickedTheme = true;
                            _currentTheme = theme;
                            _savedThemeBeforePreview = theme;
                            _activeDrawer = null;
                          }),
                          onPreviewTheme: (theme) => setState(() {
                            _currentTheme = theme;
                          }),
                          onClose: () => setState(() {
                            _currentTheme = _savedThemeBeforePreview;
                            _activeDrawer = null;
                          }),
                        ),
                      )
                    : const SizedBox.shrink(key: ValueKey('drawer-premium-off')),
              ),
            ),
          ),

          if (_activeDrawer == 'settings')
            Positioned.fill(
              child: SettingsDrawer(
                onClose: () {
                  setState(() => _activeDrawer = null);
                  ColliderApi.instance.loadRoster().then((ok) {
                    if (mounted && ok) setState(() {});
                  });
                },
                incognito: _incognito,
                autosave: _autosave,
                liveVideo: _liveVideoWallpaper,
                onIncognito: (v) => setState(() => _incognito = v),
                onAutosave: (v) => setState(() => _autosave = v),
                onLiveVideo: (v) => setState(() => _liveVideoWallpaper = v),
                onOpenPurchased: () {
                  _filesPlace = 'purchased';
                  _requestSwitchSurface('files');
                },
                onOpenUpgrade: () => setState(() => _activeDrawer = 'upgrade'),
              ),
            ),

          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: 72,
            child: IgnorePointer(
              ignoring: _activeDrawer != 'smartgen',
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                reverseDuration: const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _activeDrawer == 'smartgen'
                    ? SmartGenScreen(
                        key: const ValueKey('drawer-smartgen'),
                        onClose: () => _requestSwitchSurface(null),
                        isPro: true,
                        isElite: true,
                        externalSearchQuery: _smartGenSearchQuery,
                        externalHighlightCardId: _smartGenHighlightCardId,
                      )
                    : const SizedBox.shrink(key: ValueKey('drawer-smartgen-off')),
              ),
            ),
          ),

          Positioned(
            left: desktopSurfaceLeft,
            right: 0,
            top: 0,
            bottom: 78,
            child: IgnorePointer(
              ignoring: _activeDrawer != 'market',
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                reverseDuration: const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _activeDrawer == 'market'
                    ? MarketScreen(
                        key: const ValueKey('drawer-market'),
                        onClose: () => _requestSwitchSurface(null),
                        view: _marketCategory,
                        searchQuery: _marketSearchQuery,
                        onCreate: (t) => _toImageChat(text: t),
                        onRemix: (ref) => _toImageChat(reference: ref),
                      )
                    : const SizedBox.shrink(key: ValueKey('drawer-market-off')),
              ),
            ),
          ),

          Positioned.fill(
            child: IgnorePointer(
              ignoring: _activeDrawer != 'upgrade',
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                reverseDuration: const Duration(milliseconds: 180),
                child: _activeDrawer == 'upgrade'
                    ? UpgradeScreen(
                        key: const ValueKey('drawer-upgrade'),
                        onClose: () => setState(() => _activeDrawer = null),
                      )
                    : const SizedBox.shrink(key: ValueKey('drawer-upgrade-off')),
              ),
            ),
          ),

          Positioned.fill(
            child: IgnorePointer(
              ignoring: _activeDrawer != 'skills',
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                reverseDuration: const Duration(milliseconds: 180),
                child: _activeDrawer == 'skills'
                    ? SkillsScreen(
                        key: const ValueKey('drawer-skills'),
                        onClose: () => setState(() => _activeDrawer = null),
                      )
                    : const SizedBox.shrink(key: ValueKey('drawer-skills-off')),
              ),
            ),
          ),

          Positioned(
            left: desktopSurfaceLeft,
            right: 0,
            top: 0,
            bottom: 78,
            child: IgnorePointer(
              ignoring: _activeDrawer != 'files',
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                reverseDuration: const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _activeDrawer == 'files'
                    ? FilesScreen(
                        key: ValueKey('files-$_filesPlace'),
                        initialPlace: _filesPlace,
                        onClose: () => _requestSwitchSurface(null),
                        onOpenDocument: (url, name) => _openDocument(url, name),
                      )
                    : const SizedBox.shrink(key: ValueKey('drawer-files-off')),
              ),
            ),
          ),

          Positioned(
            left: desktopSurfaceLeft,
            right: 0,
            top: 0,
            bottom: 78,
            child: IgnorePointer(
              ignoring: _activeDrawer != 'documents',
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                reverseDuration: const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _activeDrawer == 'documents'
                    ? DocumentsScreen(
                        key: ValueKey('documents-$_docUrl'),
                        fileUrl: _docUrl,
                        fileName: _docName,
                        onClose: () => _requestSwitchSurface(null),
                      )
                    : const SizedBox.shrink(key: ValueKey('drawer-documents-off')),
              ),
            ),
          ),

          Positioned.fill(
            child: IgnorePointer(
              ignoring: _activeDrawer != 'consensus',
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                reverseDuration: const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _activeDrawer == 'consensus'
                    ? ConsensusWebView(
                        key: const ValueKey('drawer-consensus'),
                        job: _currentJobId == null ? null : _jobsById[_currentJobId],
                        onClose: () => setState(() => _activeDrawer = null),
                      )
                    : const SizedBox.shrink(key: ValueKey('drawer-consensus-off')),
              ),
            ),
          ),

          if (_browserOpen)
            Positioned.fill(
              child: IgnorePointer(
                child: CachedThemeSurface(
                  assetPath: _currentTheme.assetPath,
                  preset: ThemeBlurPreset.scrim,
                ),
              ),
            ),

          // ================= PLANE 3: CONTEXTUAL SIDE NAV =================
          if (isMobile) ...[
            if (_isMobileSideNavOpen && railVisible && _activeDrawer != 'market')
              Positioned.fill(
                child: VScrim(soft: true, onTap: () => setState(() => _isMobileSideNavOpen = false)),
              ),
            if (railVisible && _activeDrawer != 'market')
              Positioned(
                left: 10,
                top: _activeDrawer == null ? MediaQuery.paddingOf(context).top + 76 : null,
                bottom: _activeDrawer == null ? null : MediaQuery.paddingOf(context).bottom + 94,
                child: RepaintBoundary(
                  child: IgnorePointer(
                    ignoring: modalOverlayOpen,
                    child: ExcludeSemantics(
                      excluding: modalOverlayOpen,
                      child: _buildSideNav(isMobile: true),
                    ),
                  ),
                ),
              ),
          ] else ...[
            if (railVisible)
              Positioned(
                left: 12,
                bottom: 84,
                child: RepaintBoundary(
                  child: IgnorePointer(
                    ignoring: modalOverlayOpen,
                    child: ExcludeSemantics(
                      excluding: modalOverlayOpen,
                      child: _buildSideNav(isMobile: false),
                    ),
                  ),
                ),
              ),
          ],

          // ================= MUSIC WIDGET: draggable, stays where it is placed =================
          if (_activeDrawer != 'premium' && _activeDrawer != 'smartgen')
            Builder(builder: (context) {
              final size = MediaQuery.of(context).size;
              final topSafe = MediaQuery.paddingOf(context).top + 54;
              final pos = _musicPos ?? Offset((size.width - 308) / 2, isMobile ? topSafe : 52);
              return Positioned(
                left: pos.dx,
                top: pos.dy,
                child: GestureDetector(
                  onPanUpdate: (d) => setState(() {
                    final n = (_musicPos ?? pos) + d.delta;
                    _musicPos = Offset(n.dx.clamp(0.0, size.width - 120), n.dy.clamp(0.0, size.height - 60));
                  }),
                  child: MusicWidget(onOpenLibrary: _openMusic),
                ),
              );
            }),

          // ================= PLANE 4: PERMANENT BOTTOM DOCK =================
          Positioned(
            left: 0,
            right: 0,
            bottom: 12,
            child: SafeArea(
              top: false,
              child: Center(
                child: RepaintBoundary(
                  child: PermanentNavBar(
                    isComposerSummoned: _isComposerSummoned,
                    onToggleComposer: _toggleComposer,
                    onHome: () {
                      if (_activeDrawer != null) {
                        _requestSwitchSurface(null);
                      } else {
                        _toggleComposer();
                      }
                    },
                    onApps: () => _openDrawer('apps'),
                    onSettings: () => _openDrawer('settings'),
                    activeDrawer: _activeDrawer,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
