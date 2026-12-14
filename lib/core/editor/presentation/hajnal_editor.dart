import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_quill/quill_delta.dart' as delta;
import 'package:flutter_quill/flutter_quill.dart' as quill;

import '../../theme/domain/style_roles.dart';
import '../../theme/hajnal_theme.dart';
import '../domain/editor_document.dart';
import 'ime_transition.dart';

export 'ime_transition.dart' show HajnalImePhase, HajnalImeTransition;

class HajnalEditorController extends ChangeNotifier {
  HajnalEditorController(EditorDocument initial, {bool readOnly = false}) {
    quill.Document document;
    try {
      document = quill.Document.fromJson(initial.ops);
      _initial = initial;
    } catch (_) {
      _initial = initial.readOnlyFallback;
      document = quill.Document.fromJson(_initial.ops);
    }
    _quill = quill.QuillController(
      document: document,
      selection: const TextSelection.collapsed(offset: 0),
      readOnly: readOnly || !_initial.canEdit,
      onReplaceText: (index, length, data) {
        if (data == null || data is String) return true;
        if (data is! delta.Delta) return false;
        final safe = _safeDelta(data);
        data.operations
          ..clear()
          ..addAll(safe.operations);
        return data.isNotEmpty;
      },
      config: quill.QuillControllerConfig(
        // Quill 11.5.0 exposes rich paste filtering through this API.
        // ignore: experimental_member_use
        clipboardConfig: quill.QuillClipboardConfig(
          // ignore: experimental_member_use
          onRichTextPaste: (value, _) async => _safeDelta(value),
        ),
      ),
    );
    _quill.addListener(_changed);
    focusNode.addListener(_focusChanged);
  }

  static delta.Delta _safeDelta(delta.Delta value) {
    final result = delta.Delta();
    for (final operation in value.toList()) {
      if (!operation.isInsert || operation.data is! String) continue;
      final attributes = Map<String, dynamic>.from(operation.attributes ?? {});
      attributes.removeWhere(
        (key, value) => !EditorDocument.supportedAttribute(key, value),
      );
      result.insert(operation.data, attributes.isEmpty ? null : attributes);
    }
    return result;
  }

  late final EditorDocument _initial;
  late final quill.QuillController _quill;
  final FocusNode focusNode = FocusNode();
  ValueChanged<EditorDocument>? onChanged;
  VoidCallback? onBlur;
  VoidCallback? revealCaret;

  void setReadOnly(bool value) {
    _quill.readOnly = value || !_initial.canEdit;
    if (value) focusNode.unfocus();
  }

  void _focusChanged() {
    if (!focusNode.hasFocus) onBlur?.call();
    notifyListeners();
  }

  String? _lastJson;

  void _changed() {
    if (_initial.canEdit) {
      final ops = _quill.document.toDelta().toJson().map((operation) {
        final copy = Map<String, dynamic>.from(operation);
        final attributes = copy['attributes'];
        if (attributes is Map && attributes.containsKey('link')) {
          final safe = Map<String, dynamic>.from(attributes)..remove('link');
          if (safe.isEmpty) {
            copy.remove('attributes');
          } else {
            copy['attributes'] = safe;
          }
        }
        return copy;
      }).toList();
      final current = EditorDocument.fromOps(ops);
      _lastJson ??= _initial.json ?? EditorDocument.fromOps(_initial.ops).json;
      if (current.json != _lastJson) {
        _lastJson = current.json;
        onChanged?.call(current);
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    focusNode.removeListener(_focusChanged);
    focusNode.dispose();
    _quill.removeListener(_changed);
    _quill.dispose();
    super.dispose();
  }
}

class HajnalEditor extends StatefulWidget {
  const HajnalEditor({
    super.key,
    required this.controller,
    required this.onChanged,
    this.placeholder,
    this.expands = false,
  });
  final HajnalEditorController controller;
  final ValueChanged<EditorDocument> onChanged;
  final String? placeholder;
  final bool expands;

  @override
  State<HajnalEditor> createState() => _HajnalEditorState();
}

class _HajnalEditorState extends State<HajnalEditor> {
  final _scroll = ScrollController();
  final _editorKey = GlobalKey<quill.EditorState>();
  bool _revealScheduled = false;

  void _revealCaret() {
    if (!widget.controller.focusNode.hasFocus || _revealScheduled) return;
    _revealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      if (!mounted || !widget.controller.focusNode.hasFocus) return;
      final render = _editorKey.currentState?.renderEditor;
      final selection = widget.controller._quill.selection;
      if (render == null || !selection.isValid) return;
      render.showOnScreen(
        rect: render.getLocalRectForCaret(selection.extent).inflate(8),
      );
    });
  }

