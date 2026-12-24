import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A selection menu or a search field with an anchored suggestions menu.
/// Supply a controller for search mode. The caller owns asynchronous results.
class FireWatchSelectionField<T> extends StatefulWidget {
  const FireWatchSelectionField({
    super.key,
    required this.label,
    required this.options,
    required this.labelFor,
    required this.onSelected,
    this.controller,
    this.onQueryChanged,
    this.valueLabel,
    this.loading = false,
    this.error,
    this.enabled = true,
    this.minQueryLength = 2,
    this.emptyMessage = 'No results found. Try a different search.',
  });

  final String label;
  final List<T> options;
  final String Function(T) labelFor;
  final ValueChanged<T> onSelected;
  final TextEditingController? controller;
  final ValueChanged<String>? onQueryChanged;
  final String? valueLabel;
  final bool loading;
  final String? error;
  final bool enabled;
  final int minQueryLength;
  final String emptyMessage;

  @override
  State<FireWatchSelectionField<T>> createState() =>
      _FireWatchSelectionFieldState<T>();
}

class _FireWatchSelectionFieldState<T>
    extends State<FireWatchSelectionField<T>> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  final _anchor = GlobalKey();
  final _group = Object();
  bool _open = false;
  bool _above = false;
  double _width = 0;
  double _height = 220;
  int _highlight = -1;

  bool get _search => widget.controller != null;

  void _expand() {
    if (!widget.enabled || _open) return;
    final box = _anchor.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final below = screenHeight - keyboard - top - box.size.height - 8;
    final above = top - 8;
    setState(() {
      _width = box.size.width;
      _above = below < 120 && above > below;
      _height = math.max(48, math.min(240, _above ? above : below));
      _highlight = -1;
      _open = true;
    });
    _portal.show();
  }

  void _collapse() {
    if (!_open) return;
    _portal.hide();
    setState(() {
      _open = false;
      _highlight = -1;
    });
  }

  void _choose(T option) {
    _collapse();
    if (_search) FocusScope.of(context).unfocus();
    widget.onSelected(option);
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape && _open) {
      _collapse();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
        event.logicalKey == LogicalKeyboardKey.arrowUp) {
      if (!_open) _expand();
      if (widget.options.isEmpty) return KeyEventResult.ignored;
      setState(() {
        _highlight = event.logicalKey == LogicalKeyboardKey.arrowDown
            ? (_highlight + 1) % widget.options.length
            : (_highlight <= 0 ? widget.options.length - 1 : _highlight - 1);
      });
      return KeyEventResult.handled;
    }
    if (_open &&
        event.logicalKey == LogicalKeyboardKey.enter &&
        _highlight >= 0 &&
        _highlight < widget.options.length) {
      _choose(widget.options[_highlight]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final query = widget.controller?.text.trim() ?? '';
    final waitingForQuery = _search && query.length < widget.minQueryLength;
    return TapRegion(
      groupId: _group,
      onTapOutside: (_) => _collapse(),
      child: Focus(
        onKeyEvent: _key,
        child: OverlayPortal(
          controller: _portal,
          overlayChildBuilder: (context) => Positioned.fill(
            child: Align(
              alignment: Alignment.topLeft,
              child: CompositedTransformFollower(
                link: _link,
                showWhenUnlinked: false,
                targetAnchor: _above ? Alignment.topLeft : Alignment.bottomLeft,
                followerAnchor: _above
                    ? Alignment.bottomLeft
                    : Alignment.topLeft,
                offset: Offset(0, _above ? -4 : 4),
                child: TapRegion(
                  groupId: _group,
                  child: Material(
                    color: colors.surface,
                    elevation: 8,
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: SizedBox(
                      width: _width,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: _height),
                        child: widget.loading
                            ? const Padding(
                                padding: EdgeInsets.all(16),
                                child: LinearProgressIndicator(),
                              )
                            : widget.error != null
                            ? Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(
                                  widget.error!,
                                  style: TextStyle(color: colors.error),
                                ),
                              )
                            : waitingForQuery
                            ? Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(
                                  'Type at least ${widget.minQueryLength} characters to search.',
                                ),
                              )
                            : widget.options.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(widget.emptyMessage),
                              )
                            : ListView.builder(
                                shrinkWrap: true,
                                padding: EdgeInsets.zero,
                                itemCount: widget.options.length,
                                itemBuilder: (context, index) {
                                  final option = widget.options[index];
                                  return ListTile(
                                    dense: true,
                                    selected:
                                        index == _highlight ||
                                        (!_search &&
                                            widget.labelFor(option) ==
                                                widget.valueLabel),
                                    title: Text(widget.labelFor(option)),
                                    onTap: () => _choose(option),
                                  );
                                },
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          child: CompositedTransformTarget(
            key: _anchor,
            link: _link,
            child: _search
                ? TextField(
                    controller: widget.controller,
                    enabled: widget.enabled,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: widget.label,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        tooltip: _open
                            ? 'Collapse suggestions'
                            : 'Expand suggestions',
                        onPressed: widget.enabled
                            ? () => _open ? _collapse() : _expand()
                            : null,
                        icon: Icon(
                          _open
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                        ),
                      ),
                    ),
                    onTap: _expand,
                    onChanged: (value) {
                      setState(() => _highlight = -1);
                      _expand();
                      widget.onQueryChanged?.call(value);
                    },
                    onSubmitted: (_) {
                      if (_open &&
                          !waitingForQuery &&
                          !widget.loading &&
                          widget.error == null &&
                          widget.options.isNotEmpty) {
                        _choose(
                          widget.options[_highlight < 0
                              ? 0
                              : math.min(
                                  _highlight,
                                  widget.options.length - 1,
                                )],
                        );
                      } else {
                        _collapse();
                      }
                    },
                  )
                : InkWell(
                    onTap: widget.enabled
                        ? () => _open ? _collapse() : _expand()
                        : null,
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: widget.label,
                        enabled: widget.enabled,
                        suffixIcon: Icon(
                          _open
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                        ),
                      ),
                      child: Text(widget.valueLabel ?? 'Select…'),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
