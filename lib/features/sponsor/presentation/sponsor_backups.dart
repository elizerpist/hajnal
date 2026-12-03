import 'package:flutter/material.dart';

import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../application/contact_actions.dart';
import '../application/contact_picker.dart';
import '../application/sponsor_controller.dart';
import '../application/sponsor_store.dart';

class SponsorBackupsPage extends StatefulWidget {
  const SponsorBackupsPage({
    super.key,
    required this.controller,
    required this.picker,
  });
  final SponsorController controller;
  final ContactPicker picker;

  @override
  State<SponsorBackupsPage> createState() => _SponsorBackupsPageState();
}

class _SponsorBackupsPageState extends State<SponsorBackupsPage> {
  int? _expanded;
  bool _adding = false;

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tartalék kapcsolattartók'),
        centerTitle: true,
      ),
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
          children: [
            Text(
              'Akiket szükség esetén gyorsan elérhetsz.',
              style: style.text(TextRole.helper),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => setState(() {
                _adding = true;
                _expanded = null;
              }),
              icon: const Icon(Icons.add_circle),
              label: const Text('Új kapcsolattartó'),
            ),
            const SizedBox(height: 14),
            if (_adding)
              _BackupEditor(
                key: const ValueKey('new-backup'),
                controller: widget.controller,
                picker: widget.picker,
                onDone: () => setState(() => _adding = false),
              ),
            if (widget.controller.backups.isEmpty && !_adding)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: style.card(CardRole.content),
                child: Text(
                  'Még nincs tartalék kapcsolattartód. Adj hozzá valakit, akit szükség esetén felhívhatsz.',
                  textAlign: TextAlign.center,
                  style: style.text(TextRole.helper),
                ),
              ),
            for (final backup in widget.controller.backups) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 11),
                decoration: style.card(CardRole.content),
                child: Column(
                  children: [
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: style.color('selected'),
                        child: Icon(
                          Icons.person_outline,
                          color: style.color('accent'),
                        ),
                      ),
                      title: Text(
                        backup.name,
                        style: style.text(TextRole.cardTitle),
                      ),
                      subtitle: Text(
                        backup.phone.isEmpty
                            ? 'Elérhetőség nincs megadva'
                            : backup.phone,
                        style: style.text(TextRole.helper),
                      ),
                      trailing: Icon(
                        _expanded == backup.id
                            ? Icons.expand_less
                            : Icons.chevron_right,
                      ),
                      onTap: () => setState(() {
                        _adding = false;
                        _expanded = _expanded == backup.id ? null : backup.id;
                      }),
                    ),
                    if (_expanded == backup.id)
                      _BackupEditor(
                        key: ValueKey(backup.id),
                        controller: widget.controller,
                        picker: widget.picker,
                        backup: backup,
                        onDone: () => setState(() => _expanded = null),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BackupEditor extends StatefulWidget {
  const _BackupEditor({
    super.key,
    required this.controller,
    required this.picker,
    required this.onDone,
    this.backup,
  });
  final SponsorController controller;
  final ContactPicker picker;
  final SponsorBackup? backup;
  final VoidCallback onDone;
  @override
  State<_BackupEditor> createState() => _BackupEditorState();
}

class _BackupEditorState extends State<_BackupEditor> {
  late final _name = TextEditingController(text: widget.backup?.name ?? '');
  late final _phone = TextEditingController(text: widget.backup?.phone ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _pick() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final contact = await widget.picker.pick();
      if (!mounted || widget.controller.closed || contact == null) return;
      _name.text = contact.name;
      _phone.text = contact.phone;
    } catch (_) {
      if (mounted && !widget.controller.closed) {
        _message(
          'A névjegyválasztó nem érhető el. Az adatokat kézzel is megadhatod.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    if (_name.text.trim().isEmpty) {
      _message('Add meg a kapcsolattartó nevét.');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.controller.saveBackup(
        id: widget.backup?.id,
        name: _name.text,
        phone: _phone.text,
      );
      if (mounted) widget.onDone();
    } catch (_) {
      if (mounted) _message('A kapcsolattartót nem sikerült menteni.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Törlöd a kapcsolattartót?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Mégse'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Törlés'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.controller.deleteBackup(widget.backup!.id);
      if (mounted) widget.onDone();
    } catch (_) {
      if (mounted) _message('A kapcsolattartót nem sikerült törölni.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _contact(bool sms) async {
    final result = sms
        ? await widget.controller.sms(_phone.text)
        : await widget.controller.call(_phone.text);
    if (!mounted || result == ContactActionResult.opened) return;
    _message(
      result == ContactActionResult.missingNumber
          ? 'A telefonszám nincs megadva.'
          : sms
          ? 'Az üzenetküldő nem nyitható meg.'
          : 'A tárcsázó nem nyitható meg.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 2, 15, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('backup-name'),
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Név',
              hintText: 'Kapcsolattartó neve',
            ),
          ),
          const SizedBox(height: 13),
          TextField(
            key: const Key('backup-phone'),
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Elérhetőség',
              hintText: 'Telefonszám',
            ),
          ),
          TextButton.icon(
            onPressed: _busy ? null : _pick,
            icon: Icon(Icons.person_outline, color: style.color('accent')),
            label: const Text('Névjegyből hozzáadás / frissítés'),
          ),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: _busy ? null : _save,
                child: const Text('Mentés'),
              ),
              TextButton(
                onPressed: _busy ? null : widget.onDone,
                child: const Text('Mégse'),
              ),
              if (widget.backup != null) ...[
                IconButton(
                  tooltip: 'Hívás',
                  onPressed: _busy ? null : () => _contact(false),
                  icon: const Icon(Icons.phone_outlined),
                ),
                IconButton(
                  tooltip: 'Üzenet',
                  onPressed: _busy ? null : () => _contact(true),
                  icon: const Icon(Icons.message_outlined),
                ),
                IconButton(
                  tooltip: 'Törlés',
                  onPressed: _busy ? null : _delete,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