  @override
  void initState() {
    super.initState();
    widget.controller.onChanged = widget.onChanged;
    widget.controller.revealCaret = _revealCaret;
    widget.controller.addListener(_revealCaret);
  }

  @override
  void didUpdateWidget(covariant HajnalEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.onChanged = null;
      oldWidget.controller.revealCaret = null;
      oldWidget.controller.removeListener(_revealCaret);
      widget.controller.revealCaret = _revealCaret;
      widget.controller.addListener(_revealCaret);
    }
    widget.controller.onChanged = widget.onChanged;
  }

  @override
  void dispose() {
    widget.controller.onChanged = null;
    widget.controller.revealCaret = null;
    widget.controller.removeListener(_revealCaret);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final editor = quill.QuillEditor(
      controller: widget.controller._quill,
      focusNode: widget.controller.focusNode,
      scrollController: _scroll,
      config: quill.QuillEditorConfig(
        expands: widget.expands,
        minHeight: widget.expands ? null : 120,
        maxHeight: widget.expands ? null : 280,
        editorKey: _editorKey,
        padding: widget.expands
            ? const EdgeInsets.symmetric(vertical: 8)
            : const EdgeInsets.all(14),
        placeholder: widget.placeholder,
        onTapOutsideEnabled: false,
        customStyles: quill.DefaultStyles(
          paragraph: quill.DefaultTextBlockStyle(
            style.text(TextRole.editor),
            const quill.HorizontalSpacing(0, 0),
            const quill.VerticalSpacing(0, 0),
            const quill.VerticalSpacing(0, 0),
            null,
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.controller._initial.canEdit)
          const Text(
            'A formázás nem olvasható; az eredeti dokumentumot megőrizzük.',
          ),
        if (widget.expands) Expanded(child: editor) else editor,
      ],
    );
  }
}

class HajnalEditorHost extends StatefulWidget {
  const HajnalEditorHost({
    super.key,
    required this.controller,
    required this.child,
    this.railLeading,
    this.compactRail = false,
    this.keyboardOnlyRail = false,
    this.railEnabled = true,
  });
  final HajnalEditorController controller;
  final Widget child;
  final Widget? railLeading;
  final bool compactRail;
  final bool keyboardOnlyRail;
  final bool railEnabled;
  @override
  State<HajnalEditorHost> createState() => _HajnalEditorHostState();
}

class HajnalImeInsets extends InheritedWidget {
  const HajnalImeInsets({
    super.key,
    required this.stream,
    required super.child,
  });
  final Stream<double?>? stream;
  static Stream<double?>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HajnalImeInsets>()?.stream;
  @override
  bool updateShouldNotify(HajnalImeInsets oldWidget) =>
      stream != oldWidget.stream;
}

class HajnalImeVisibility extends InheritedWidget {
  const HajnalImeVisibility({
    super.key,
    required this.visible,
    this.inset = 0,
    this.transition,
    required super.child,
  });
  final bool visible;
  final double inset;
  final HajnalImeTransition? transition;
  static HajnalImeTransition transitionOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<HajnalImeVisibility>();
    return scope?.transition ??
        HajnalImeTransition(
          phase: scope?.visible == true
              ? HajnalImePhase.open
              : HajnalImePhase.closed,
          inset: scope?.inset ?? 0,
          progress: scope?.visible == true ? 1 : 0,
        );
  }

  static double insetOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<HajnalImeVisibility>()
          ?.inset ??
      0;
  static bool of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<HajnalImeVisibility>()
          ?.visible ??
      false;
  @override
  bool updateShouldNotify(HajnalImeVisibility oldWidget) =>
      visible != oldWidget.visible ||
      inset != oldWidget.inset ||
      transition != oldWidget.transition;
}

