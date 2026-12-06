import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import '../../../core/diagnostics/diagnostic_clipboard.dart';
import '../../../core/theme/water_visual.dart';
import '../application/board_diagnostics.dart';

const _background = WaterVisual.diagnosticBackground;
const _text = WaterVisual.diagnosticText;
const _cyan = WaterVisual.diagnosticAccent;

class BoardDiagnosticConsole extends StatefulWidget {
  const BoardDiagnosticConsole({
    super.key,
    required this.session,
    required this.start,
    required this.stop,
    this.openOperation,
  });
  final BoardDiagnostics session;
  final VoidCallback start, stop;
  final int? openOperation;
  @override
  State<BoardDiagnosticConsole> createState() => _BoardDiagnosticConsoleState();
}

class _BoardDiagnosticConsoleState extends State<BoardDiagnosticConsole>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  String _filter = 'all';
  final ScrollController _scroll = ScrollController();
  bool _follow = true;
  Object? _lastShown;
  Future<String>? _reportFuture;
  int? _reportCaptureId;
  bool? _reportWasFrozen;

  void _requestReport() {
    setState(() {
      _reportCaptureId = widget.session.captureId;
      _reportWasFrozen = widget.session.frozen;
      _reportFuture = widget.session.exportReport();
    });
  }

  void _tabChanged() {
    if (_tabs.index == 1 && _reportFuture == null) _requestReport();
  }

  Future<void> _copyReport({bool displayed = false}) async {
    try {
      final current =
          _reportCaptureId == widget.session.captureId &&
          _reportWasFrozen == widget.session.frozen;
      final future = displayed && current
          ? (_reportFuture ?? widget.session.exportReport())
          : widget.session.exportReport();
      await _copy(await future);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A jelentés elkészítése nem sikerült.')),
        );
      }
    }
  }

  void _followTail(List<Map<String, Object?>> rows) {
    final latest = rows.isEmpty ? null : rows.last;
    if (identical(latest, _lastShown)) return;
    _lastShown = latest;
    if (!_follow) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _follow && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    widget.session.panelVisible = true;
    _tabs.addListener(_tabChanged);
    final token = widget.session.captureId;
    widget.session.event('panel', 'route_start', op: widget.openOperation);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.session.event(
        'panel',
        'first_usable_frame',
        op: widget.openOperation,
        captureToken: token,
        data: {'result': 'usable'},
      );
    });
  }

  @override
  void dispose() {
    widget.session.panelVisible = false;
    _tabs.removeListener(_tabChanged);
    _tabs.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _copy(String text) async {
    try {
      await copyDiagnosticText(text);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Másolva.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('A másolás nem sikerült, próbáld újra.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.session,
    builder: (context, _) {
      final s = widget.session;
      if (_reportCaptureId != s.captureId || _reportWasFrozen != s.frozen) {
        _reportFuture = null;
      }
      final rows = s.entries
          .where((e) => _filter == 'all' || e['source'] == _filter)
          .toList();
      final sources = <String>{
        'all',
        for (final e in s.entries) e['source'] as String,
      };
      if (!sources.contains(_filter)) _filter = 'all';
      _followTail(rows);
      return Dialog(
        backgroundColor: _background,
        shape: WaterVisual.miniMapShape,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.sizeOf(context).height * .78,
          ),
          child: DefaultTextStyle(
            style: WaterVisual.diagnosticBodyStyle,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const SizedBox(width: 14),
                    const Icon(Icons.terminal, color: _cyan),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Debug Console',
                        style: WaterVisual.diagnosticTitleStyle,
                      ),
                    ),
                    IconButton(
                      tooltip: 'MARK BUG NOW',
                      onPressed: s.recording ? s.mark : null,
                      icon: const Icon(Icons.flag_outlined),
                      color: _text,
                    ),
                    IconButton(
                      tooltip: 'Bezárás',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                      color: _text,
                    ),
                  ],
                ),
                Flexible(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DropdownButton<String>(
                            value: _filter,
                            dropdownColor: _background,
                            style: WaterVisual.diagnosticDropdownStyle,
                            items: [
                              for (final value in sources)
                                DropdownMenuItem(
                                  value: value,
                                  child: Text(
                                    value == 'all' ? 'Összes esemény' : value,
                                  ),
                                ),
                            ],
                            onChanged: (v) =>
                                setState(() => _filter = v ?? 'all'),
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              OutlinedButton(
                                onPressed: s.recording
                                    ? widget.stop
                                    : widget.start,
                                child: Text(
                                  s.recording
                                      ? 'STOP CAPTURE'
                                      : 'START CAPTURE',
                                ),
                              ),
                              OutlinedButton(
                                onPressed: s.recording ? null : s.clearCapture,
                                child: const Text('CLEAR CAPTURE'),
                              ),
                              Text(
                                'C${s.captureId}  ${s.recording
                                    ? 'REC'
                                    : s.frozen
                                    ? 'FROZEN'
                                    : 'IDLE'}',
                              ),
                              OutlinedButton(
                                onPressed: s.frozen
                                    ? () => _copyReport()
                                    : null,
                                child: const Text('COPY FROZEN CAPTURE'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                TabBar(
                  controller: _tabs,
                  labelColor: _cyan,
                  unselectedLabelColor: _text,
                  indicatorColor: _cyan,
                  tabs: const [
                    Tab(text: 'LOGS'),
                    Tab(text: 'PHYSICAL REPORT'),
                  ],
                ),
                Flexible(
                  flex: 2,
                  child: SizedBox(
                    height: 340,
                    child: TabBarView(
                      controller: _tabs,
                      children: [
                        Column(
                          children: [
                            Expanded(
                              child:
                                  NotificationListener<UserScrollNotification>(
                                    onNotification: (notification) {
                                      if (notification.direction !=
                                              ScrollDirection.idle &&
                                          _scroll.hasClients) {
                                        _follow =
                                            _scroll.position.pixels >=
                                            _scroll.position.maxScrollExtent -
                                                16;
                                      }
                                      return false;
                                    },
                                    child: ListView.builder(
                                      controller: _scroll,
                                      key: const PageStorageKey('board-log'),
                                      itemCount: rows.length,
                                      itemBuilder: (context, index) => Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 3,
                                        ),
                                        child: SelectableText(
                                          jsonEncode(rows[index]),
                                          style: WaterVisual.diagnosticLogStyle,
                                        ),
                                      ),
                                    ),
                                  ),
                            ),
                            Wrap(
                              children: [
                                TextButton(
                                  onPressed: () =>
                                      _copy(rows.map(jsonEncode).join('\n')),
                                  child: const Text('Másolás'),
                                ),
                                TextButton(
                                  onPressed: s.clearLive,
                                  child: const Text('Napló törlése'),
                                ),
                                Text('${rows.length} esemény'),
                              ],
                            ),
                          ],
                        ),
                        Column(
                          children: [
                            Expanded(
                              child: _reportFuture == null
                                  ? const Center(child: Text('Jelentés kérése'))
                                  : FutureBuilder<String>(
                                      future: _reportFuture,
                                      builder: (context, snapshot) {
                                        if (snapshot.hasError) {
                                          return const Center(
                                            child: Text(
                                              'A jelentés nem készíthető el.',
                                            ),
                                          );
                                        }
                                        if (!snapshot.hasData) {
                                          return const Center(
                                            child: CircularProgressIndicator(),
                                          );
                                        }
                                        final text = snapshot.data!;
                                        const chunk = 4096;
                                        return ListView.builder(
                                          key: const ValueKey(
                                            'board-report-preview',
                                          ),
                                          padding: const EdgeInsets.all(14),
                                          itemCount:
                                              (text.length + chunk - 1) ~/
                                              chunk,
                                          itemBuilder: (context, index) =>
                                              SelectableText(
                                                text.substring(
                                                  index * chunk,
                                                  ((index + 1) * chunk).clamp(
                                                    0,
                                                    text.length,
                                                  ),
                                                ),
                                                style: WaterVisual
                                                    .diagnosticLogStyle,
                                              ),
                                        );
                                      },
                                    ),
                            ),
                            Wrap(
                              children: [
                                TextButton(
                                  onPressed: _requestReport,
                                  child: const Text('Frissítés'),
                                ),
                                TextButton(
                                  onPressed: () => _copyReport(displayed: true),
                                  child: const Text('Jelentés másolása'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    '${s.dropped} eldobott esemény · a fizikai kijelzés ideje ismeretlen',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
