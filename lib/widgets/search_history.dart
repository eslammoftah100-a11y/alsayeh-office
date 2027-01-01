import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../state/app_state.dart';
import 'ui.dart';

/// 1.60 الكمبيوتر: «آخر ما بحثت عنه» تحت خانة بحث القسم. لكل قسم قائمته، ولكل عضو على جهازه وحده.
/// تظهر عند الضغط على الخانة وهي فارغة، وتختفي مع أول حرف حتى لا تغطي النتائج.
class SearchHistoryBox extends StatefulWidget {
  const SearchHistoryBox({super.key, required this.section, required this.controller, required this.onChanged, this.focusNode, required this.builder});
  final String section;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;

  /// خانة البحث نفسها: تأخذ [FocusNode]، وما يُفعل عند Enter وعند الضغط، وهل القائمة ظاهرة.
  final Widget Function(FocusNode focus, VoidCallback submit, VoidCallback tap, bool open) builder;
  @override
  State<SearchHistoryBox> createState() => _SearchHistoryBoxState();
}

class _SearchHistoryBoxState extends State<SearchHistoryBox> {
  final _link = LayerLink();
  final _portal = OverlayPortalController();
  FocusNode? _own;
  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());
  List<String> _items = const [];
  bool _open = false;

  AppState get _s => context.read<AppState>();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_sync);
    widget.controller.addListener(_sync);
  }

  @override
  void didUpdateWidget(SearchHistoryBox old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_sync);
      widget.controller.addListener(_sync);
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_sync);
    widget.controller.removeListener(_sync);
    _own?.dispose();
    super.dispose();
  }

  void _sync() {
    if (!mounted) return;
    _set(_focus.hasFocus && widget.controller.text.isEmpty);
  }

  void _set(bool v) {
    if (v) _items = _s.searchesOf(widget.section);
    v = v && _items.isNotEmpty;
    if (v == _open) return;
    setState(() => _open = v);
    v ? _portal.show() : _portal.hide();
  }

  void _submit() {
    _s.addSearch(widget.section, widget.controller.text);
    _sync();
  }

  void _pick(String q) {
    _s.addSearch(widget.section, q);
    widget.controller.value = TextEditingValue(text: q, selection: TextSelection.collapsed(offset: q.length));
    widget.onChanged?.call(q);
    _focus.requestFocus();
  }

  void _remove(String? q) {
    q == null ? _s.clearSearches(widget.section) : _s.removeSearch(widget.section, q);
    setState(() => _items = _s.searchesOf(widget.section));
    if (_items.isEmpty) _set(false);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => Positioned(
          left: 0,
          top: 0,
          child: CompositedTransformFollower(
            link: _link,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            offset: const Offset(0, 7),
            showWhenUnlinked: false,
            // جزء من الخانة: الضغط عليه لا يُفقدها التركيز.
            child: TextFieldTapRegion(
              child: ExcludeFocus(
                child: SizedBox(width: box.maxWidth < 280 ? 280 : box.maxWidth, child: _panel(context)),
              ),
            ),
          ),
        ),
        // Esc يغلق القائمة وحدها أولاً.
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (_, e) {
            if (!_open || e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.escape) return KeyEventResult.ignored;
            _set(false);
            return KeyEventResult.handled;
          },
          child: widget.builder(_focus, _submit, _sync, _open),
        ),
      ),
    ),
  );

  Widget _panel(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      key: const Key('search-history'),
      constraints: const BoxConstraints(maxHeight: 440),
      decoration: BoxDecoration(
        color: p.surf,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: p.dark ? 0.5 : 0.2), blurRadius: 24, offset: const Offset(0, 8))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  Expanded(child: Text('آخر ما بحثت عنه', style: txt(FS.meta, p.goldt, w: FontWeight.w600))),
                  Tap(
                    key: const Key('search-history-clear'),
                    onTap: () => _remove(null),
                    child: Text('مسح الكل', style: txt(FS.meta, p.red, w: FontWeight.w600)),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                children: [
                  for (final (i, q) in _items.indexed) _HistoryRow(key: ValueKey('history-$q'), text: q, line: i < _items.length - 1, onTap: () => _pick(q), onRemove: () => _remove(q)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends StatefulWidget {
  const _HistoryRow({super.key, required this.text, required this.line, required this.onTap, required this.onRemove});
  final String text;
  final bool line;
  final VoidCallback onTap, onRemove;
  @override
  State<_HistoryRow> createState() => _HistoryRowState();
}

class _HistoryRowState extends State<_HistoryRow> {
  bool _over = false;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _over = true),
      onExit: (_) => setState(() => _over = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 37,
          decoration: BoxDecoration(color: _over ? p.chip : Colors.transparent, borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: DecoratedBox(
            decoration: BoxDecoration(border: widget.line && !_over ? Border(bottom: BorderSide(color: p.line)) : null),
            child: Row(
              children: [
                AppIcon('clock', color: p.mut, size: 17),
                const Gap(10),
                Expanded(child: Text(widget.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(FS.body, p.ink))),
                const Gap(8),
                Semantics(
                  button: true,
                  label: 'حذف «${widget.text}» من آخر ما بحثت عنه',
                  child: GestureDetector(
                    key: ValueKey('history-x-${widget.text}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onRemove,
                    child: SizedBox(width: 30, height: 36, child: Center(child: AppIcon('x', color: _over ? p.red : p.mut, size: 15))),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
