import 'package:flutter/material.dart';

import '../../theme/domain/style_roles.dart';
import '../../theme/hajnal_components.dart';
import '../../theme/hajnal_theme.dart';
import '../application/calendar_navigation.dart';
import 'calendar_gesture_surface.dart';

enum _Panel { days, years, months }

/// Shared navigation and the onboarding calendar's original inline chooser.
class CalendarMonthNavigator extends StatefulWidget {
  const CalendarMonthNavigator({
    super.key,
    required this.month,
    required this.firstDate,
    required this.lastDate,
    required this.onMonthChanged,
    required this.child,
    this.keyPrefix = 'calendar',
    this.omitUnavailableMonths = false,
    this.onToday,
  });

  final DateTime month, firstDate, lastDate;
  final ValueChanged<DateTime> onMonthChanged;
  final Widget child;
  final String keyPrefix;
  final bool omitUnavailableMonths;
  final VoidCallback? onToday;

  @override
  State<CalendarMonthNavigator> createState() => _CalendarMonthNavigatorState();
}

class _CalendarMonthNavigatorState extends State<CalendarMonthNavigator> {
  final _years = ScrollController();
  _Panel _panel = _Panel.days;

  CalendarNavigation get _navigation => CalendarNavigation(
    firstDate: widget.firstDate,
    lastDate: widget.lastDate,
  );

  @override
  void dispose() {
    _years.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant CalendarMonthNavigator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.month != widget.month) _panel = _Panel.days;
  }

  int _panelColumns(double width) {
    final painter = TextPainter(
      text: TextSpan(
        text: 'szeptember',
        style: Theme.of(context).textTheme.labelLarge,
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final required = painter.width + 8;
    painter.dispose();
    return width / 3 >= required &&
            width / 3 >= HajnalStyle.of(context).spacing('touch')
        ? 3
        : 2;
  }

  double _panelTileHeight(int columns) {
    final style = HajnalStyle.of(context);
    final text = style.definitions.texts[TextRole.button]!;
    final needed =
        MediaQuery.textScalerOf(context).scale(text.size) *
            text.lineHeight *
            (columns == 2 ? 2 : 1) +
        style.spacing('titleGap') * 2;
    return needed < style.spacing('touch') ? style.spacing('touch') : needed;
  }

  void _showMonth(DateTime month) {
    final next = _navigation.clampMonth(month);
    if (next != widget.month) widget.onMonthChanged(next);
  }

  void _showPanel(_Panel next) {
    setState(() => _panel = _panel == next ? _Panel.days : next);
    if (_panel == _Panel.years) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_years.hasClients) return;
        final box = context.findRenderObject() as RenderBox;
        final columns = _panelColumns(box.size.width);
        final offset =
            ((widget.month.year - widget.firstDate.year) ~/ columns - 2) *
            _panelTileHeight(columns);
        _years.jumpTo(offset.clamp(0, _years.position.maxScrollExtent));
      });
    }
  }

  String _monthName(MaterialLocalizations local, int month) =>
      local.formatMonthYear(DateTime(2000, month)).replaceAll('2000. ', '');

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final local = MaterialLocalizations.of(context);
    final navigation = _navigation;
    final panel = _panel == _Panel.days ? widget.child : _selectionPanel(local);
    final content = Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Előző hónap',
              onPressed: widget.month == navigation.firstMonth
                  ? null
                  : () => _showMonth(
                      navigation.move(widget.month, CalendarMove.previousMonth),
                    ),
              icon: const Icon(Icons.chevron_left),
            ),
            Flexible(
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton(
                    key: Key('${widget.keyPrefix}-year'),
                    onPressed: () => _showPanel(_Panel.years),
                    child: Text(
                      '${widget.month.year}.',
                      style: style.text(TextRole.cardTitle),
                    ),
                  ),
                  TextButton(
                    key: Key('${widget.keyPrefix}-month'),
                    onPressed: () => _showPanel(_Panel.months),
                    child: Text(
                      _monthName(local, widget.month.month),
                      style: style.text(TextRole.cardTitle),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Következő hónap',
              onPressed: widget.month == navigation.lastMonth
                  ? null
                  : () => _showMonth(
                      navigation.move(widget.month, CalendarMove.nextMonth),
                    ),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        if (MediaQuery.disableAnimationsOf(context))
          panel
        else
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.topCenter,
            child: panel,
          ),
        if (widget.onToday != null)
          Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: 96,
              child: HajnalAction(
                label: 'Ma',
                role: ButtonRole.compact,
                onPressed: () {
                  setState(() => _panel = _Panel.days);
                  widget.onToday!();
                },
              ),
            ),
          ),
      ],
    );
    return CalendarGestureSurface(
      key: Key('${widget.keyPrefix}-gesture-surface'),
      enabled: _panel == _Panel.days,
      onMove: (move) => _showMonth(navigation.move(widget.month, move)),
      // Keep AnimatedSize mounted while the picker owns its scroll gestures.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: _panel == _Panel.days ? null : (_) {},
        child: content,
      ),
    );
  }

  Widget _selectionPanel(MaterialLocalizations local) {
    final years = _panel == _Panel.years;
    final navigation = _navigation;
    final firstMonth =
        widget.omitUnavailableMonths &&
            widget.month.year == navigation.firstMonth.year
        ? navigation.firstMonth.month
        : 1;
    final lastMonth =
        widget.omitUnavailableMonths &&
            widget.month.year == navigation.lastMonth.year
        ? navigation.lastMonth.month
        : 12;
    return SizedBox(
      key: Key('${widget.keyPrefix}-selection-panel'),
      height: 208,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = _panelColumns(constraints.maxWidth);
          return GridView.builder(
            key: ValueKey(_panel),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisExtent: _panelTileHeight(columns),
            ),
            controller: years ? _years : null,
            primary: false,
            itemCount: years
                ? widget.lastDate.year - widget.firstDate.year + 1
                : lastMonth - firstMonth + 1,
            itemBuilder: (context, index) {
              final value = years
                  ? widget.firstDate.year + index
                  : index + firstMonth;
              final candidate = DateTime(
                years ? value : widget.month.year,
                years ? widget.month.month : value,
              );
              final enabled =
                  years ||
                  (!candidate.isBefore(navigation.firstMonth) &&
                      !candidate.isAfter(navigation.lastMonth));
              return TextButton(
                onPressed: !enabled
                    ? null
                    : () {
                        setState(() => _panel = _Panel.days);
                        _showMonth(candidate);
                      },
                child: Text(
                  years ? '$value.' : _monthName(local, value),
                  textAlign: TextAlign.center,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
