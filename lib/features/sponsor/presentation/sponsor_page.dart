import '../../onboarding/application/date_picker.dart';
import '../application/time_picker.dart';
import 'package:flutter/material.dart';
import '../../../core/artwork/artwork_catalog.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/sponsor_visual.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../application/contact_picker.dart';
import '../application/sponsor_controller.dart';
import 'sponsor_appointments.dart';
import 'sponsor_backups.dart';
import 'sponsor_details.dart';
import 'sponsor_work.dart';
import 'sponsor_shared.dart';

class SponsorPage extends StatelessWidget {
  const SponsorPage({
    super.key,
    required this.controller,
    required this.picker,
    this.datePicker,
    this.timePicker,
  });
  final SponsorController controller;
  final ContactPicker picker;
  final DatePicker? datePicker;
  final TimePicker? timePicker;
  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final style = HajnalStyle.of(context);
      final profile = controller.profile;
      return SponsorHeroScaffold(
        title: 'Szponzor',
        fill: true,
        child: Column(
          children: [
            Container(
              decoration: style.card(CardRole.large),
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  SponsorProfileRow(
                    controller: controller,
                    onTap: () => _open(
                      context,
                      SponsorDetailsPage(
                        controller: controller,
                        picker: picker,
                        datePicker: datePicker,
                        timePicker: timePicker,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SponsorQuickAction(
                          icon: Icons.call_outlined,
                          label: 'Hívás',
                          onTap: () => sponsorContactAction(
                            context,
                            controller.call(profile?.phone ?? ''),
                          ),
                        ),
                      ),
                      Expanded(
                        child: SponsorQuickAction(
                          icon: Icons.chat_bubble_outline,
                          label: 'Üzenet',
                          onTap: () => sponsorContactAction(
                            context,
                            controller.sms(profile?.phone ?? ''),
                          ),
                        ),
                      ),
                      Expanded(
                        child: SponsorQuickAction(
                          icon: Icons.calendar_today_outlined,
                          label: 'Legközelebb',
                          onTap: () => _open(
                            context,
                            SponsorAppointmentsPage(
                              controller: controller,
                              timePicker: timePicker,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: Container(
                decoration: style.card(CardRole.large),
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.people_outline),
                      title: const Text('Tartalék kapcsolattartók'),
                      subtitle: const Text(
                        'Akiket szükség esetén gyorsan elérhetsz.',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _open(
                        context,
                        SponsorBackupsPage(
                          controller: controller,
                          picker: picker,
                        ),
                      ),
                    ),
                    if (controller.backups.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Még nincs tartalék kapcsolattartód.'),
                            TextButton(
                              onPressed: () => _open(
                                context,
                                SponsorBackupsPage(
                                  controller: controller,
                                  picker: picker,
                                ),
                              ),
                              child: const Text('Kapcsolattartó hozzáadása'),
                            ),
                          ],
                        ),
                      ),
                    for (final backup in controller.backups.take(2))
                      ListTile(
                        leading: const Icon(Icons.person_outline),
                        title: Text(backup.name),
                        subtitle: Text(backup.phone),
                        onTap: () => _open(
                          context,
                          SponsorBackupsPage(
                            controller: controller,
                            picker: picker,
                          ),
                        ),
                        trailing: Wrap(
                          children: [
                            IconButton(
                              tooltip: 'Hívás',
                              onPressed: () => sponsorContactAction(
                                context,
                                controller.call(backup.phone),
                              ),
                              icon: const Icon(Icons.call_outlined),
                            ),
                            IconButton(
                              tooltip: 'Üzenet',
                              onPressed: () => sponsorContactAction(
                                context,
                                controller.sms(backup.phone),
                              ),
                              icon: const Icon(Icons.chat_bubble_outline),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: SponsorVisual.card(style),
                onTap: () => _open(
                  context,
                  SponsorWorkPage(
                    controller: controller,
                    picker: picker,
                    datePicker: datePicker,
                    timePicker: timePicker,
                  ),
                ),
                child: Container(
                  height: 112,
                  decoration: style.card(CardRole.large),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        sponsorWorkArtwork,
                        fit: BoxFit.cover,
                        alignment: Alignment.bottomRight,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            CircleAvatar(child: Icon(Icons.spa_outlined)),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Közös munkánk',
                                    style: SponsorVisual.heading(style),
                                  ),
                                  Text('Beszélgetésekből felismerések.'),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