class _HajnalEditorHostState extends State<HajnalEditorHost> {
  StreamSubscription<double?>? _subscription;
  Stream<double?>? _source;
  double? _nativePixels;
  double? _lastBottom;
  final _ime = HajnalImeTransitionTracker();
  double? _lastMetrics;
  bool _settled = true;
  bool _nativeEndpointPending = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final source = HajnalImeInsets.of(context);
    if (identical(source, _source)) return;
    unawaited(_subscription?.cancel());
    _source = source;
    _nativePixels = null;
    _settled = true;
    _nativeEndpointPending = false;
    _subscription = source?.listen(
      (sample) {
        if (mounted) {
          setState(() {
            _nativePixels = sample;
            _settled = sample == null;
            _nativeEndpointPending = sample == null;
          });
        }
      },
      onError: (Object _) {
        if (mounted) {
          setState(() {
            _nativePixels = null;
            _settled = false;
            _nativeEndpointPending = false;
          });
        }
      },
    );
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final metrics = MediaQuery.viewInsetsOf(context).bottom;
      final inset = _nativePixels == null
          ? metrics
          : _nativePixels! / View.of(context).devicePixelRatio;
      if (_lastMetrics != metrics) {
        final firstMetrics = _lastMetrics == null;
        _lastMetrics = metrics;
        if (_nativePixels == null && !firstMetrics && !_nativeEndpointPending) {
          _settled = false;
        }
      }
      _nativeEndpointPending = false;
      final transition = _ime.sample(
        inset,
        targetInset: _nativePixels != null ? metrics : null,
        settled: _settled,
      );
      final visible = widget.controller.focusNode.hasFocus || transition.active;
      final showRail = widget.keyboardOnlyRail
          ? transition.active && !widget.controller._quill.readOnly
          : widget.compactRail ||
                (visible && widget.controller._initial.canEdit);
      // The final rail-height of IME travel carries the whole rail below the
      // host clip; safe-area clearance belongs to the child, never the rail.
      final railFraction = widget.keyboardOnlyRail
          ? widget.controller._quill.readOnly
                ? 0.0
                : (transition.inset / _EditorRail.rowHeight).clamp(0.0, 1.0)
          : showRail
          ? 1.0
          : 0.0;
      final railInteractive = showRail && widget.railEnabled;
      final safeArea = MediaQuery.viewPaddingOf(context).bottom;
      final bottom = widget.keyboardOnlyRail
          ? transition.inset
          : math.max(transition.inset, safeArea);
      if (_lastBottom != bottom) {
        _lastBottom = bottom;
        widget.controller.revealCaret?.call();
      }
      return ClipRect(
        key: const Key('editor-host-clip'),
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: widget.keyboardOnlyRail
                      ? safeArea * (1 - railFraction)
                      : 0,
                ),
                child: HajnalImeVisibility(
                  visible: transition.active,
                  inset: transition.inset,
                  transition: transition,
                  child: widget.child,
                ),
              ),
            ),
            Align(
              heightFactor: railFraction,
              alignment: Alignment.topCenter,
              child: ExcludeFocus(
                excluding: !railInteractive,
                child: ExcludeSemantics(
                  excluding: !railInteractive,
                  child: IgnorePointer(
                    key: const Key('editor-rail-input-guard'),
                    ignoring: !railInteractive,
                    child: Opacity(
                      opacity: !showRail
                          ? 0
                          : widget.railEnabled
                          ? 1
                          : .5,
                      child: _EditorRail(
                        controller: widget.controller,
                        leading: widget.railLeading,
                        compact: widget.compactRail,
                        keyboardOnly: widget.keyboardOnlyRail,
                        active: showRail,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: bottom),
          ],
        ),
      );
    },
  );
}

class _EditorRail extends StatefulWidget {
  static const rowHeight = 52.0;

