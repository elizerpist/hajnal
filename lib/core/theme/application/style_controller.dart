import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../lifecycle/operation_tracker.dart';

import '../domain/style_definitions.dart';
import 'save_style.dart';
import 'style_store.dart';

class StyleOwner extends ChangeNotifier {
  StyleOwner(this._store);
  final StyleStore _store;
  final _operations = OperationTracker();
  StyleSnapshot _current = StyleSnapshot(StyleDefinitions.defaults(), 0);
  StyleSnapshot get current => _current;

  Future<void> load() => _operations.run(() async {
    _current = await _store.load();
    if (!_operations.closed) notifyListeners();
  });

  Future<void> save(StyleDefinitions draft, int revision) =>
      _operations.run(() async {
        final result = await SaveStyle(_store)(draft, revision);
        _current = result;
        if (!_operations.closed) notifyListeners();
      });

  Future<void> close() => _operations.close();

  @override
  void dispose() {
    unawaited(close());
    super.dispose();
  }
}

class StyleEditorController extends ChangeNotifier {
  StyleEditorController(this._owner)
    : _draft = _owner.current.definitions,
      revision = _owner.current.revision,
      _original = _owner.current.definitions.encode();
  final StyleOwner _owner;
  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  final int revision;
  final String _original;
  StyleDefinitions _draft;
  StyleDefinitions get draft => _draft;
  bool _saving = false;
  bool get saving => _saving;
  Object? _error;
  Object? get error => _error;
  bool get dirty => draft.encode() != _original;

  void setText(TextRole role, String key, Object value) {
    _draft = draft.copyWith(
      texts: {...draft.texts, role: draft.texts[role]!.change(key, value)},
      buttons: role == TextRole.button && key == 'color'
          ? {
              for (final entry in draft.buttons.entries)
                entry.key: entry.value.change('foreground', value),
            }
          : draft.buttons,
    );
    notifyListeners();
  }

  void setCard(CardRole role, String key, Object value) {
    _draft = draft.copyWith(
      cards: {...draft.cards, role: draft.cards[role]!.change(key, value)},
    );
    notifyListeners();
  }

  void setButton(ButtonRole role, String key, Object value) {
    _draft = draft.copyWith(
      buttons: {
        ...draft.buttons,
        role: draft.buttons[role]!.change(key, value),
      },
    );
    notifyListeners();
  }

  void setPalette(String key, int value) {
    _draft = draft.copyWith(palette: {...draft.palette, key: value});
    notifyListeners();
  }

  void setSpacing(String key, double value) {
    final candidate = draft.copyWith(spacing: {...draft.spacing, key: value});
    _draft = StyleDefinitions.decode(candidate.encode());
    notifyListeners();
  }

  void resetText(TextRole role) {
    final defaults = StyleDefinitions.defaults();
    _draft = draft.copyWith(
      texts: {...draft.texts, role: defaults.texts[role]!},
      buttons: role == TextRole.button
          ? {
              for (final entry in draft.buttons.entries)
                entry.key: entry.value.change(
                  'foreground',
                  defaults.buttons[entry.key]!.foreground,
                ),
            }
          : draft.buttons,
    );
    notifyListeners();
  }

  void resetCard(CardRole role) {
    _draft = draft.copyWith(
      cards: {...draft.cards, role: StyleDefinitions.defaults().cards[role]!},
    );
    notifyListeners();
  }

  void resetButton(ButtonRole role) {
    _draft = draft.copyWith(
      buttons: {
        ...draft.buttons,
        role: StyleDefinitions.defaults().buttons[role]!,
      },
    );
    notifyListeners();
  }

  void resetAll() {
    _draft = StyleDefinitions.defaults();
    notifyListeners();
  }

  void resetPalette() {
    _draft = draft.copyWith(palette: StyleDefinitions.defaults().palette);
    notifyListeners();
  }

  void resetPaletteColor(String role) {
    _draft = draft.copyWith(
      palette: {
        ...draft.palette,
        role: StyleDefinitions.defaults().palette[role]!,
      },
    );
    notifyListeners();
  }

  void resetSpacing() {
    _draft = draft.copyWith(spacing: StyleDefinitions.defaults().spacing);
    notifyListeners();
  }

  Future<bool> apply() async {
    if (saving) return false;
    _saving = true;
    _error = null;
    notifyListeners();
    try {
      await _owner.save(draft, revision);
      return true;
    } catch (e) {
      _error = e;
      return false;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }
}
