import '../../theme/presentation/hajnal_system_surface.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../application/writing_focus_preferences.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/reflection_visual.dart';
import 'hajnal_editor.dart';

class WritingPrimaryAction extends StatelessWidget {
  const WritingPrimaryAction({
    super.key,
    required this.label,
    required this.onPressed,
  });
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: ReflectionVisual.primaryButton(style),
        child: FilledButton(
          style: style
              .button(ButtonRole.primary)
              .copyWith(
                backgroundColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
              ),
          onPressed: onPressed,
          child: Text(label, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

class WritingFocusModeButton extends StatelessWidget {
  const WritingFocusModeButton({
    super.key,
    required this.mode,
    required this.onPressed,
  });
  final WritingFocusMode mode;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    return IconButton(
      tooltip: 'Fókusznézet: ${mode.label} (${mode.index + 1}/3)',
      onPressed: onPressed,
      icon: Badge(
        backgroundColor: style.color('selected'),
        textColor: style.color('accent'),
        label: Text('${mode.index + 1}'),
        child: const Icon(Icons.view_compact_alt_outlined),
      ),
    );
  }
}

class WritingFocusReveal extends StatelessWidget {
  const WritingFocusReveal({
    super.key,
    required this.progress,
    required this.child,
  });
  final double progress;
  final Widget child;
  @override
  Widget build(BuildContext context) => ClipRect(
    child: Align(
      alignment: Alignment.topCenter,
      heightFactor: 1 - progress,
      child: Visibility(
        visible: progress < 1,
        maintainState: true,
        child: IgnorePointer(
          ignoring: progress > 0,
          child: ExcludeSemantics(excluding: progress > 0, child: child),
        ),
      ),
    ),
  );
}

class FullPageWritingShell extends StatefulWidget {
  const FullPageWritingShell({
    super.key,
    required this.editor,
    required this.railEnabled,
    required this.writingActive,
    required this.focusMode,
    required this.headerKey,
    required this.header,
    required this.bodyBuilder,
    required this.actions,
    required this.scrollController,
    this.artwork,
    this.backdrop,
    this.error,
    this.wrapScroll,
    this.onTransition,
  });
  final HajnalEditorController editor;
  final bool railEnabled, writingActive;
  final WritingFocusMode focusMode;
  final GlobalKey headerKey;
  final Widget header, actions;
  final Widget? artwork, backdrop;
  final Object? error;
  final ScrollController scrollController;
  final Widget Function(BuildContext, bool, double) bodyBuilder;
  final Widget Function(Widget)? wrapScroll;
  final void Function(HajnalImeTransition, double)? onTransition;
  @override
  State<FullPageWritingShell> createState() => _FullPageWritingShellState();
}

class _FullPageWritingShellState extends State<FullPageWritingShell> {
  ScrollController get _outerScroll => widget.scrollController;
  double _normalScrollOffset = 0;
  bool _imeWasVisible = false;
  bool _writingImeSession = false;
  double _headerHeight = 100;
  final _headerMotion = HajnalImeHeaderMotion();
  Widget _focusReveal({required double progress, required Widget child}) =>
      WritingFocusReveal(progress: progress, child: child);
  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    return HajnalSystemSurface(
      child: Scaffold(
        backgroundColor: style.color('background'),
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (widget.backdrop != null) widget.backdrop!,
            SafeArea(
              bottom: false,
              child: HajnalEditorHost(
                controller: widget.editor,
                keyboardOnlyRail: true,
                railEnabled: widget.railEnabled,
                child: Builder(
                  builder: (context) {
                    final transition = HajnalImeVisibility.transitionOf(
                      context,
                    );
                    if (!transition.active) {
                      _writingImeSession = false;
                    } else if (widget.writingActive) {
                      _writingImeSession = true;
                    }
                    final focus =
                        _writingImeSession && HajnalImeVisibility.of(context);
                    if (focus != _imeWasVisible) {
                      _imeWasVisible = focus;
                      if (focus && _outerScroll.hasClients) {
                        _normalScrollOffset = _outerScroll.offset;
                      } else if (!focus) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted &&
                              !_imeWasVisible &&
                              _outerScroll.hasClients) {
                            _outerScroll.jumpTo(
                              _normalScrollOffset.clamp(
                                0,
                                _outerScroll.position.maxScrollExtent,
                              ),
                            );
                          }
                        });
                      }
                    }
                    final headerBox = widget.headerKey.currentContext
                        ?.findRenderObject();
                    if (!transition.active &&
                        headerBox is RenderBox &&
                        headerBox.hasSize &&
                        headerBox.size.height > 0) {
                      _headerHeight = headerBox.size.height;
                    }
                    final headerHeight = _headerHeight;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      final box = widget.headerKey.currentContext
                          ?.findRenderObject();
                      if (!transition.active &&
                          box is RenderBox &&
                          box.hasSize &&
                          box.size.height > 0 &&
                          box.size.height != _headerHeight) {
                        setState(() => _headerHeight = box.size.height);
                      }
                    });
                    // Freeze layout anchors until this keyboard motion has ended.
                    final imeProgress = _headerMotion.sample(
                      transition,
                      headerHeight,
                    );
                    final headerTravel =
                        !_writingImeSession ||
                            widget.focusMode == WritingFocusMode.fixedHeader
                        ? 0.0
                        : headerHeight * imeProgress;
                    widget.onTransition?.call(transition, imeProgress);

                    final scroll = CustomScrollView(
                      key: const Key('reflection-outer-scroll'),
                      controller: _outerScroll,
                      primary: false,
                      slivers: [
                        SliverToBoxAdapter(
                          child: ClipRect(
                            key: const Key('reflection-header-motion'),
                            child: SizedBox(
                              height: headerHeight - headerTravel,
                              child: OverflowBox(
                                alignment: Alignment.topCenter,
                                minHeight: 0,
                                maxHeight: double.infinity,
                                child: Transform.translate(
                                  offset: Offset(0, -headerTravel),
                                  child: IgnorePointer(
                                    ignoring: headerTravel > 0,
                                    child: ExcludeSemantics(
                                      excluding: headerTravel > 0,
                                      child: widget.header,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SliverLayoutBuilder(
                          builder: (context, constraints) {
                            final minimum =
                                440 *
                                MediaQuery.textScalerOf(context).scale(1) *
                                (1 - imeProgress);
                            final height = math.max(
                              minimum,
                              constraints.viewportMainAxisExtent -
                                  constraints.precedingScrollExtent,
                            );
                            return SliverToBoxAdapter(
                              child: SizedBox(
                                height: height,
                                child: Stack(
                                  children: [
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      height: math.min(
                                        height * .6,
                                        MediaQuery.sizeOf(context).width *
                                            312 /
                                            412,
                                      ),
                                      child: Opacity(
                                        opacity: 1 - .75 * imeProgress,
                                        child: RepaintBoundary(
                                          child:
                                              widget.artwork ??
                                              const SizedBox.shrink(),
                                        ),
                                      ),
                                    ),
                                    Column(
                                      children: [
                                        if (widget.error != null)
                                          Text(
                                            'A mentés nem sikerült. Próbáld újra.',
                                            style: style.text(TextRole.helper),
                                          ),
                                        Expanded(
                                          child: widget.bodyBuilder(
                                            context,
                                            focus,
                                            imeProgress,
                                          ),
                                        ),
                                        _focusReveal(
                                          progress: imeProgress,
                                          child: Visibility(
                                            visible: !transition.active,
                                            maintainState: true,
                                            maintainSize: true,
                                            maintainAnimation: true,
                                            child: widget.actions,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    );
                    return widget.wrapScroll?.call(scroll) ?? scroll;
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