  const _EditorRail({
    required this.controller,
    this.leading,
    this.compact = false,
    this.keyboardOnly = false,
    this.active = true,
  });
  final HajnalEditorController controller;
  final Widget? leading;
  final bool compact;
  final bool keyboardOnly;
  final bool active;
  @override
  State<_EditorRail> createState() => _EditorRailState();
}

class _EditorRailState extends State<_EditorRail> {
  static const _colors = <String, String?>{
    'Alapértelmezett': null,
    'Fekete': '#000000',
    'Lila': '#6549C3',
    'Piros': '#D64264',
    'Sárga': '#FFE082',
    'Szürke': '#71668A',
    'Narancs': '#D97B42',
    'Zöld': '#4C986E',
    'Kék': '#477EBD',
    'Rózsaszín': '#AF78A6',
  };
  String? picker;
  bool toolsVisible = false;

  @override
  void didUpdateWidget(covariant _EditorRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.keyboardOnly &&
        (!widget.active || oldWidget.controller != widget.controller)) {
      picker = null;
    }
  }

  void _pick(String? target) {
    setState(() => picker = target);
    if (widget.keyboardOnly) widget.controller.revealCaret?.call();
  }

  void _color(String? value) {
    widget.controller._quill.formatSelection(
      quill.Attribute.clone(
        picker == 'color' ? quill.Attribute.color : quill.Attribute.background,
        value,
      ),
    );
    _pick(null);
  }

  void _paragraphs(quill.Attribute Function(quill.Style) attribute) {
    final controller = widget.controller._quill;
    final selection = controller.selection;
    if (!selection.isValid) return;
    final text = controller.document.toPlainText();
    final start = selection.start.clamp(0, text.length - 1);
    final last = (selection.isCollapsed ? start : selection.end - 1).clamp(
      start,
      text.length - 1,
    );
    final previous = start == 0 ? -1 : text.lastIndexOf('\n', start - 1);
    var newline = text.indexOf('\n', previous + 1);
    final toggled = controller.toggledStyle;
    while (newline >= 0) {
      final style = controller.document.collectStyle(newline, 0);
      controller.formatText(newline, 0, attribute(style));
      controller.toggledStyle = toggled;
      if (newline >= last) break;
      newline = text.indexOf('\n', newline + 1);
    }
  }

  void _indent(bool increase) => _paragraphs((style) {
    final level = (style.attributes['indent']?.value as int?) ?? 0;
    final next = increase
        ? math.min(2147483647, level + 1)
        : math.max(0, level - 1);
    return next == 0
        ? quill.Attribute.clone(quill.Attribute.indent, null)
        : quill.Attribute.getIndentLevel(next);
  });

  void _block(quill.Attribute attribute) => _paragraphs((_) => attribute);

  ({String? value, bool mixed}) _currentColor(String key) {
    final controller = widget.controller._quill;
    final range = controller.selection;
    if (!range.isValid || range.isCollapsed) {
      return (
        value:
            (controller.getSelectionStyle().attributes[key]?.value as String?)
                ?.toUpperCase(),
        mixed: false,
      );
    }
    final values = <String?>{};
    var offset = 0;
    for (final operation in controller.document.toDelta().toList()) {
      final data = operation.data;
      final length = data is String ? data.length : 1;
      final start = math.max(range.start - offset, 0);
      final end = math.min(range.end - offset, length);
      if (start < end &&
          (data is! String ||
              data.substring(start, end).contains(RegExp(r'[^\n]')))) {
        values.add((operation.attributes?[key] as String?)?.toUpperCase());
      }
      offset += length;
      if (offset >= range.end) break;
    }
    return (
      value: values.length == 1 ? values.first : null,
      mixed: values.length > 1,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller._quill;
    final selection = controller.getSelectionStyle().attributes;
    final style = HajnalStyle.of(context);
    final textColor = _currentColor('color');
    final backgroundColor = _currentColor('background');
    Widget button(
      IconData icon,
      String label,
      VoidCallback action, {
      bool active = false,
    }) => IconButton(
      tooltip: label,
      isSelected: active,
      onPressed: action,
      icon: Icon(icon),
    );
    Widget colorButton(
      IconData icon,
      String label,
      String key,
      ({String? value, bool mixed}) state,
    ) {
      final names = _colors.entries.where(
        (entry) => entry.value == state.value,
      );
      final name = state.mixed
          ? 'Vegyes'
          : names.isNotEmpty
          ? names.first.key
          : state.value ?? 'Alapértelmezett';
      final value = state.value;
      final parsed = value != null && value.startsWith('#')
          ? int.tryParse(value.substring(1), radix: 16)
          : null;
      final indicator = state.mixed || parsed == null
          ? style.color('secondary')
          : Color(value!.length == 7 ? parsed | 0xff000000 : parsed);
      return IconButton(
        tooltip: label,
        isSelected: picker == key || (state.value != null && !state.mixed),
        onPressed: () => _pick(picker == key ? null : key),
        icon: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22),
            Semantics(
              key: Key('editor-color-indicator-$key'),
              label: '$label: $name',
              child: Container(
                width: 20,
                height: 3,
                decoration: BoxDecoration(
                  color: indicator,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ),
      );
    }

    void toggle(quill.Attribute attribute) {
      controller.formatSelection(
        selection.containsKey(attribute.key)
            ? quill.Attribute.clone(attribute, null)
            : attribute,
      );
    }

    final tools = SizedBox(
      key: const Key('editor-format-tools'),
      height: widget.keyboardOnly
          ? _EditorRail.rowHeight
          : math.max(
              _EditorRail.rowHeight,
              48 * MediaQuery.textScalerOf(context).scale(1),
            ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          button(
            Icons.format_indent_decrease,
            'Behúzás csökkentése',
            () => _indent(false),
          ),
          button(
            Icons.format_indent_increase,
            'Behúzás növelése',
            () => _indent(true),
          ),
          button(
            Icons.format_list_bulleted,
            'Felsorolás',
            () => _block(
              selection['list']?.value == 'bullet'
                  ? quill.Attribute.clone(quill.Attribute.ul, null)
                  : quill.Attribute.ul,
            ),
            active: selection['list']?.value == 'bullet',
          ),
          button(
            Icons.format_bold,
            'Félkövér',
            () => toggle(quill.Attribute.bold),
            active: selection.containsKey('bold'),
          ),
          button(
            Icons.format_italic,
            'Dőlt',
            () => toggle(quill.Attribute.italic),
            active: selection.containsKey('italic'),
          ),
          button(
            Icons.format_underlined,
            'Aláhúzott',
            () => toggle(quill.Attribute.underline),
            active: selection.containsKey('underline'),
          ),
          colorButton(Icons.text_fields, 'Betűszín', 'color', textColor),
          colorButton(
            Icons.highlight,
            'Kiemelőszín',
            'background',
            backgroundColor,
          ),
          if (!widget.keyboardOnly &&
              (picker == 'color' || picker == 'background'))
            for (final entry in _colors.entries.take(5))
              Semantics(
                selected:
                    !(picker == 'color' ? textColor : backgroundColor).mixed &&
                    (picker == 'color' ? textColor : backgroundColor).value ==
                        entry.value,
                child: TextButton(
                  onPressed: () => _color(entry.value),
                  child: Text(entry.key),
                ),
              ),
          button(
            Icons.format_align_left,
            'Szövegigazítás',
            () => setState(() => picker = picker == 'align' ? null : 'align'),
            active: selection.containsKey('align'),
          ),
          if (picker == 'align') ...[
            button(
              Icons.format_align_left,
              'Balra igazítás',
              () => _block(quill.Attribute.leftAlignment),
              active:
                  selection['align']?.value == 'left' ||
                  !selection.containsKey('align'),
            ),
            button(
              Icons.format_align_center,
              'Középre igazítás',
              () => _block(quill.Attribute.centerAlignment),
              active: selection['align']?.value == 'center',
            ),
            button(
              Icons.format_align_right,
              'Jobbra igazítás',
              () => _block(quill.Attribute.rightAlignment),
              active: selection['align']?.value == 'right',
            ),
            button(
              Icons.format_align_justify,
              'Sorkizárt',
              () => _block(quill.Attribute.justifyAlignment),
              active: selection['align']?.value == 'justify',
            ),
          ],
          button(
            Icons.format_size,
            'Betűméret',
            () => setState(() => picker = picker == 'size' ? null : 'size'),
            active: selection.containsKey('size'),
          ),
          if (picker == 'size')
            for (final entry in const {
              'Kicsi': 'small',
              'Normál': null,
              'Nagy': 'large',
              'Óriási': 'huge',
            }.entries)
              Semantics(
                selected: selection['size']?.value == entry.value,
                child: TextButton(
                  onPressed: () {
                    controller.formatSelection(
                      quill.Attribute.clone(quill.Attribute.size, entry.value),
                    );
                    setState(() => picker = null);
                  },
                  child: Text(entry.key),
                ),
              ),
        ],
      ),
    );
    return Material(
      key: const Key('editor-rail'),
      color: style.color('surface'),
      child: widget.keyboardOnly
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (picker == 'color' || picker == 'background')
                  SizedBox(
                    key: const Key('editor-color-palette'),
                    height: _EditorRail.rowHeight,
                    child: Row(
                      children: [
                        Expanded(
                          child: ListView(
                            key: const Key('editor-color-palette-options'),
                            scrollDirection: Axis.horizontal,
                            children: [
                              for (final entry in _colors.entries)
                                _swatch(
                                  entry,
                                  picker == 'color'
                                      ? textColor
                                      : backgroundColor,
                                  style,
                                ),
                            ],
                          ),
                        ),
                        button(
                          Icons.close,
                          'Színpaletta bezárása',
                          () => _pick(null),
                        ),
                      ],
                    ),
                  ),
                tools,
              ],
            )
          : widget.compact
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (toolsVisible && !controller.readOnly) tools,
                Row(
                  children: [
                    if (widget.leading != null)
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: widget.leading,
                        ),
                      ),
                    if (widget.leading == null) const Spacer(),
                    Semantics(
                      label: 'Formázás',
                      toggled: toolsVisible,
                      child: TextButton(
                        onPressed: controller.readOnly
                            ? null
                            : () {
                                setState(() => toolsVisible = !toolsVisible);
                                widget.controller.revealCaret?.call();
                              },
                        child: const Text('Aa'),
                      ),
                    ),
                  ],
                ),
              ],
            )
          : tools,
    );
  }

  Widget _swatch(
    MapEntry<String, String?> entry,
    ({String? value, bool mixed}) current,
    HajnalStyle style,
  ) {
    final selected = !current.mixed && current.value == entry.value;
    final color = entry.value == null
        ? style.color('surface')
        : Color(int.parse(entry.value!.substring(1), radix: 16) | 0xff000000);
    return Semantics(
      key: Key('editor-color-${entry.key}'),
      label: entry.key,
      button: true,
      selected: selected,
      onTap: () => _color(entry.value),
      excludeSemantics: true,
      child: Tooltip(
        message: entry.key,
        child: InkWell(
          onTap: () => _color(entry.value),
          child: SizedBox(
            width: 48,
            child: Center(
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: style.color(selected ? 'accent' : 'border'),
                    width: selected ? 2 : 1,
                  ),
                ),
                child: selected
                    ? Icon(
                        Icons.check,
                        size: 22,
                        color: color.computeLuminance() > .5
                            ? Colors.black
                            : Colors.white,
                      )
                    : entry.value == null
                    ? Icon(
                        Icons.format_color_reset,
                        color: style.color('primary'),
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HajnalEditorReader extends StatefulWidget {
  const HajnalEditorReader({
    super.key,
    required this.document,
    required this.text,
  });
  final String? document;
  final String text;
  @override
  State<HajnalEditorReader> createState() => _HajnalEditorReaderState();
}

class _HajnalEditorReaderState extends State<HajnalEditorReader> {
  late final HajnalEditorController controller = HajnalEditorController(
    EditorDocument.open(widget.document, widget.text),
    readOnly: true,
  );
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      HajnalEditor(controller: controller, onChanged: (_) {});
}
