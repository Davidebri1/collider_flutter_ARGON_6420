// Collider composer — shared across Home, ConversationView, HistoryPane, and Discover with isolated Drafts IDs.
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/api/collider_api.dart';
import '../../core/drafts.dart';
import '../../core/vision/vision_kit.dart';
import '../../core/voice/voice.dart';

class FloatingPrompt extends StatefulWidget {
  static final ValueNotifier<String?> attach = ValueNotifier(null);
  static final Map<String, ValueNotifier<String?>> _attachById = {'composer': attach};

  static void attachTo(String draftId, String path) {
    (_attachById[draftId] ??= ValueNotifier<String?>(null)).value = path;
  }

  /// Unique Drafts key so each surface's text & attachments remain isolated.
  final String draftId;

  /// When true, omits the outer tuck chevron and redundant nested VGlass wrapper
  /// so the exact same Composer (+ Options, Modes, Attach, Voice, Private, Chips)
  /// fits natively inside panels like ConversationView, HistoryPane, and Discover.
  final bool embedded;
  final double? maxOptionsHeight;

  final String hintText;
  final bool summoned;
  final bool busy;
  final AskMode mode;
  final bool incognito;
  final ValueChanged<AskMode> onMode;
  final ValueChanged<bool> onIncognito;
  final void Function(String prompt, List<String> attachments) onSubmitPrompt;
  final VoidCallback onSummon;
  final VoidCallback onTuck;
  final String? continuingTitle;
  final VoidCallback? onNewConversation;

  /// Optional top horizontal model selector ribbon (e.g., collapsible fighting-game character tabs).
  final Widget? topRibbon;

  final String? voice;
  final ValueChanged<bool>? onVoiceChat;
  final VoidCallback? onMic;

  const FloatingPrompt({
    super.key,
    this.draftId = 'composer',
    this.embedded = false,
    this.maxOptionsHeight,
    this.hintText = 'Enter message',
    this.summoned = true,
    required this.mode,
    required this.incognito,
    required this.onMode,
    required this.onIncognito,
    required this.onSubmitPrompt,
    this.onSummon = _noop,
    this.onTuck = _noop,
    this.busy = false,
    this.continuingTitle,
    this.onNewConversation,
    this.topRibbon,
    this.voice,
    this.onVoiceChat,
    this.onMic,
  });

  static void _noop() {}

  @override
  State<FloatingPrompt> createState() => _FloatingPromptState();
}

class _FloatingPromptState extends State<FloatingPrompt> {
  late TextEditingController _ctrl = Drafts.text(widget.draftId);
  final FocusNode _focus = FocusNode();
  late List<String> _files = Drafts.files(widget.draftId);
  bool _options = false;
  final OverlayPortalController _trayCtrl = OverlayPortalController();
  final LayerLink _plusLink = LayerLink();
  final Object _trayGroup = Object();
  ValueNotifier<String?>? _attachListenable;

