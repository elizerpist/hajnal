import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import '../application/board_diagnostics.dart';

const _background = Color(0xff1e1e2e);
const _text = Color(0xffcdd6f4);
const _cyan = Color(0xff06b6d4);

class BoardDiagnosticConsole extends StatefulWidget {
  const BoardDiagnosticConsole({
    super.key,
    required this.session,
    required this.start,
    required this.stop,
  });
  final BoardDiagnostics session;
  final VoidCallback start, stop;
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
  }

  @override
  void dispose() {
    widget.session.panelVisible = false;
    _tabs.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _copy(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.sizeOf(context).height * .78,
          ),
          child: DefaultTextStyle(
            style: const TextStyle(color: _text, fontSize: 13),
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
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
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
                            style: const TextStyle(color: _text),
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
                                    ? () => _copy(s.report)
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
                                          style: const TextStyle(
                                            color: _text,
                                            fontFamily: 'monospace',
                                            fontSize: 11,
                                          ),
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
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(14),
                                child: SelectableText(
                                  s.report,
                                  style: const TextStyle(
                                    color: _text,
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ),
                            Wrap(
                              children: [
                                TextButton(
                                  onPressed: () => setState(() {}),
                                  child: const Text('Frissítés'),
                                ),
                                TextButton(
                                  onPressed: () => _copy(s.report),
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