  @override
  void initState() {
    super.initState();
    _attachListenable = (FloatingPrompt._attachById[widget.draftId] ??= ValueNotifier<String?>(null))
      ..addListener(_attached);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  bool _onKey(KeyEvent e) {
    if (_options && e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) {
      _setOptions(false);
      return true;
    }
    return false;
  }

  void _setOptions(bool open) {
    if (!mounted) return;
    if (_options == open) return;
    setState(() => _options = open);
    if (open) {
      _trayCtrl.show();
    } else {
      _trayCtrl.hide();
    }
  }

  void _attached() {
    final listenable = _attachListenable;
    if (listenable == null) return;
    final f = listenable.value;
    if (f == null) return;
    listenable.value = null;
    if (mounted && !_files.contains(f)) setState(() => _files.add(f));
    Drafts.touch();
  }

  @override
  void didUpdateWidget(covariant FloatingPrompt old) {
    super.didUpdateWidget(old);
    if (old.draftId != widget.draftId) {
      _attachListenable?.removeListener(_attached);
      _ctrl = Drafts.text(widget.draftId);
      _files = Drafts.files(widget.draftId);
      _options = false;
      _trayCtrl.hide();
      _attachListenable = (FloatingPrompt._attachById[widget.draftId] ??= ValueNotifier<String?>(null))
        ..addListener(_attached);
    }
    if (!widget.embedded && widget.summoned && !old.summoned) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
    }
    if (!widget.summoned && old.summoned) {
      _options = false;
      _trayCtrl.hide();
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _attachListenable?.removeListener(_attached);
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _ctrl.text.trim();
    if ((text.isEmpty && _files.isEmpty) || widget.busy) return;
    widget.onSubmitPrompt(text, List.of(_files));
    Drafts.sent(widget.draftId);
    _setOptions(false);
  }

  Future<void> _attach() async {
    _setOptions(false);
    try {
      final r = await FilePicker.platform.pickFiles(allowMultiple: true, withData: true);
      if (r == null) return;
      for (final f in r.files) {
        if (f.bytes == null) continue;
        final saved = await ColliderApi.instance.uploadFile(f.name, f.bytes!);
        if (saved != null && mounted) setState(() => _files.add(saved));
        Drafts.touch();
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) {
      return _open(embedded: true);
    }
    return GestureDetector(
      onVerticalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v > 200 && widget.summoned) widget.onTuck();
        if (v < -200 && !widget.summoned) widget.onSummon();
      },
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        reverseDuration: const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(position: Tween(begin: const Offset(0, 0.08), end: Offset.zero).animate(a), child: child),
        ),
        child: widget.summoned ? _open(embedded: false) : _tucked(),
      ),
    );
  }

  Widget _tucked() {
    return VPress(
      key: const ValueKey('tucked'),
      onTap: widget.onSummon,
      tooltip: 'Compose',
      child: VGlass(
        radius: 16,
        material: VMaterial.resting,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.keyboard_arrow_up_rounded, size: 15, color: VColors.textSecondary),
            const SizedBox(width: 5),
            Text(
              'Ask…',
              style: VType.caption(color: VColors.textSecondary, weight: FontWeight.w500).copyWith(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _open({required bool embedded}) {
    final cont = widget.continuingTitle?.trim() ?? '';
    final chosen = <Widget>[
      if (cont.isNotEmpty && widget.onNewConversation != null)
        VChip(
          label: 'Continuing: ${cont.length > 22 ? "${cont.substring(0, 21)}…" : cont}  ×',
          selected: true,
          onTap: widget.onNewConversation!,
        ),
      if (widget.mode != AskMode.chat) VChip(label: widget.mode.label, selected: true, onTap: () => widget.onMode(AskMode.chat)),
      if (widget.voice != null) VChip(label: 'Voice Chat', selected: true, onTap: () => widget.onVoiceChat?.call(false)),
      if (widget.incognito) VChip(label: 'Private', selected: true, onTap: () => widget.onIncognito(false)),
      for (final f in _files)
        VChip(
            label: () {
              final n = f.split('/').last;
              return n.length > 22 ? '${n.substring(0, 21)}…' : n;
            }(),
            selected: true,
            onTap: () {
              setState(() => _files.remove(f));
              Drafts.touch();
            }),
    ];

    final inner = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!embedded)
          Center(
            child: VPress(
              onTap: widget.onTuck,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 18, vertical: 1),
                child: Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: VColors.textSecondary),
              ),
            ),
          ),
        if (widget.topRibbon != null) widget.topRibbon!,
        if (chosen.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Wrap(spacing: 5, runSpacing: 5, children: chosen),
          ),
        if (!embedded) const SizedBox(height: 2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            OverlayPortal(
              controller: _trayCtrl,
              overlayChildBuilder: (_) => Positioned(
                left: 0,
                top: 0,
                child: CompositedTransformFollower(
                  link: _plusLink,
                  showWhenUnlinked: false,
                  targetAnchor: Alignment.topLeft,
                  followerAnchor: Alignment.bottomLeft,
                  offset: const Offset(0, -10),
                  child: TapRegion(
                    groupId: _trayGroup,
                    onTapOutside: (_) => _setOptions(false),
                    child: SizedBox(
                      width: 192,
                      child: VGlass(
                        radius: 16,
                        material: VMaterial.elevated,
                        padding: const EdgeInsets.all(4),
                        child: _optionRows(embedded: false),
                      ),
                    ),
                  ),
                ),
              ),
              child: CompositedTransformTarget(
                link: _plusLink,
                child: TapRegion(
                  groupId: _trayGroup,
                  child: VCircleButton(
                    icon: _options ? Icons.close_rounded : Icons.add_rounded,
                    size: embedded ? 28 : 30,
                    selected: true,
                    iconColor: Colors.white,
                    tooltip: 'Options',
                    onTap: () => _setOptions(!_options),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: VRecessed(
                radius: 16,
                padding: EdgeInsets.fromLTRB(embedded ? 11 : 12, 0, embedded ? 3 : 4, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: embedded ? 5.5 : 6.5),
                        child: TextField(
                          controller: _ctrl,
                          focusNode: _focus,
                          minLines: 1,
                          maxLines: embedded ? 3 : 4,
                          cursorColor: VColors.textPrimary,
                          textInputAction: TextInputAction.send,
                          style: VType.callout(weight: FontWeight.w500).copyWith(fontSize: 11, height: 15 / 11),
                          decoration: InputDecoration(
                            hintText: widget.hintText,
                            hintStyle: VType.callout(color: const Color(0x99FFFFFF), weight: FontWeight.w400)
                                .copyWith(fontSize: 11, height: 15 / 11),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                          onSubmitted: (_) => _submit(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: widget.voice != null && widget.onMic != null
                          ? _MicButton(
                              phase: widget.voice!,
                              busy: widget.busy,
                              onTap: () => _ctrl.text.trim().isEmpty ? widget.onMic!() : _submit(),
                            )
                          : _SendButton(busy: widget.busy, onTap: _submit),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );

    if (embedded) {
      return inner;
    }

    return VGlass(
      key: const ValueKey('open'),
      material: VMaterial.resting,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(8, 3, 8, 7),
      child: inner,
    );
  }

  Widget _optionRows({required bool embedded}) {
    final cont = widget.continuingTitle?.trim() ?? '';
    final rowH = embedded ? 19.5 : 23.0;
    final col = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (cont.isNotEmpty && widget.onNewConversation != null)
          _Option(
            icon: Icons.add_comment_outlined,
            label: 'New Conversation',
            height: rowH,
            onTap: () {
              _setOptions(false);
              widget.onNewConversation?.call();
            },
          ),
        _Option(icon: Icons.attach_file_rounded, label: 'Attach', height: rowH, onTap: _attach),
        for (final m in AskMode.values.where((m) => m != AskMode.chat))
          _Option(
            icon: m.icon,
            label: m.label,
            height: rowH,
            on: widget.mode == m,
            onTap: () => widget.onMode(widget.mode == m ? AskMode.chat : m),
          ),
        if (widget.onVoiceChat != null && Voice.instance.supported)
          _Option(
            icon: Icons.mic_rounded,
            label: 'Voice Chat',
            height: rowH,
            on: widget.voice != null,
            onTap: () {
              _setOptions(false);
              widget.onVoiceChat!(widget.voice == null);
            },
          ),
        _Option(
          icon: Icons.visibility_off_outlined,
          label: 'Private',
          height: rowH,
          on: widget.incognito,
          onTap: () => widget.onIncognito(!widget.incognito),
        ),
      ],
    );

    if (embedded) {
      return Container(
        margin: const EdgeInsets.only(bottom: 4),
        constraints: BoxConstraints(maxHeight: widget.maxOptionsHeight ?? 132),
        decoration: BoxDecoration(
          color: const Color(0x38000000),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x24FFFFFF), width: 0.6),
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(3),
          child: col,
        ),
      );
    }

    return col;
  }
}

class _Option extends StatelessWidget {
  final IconData icon;
  final String label;
  final double height;
  final bool on;
  final VoidCallback onTap;
  const _Option({required this.icon, required this.label, required this.onTap, this.on = false, this.height = 28});

  @override
  Widget build(BuildContext context) {
    final compact = height < 22;
    return VPress(
      onTap: onTap,
      child: AnimatedContainer(
        duration: VMotion.fast,
        height: height,
        padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10),
        decoration: BoxDecoration(
          color: on ? const Color(0x24FFFFFF) : Colors.transparent,
          borderRadius: BorderRadius.circular(compact ? 8 : 10),
        ),
        child: Row(
          children: [
            Icon(icon, size: compact ? 13 : 15, color: vHueFor(icon) ?? (on ? VColors.textPrimary : VColors.textSecondary)),
            SizedBox(width: compact ? 7 : 9),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                style: compact ? VType.callout(weight: FontWeight.w500).copyWith(fontSize: 10.5, height: 1.2) : VType.callout(weight: FontWeight.w500),
              ),
            ),
            if (on) Icon(Icons.check_rounded, size: compact ? 13 : 15, color: VColors.textPrimary),
          ],
        ),
      ),
    );
  }
}

class _MicButton extends StatelessWidget {
  final String phase;
  final bool busy;
  final VoidCallback onTap;
  const _MicButton({required this.phase, required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final listening = phase == 'listening';
    return VPress(
      onTap: onTap,
      child: ValueListenableBuilder<double>(
        valueListenable: Voice.instance.level,
        builder: (_, level, __) => SizedBox(
          width: 26,
          height: 26,
          child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            if (listening)
              AnimatedContainer(
                duration: const Duration(milliseconds: 80),
                width: 26 + 14 * level,
                height: 26 + 14 * level,
                decoration: BoxDecoration(shape: BoxShape.circle, color: VHue.red.withValues(alpha: 0.28)),
              ),
            AnimatedContainer(
              duration: VMotion.base,
              width: 26,
              height: 26,
              decoration: BoxDecoration(color: listening ? VHue.red : VColors.fillActive, shape: BoxShape.circle),
              child: Center(
                child: busy || phase == 'thinking'
                    ? const CupertinoActivityIndicator(radius: 7, color: Colors.white)
                    : Icon(
                        phase == 'speaking' ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                        size: 15,
                        color: phase == 'speaking' ? VHue.red : Colors.white,
                      ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _SendButton extends StatefulWidget {
  final bool busy;
  final VoidCallback onTap;
  const _SendButton({required this.busy, required this.onTap});
  @override
  State<_SendButton> createState() => _SendButtonState();
}

class _SendButtonState extends State<_SendButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      child: SizedBox(
        width: 28,
        height: 26,
        child: Center(
          child: AnimatedScale(
            scale: _down ? 0.86 : 1.0,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: VMotion.base,
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: Colors.white.withValues(alpha: 0.72), blurRadius: 11, spreadRadius: 0.5),
                  BoxShadow(color: Colors.white.withValues(alpha: 0.28), blurRadius: 20, spreadRadius: 1.5),
                ],
              ),
              child: Center(
                child: AnimatedSwitcher(
                  duration: VMotion.fast,
                  child: widget.busy
                      ? const CupertinoActivityIndicator(key: ValueKey('b'), radius: 6.8, color: Color(0xFF0A0A0E))
                      : const Icon(Icons.arrow_upward_rounded, key: ValueKey('s'), size: 15, color: Color(0xFF0A0A0E)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Collapsible horizontal model-selector ribbon anchored above the composer:
/// - Vertical fighting-game character-tab strips read bottom-to-top
/// - Models excluded via Group Toggle smoothly disappear (`opacity 0` + `width 0`)
/// - Remaining tabs can be granularly toggled on/muted grayed-out directly here.
class ComposerModelRibbon extends StatelessWidget {
  final List<({String id, String shortLabel, String fullLabel, Color color})> models;
  final Set<String> hiddenByGroupIds;
  final Set<String> mutedInRibbonIds;
  final bool collapsed;
  final VoidCallback onToggleCollapse;
  final ValueChanged<String> onToggleModel;

  const ComposerModelRibbon({
    super.key,
    required this.models,
    required this.hiddenByGroupIds,
    required this.mutedInRibbonIds,
    required this.collapsed,
    required this.onToggleCollapse,
    required this.onToggleModel,
  });

  @override
  Widget build(BuildContext context) {
    if (models.isEmpty) return const SizedBox.shrink();
    final activeCount = models.where((m) => !hiddenByGroupIds.contains(m.id) && !mutedInRibbonIds.contains(m.id)).length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Compact collapse bar
          VPress(
            onTap: onToggleCollapse,
            tooltip: collapsed ? 'Show selected models' : 'Collapse model strip',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                children: [
                  AnimatedRotation(
                    turns: collapsed ? 0.5 : 0.0,
                    duration: VMotion.fast,
                    curve: Curves.easeOutCubic,
                    child: const Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: VColors.textSecondary),
                  ),
                  const SizedBox(width: 4),
                  for (final m in models)
                    if (!hiddenByGroupIds.contains(m.id))
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.only(right: 3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: mutedInRibbonIds.contains(m.id) ? const Color(0x3DFFFFFF) : m.color,
                        ),
                      ),
                  const Spacer(),
                  Text(
                    '$activeCount/${models.length}',
                    style: VType.geist(9.5, weight: FontWeight.w600, color: VColors.textSecondary, height: 1.1),
                  ),
                ],
              ),
            ),
          ),
          // Collapsible horizontal character-selector ribbon
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: collapsed
                ? const SizedBox(width: double.infinity, height: 0)
                : SizedBox(
                    height: 38,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final m in models)
                            () {
                              final hiddenByGroup = hiddenByGroupIds.contains(m.id);
                              final muted = mutedInRibbonIds.contains(m.id);
                              final lit = !hiddenByGroup && !muted;
                              return ClipRect(
                                child: AnimatedSize(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  child: AnimatedOpacity(
                                    duration: const Duration(milliseconds: 180),
                                    curve: Curves.easeOutCubic,
                                    opacity: hiddenByGroup ? 0.0 : (muted ? 0.42 : 1.0),
                                    child: AnimatedScale(
                                      duration: const Duration(milliseconds: 180),
                                      curve: Curves.easeOutCubic,
                                      scale: hiddenByGroup ? 0.65 : 1.0,
                                      child: hiddenByGroup
                                          ? const SizedBox(width: 0, height: 38)
                                          : Padding(
                                              padding: const EdgeInsets.only(right: 4),
                                              child: VPress(
                                                onTap: () => onToggleModel(m.id),
                                                tooltip: m.fullLabel,
                                                child: AnimatedContainer(
                                                  duration: VMotion.fast,
                                                  width: 24,
                                                  height: 38,
                                                  decoration: BoxDecoration(
                                                    borderRadius: BorderRadius.circular(6),
                                                    color: lit
                                                        ? Color.alphaBlend(m.color.withValues(alpha: 0.24), const Color(0x52121622))
                                                        : const Color(0x2414161D),
                                                    border: Border.all(
                                                      color: lit ? m.color.withValues(alpha: 0.82) : const Color(0x28FFFFFF),
                                                      width: lit ? 0.9 : 0.6,
                                                    ),
                                                    boxShadow: lit
                                                        ? [BoxShadow(color: m.color.withValues(alpha: 0.28), blurRadius: 8, spreadRadius: -2)]
                                                        : null,
                                                  ),
                                                  child: Column(
                                                    children: [
                                                      Container(
                                                        height: 3,
                                                        decoration: BoxDecoration(
                                                          color: lit ? m.color : const Color(0x38FFFFFF),
                                                          borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                                                        ),
                                                      ),
                                                      Expanded(
                                                        child: Center(
                                                          child: RotatedBox(
                                                            quarterTurns: 3,
                                                            child: Text(
                                                              m.shortLabel,
                                                              maxLines: 1,
                                                              overflow: TextOverflow.ellipsis,
                                                              style: VType.geist(
                                                                8.5,
                                                                weight: lit ? FontWeight.w700 : FontWeight.w500,
                                                                color: lit ? Colors.white : const Color(0x99FFFFFF),
                                                                height: 1.0,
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
                                ),
                              );
                            }(),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
