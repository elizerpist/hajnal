#!/usr/bin/env python3
"""Require a review of the exact screenshots attached to the source commit."""
import hashlib
import json
from pathlib import Path
import struct
import sys


SCREENSHOTS = ('practice-manager.png', 'practice-editor.png', 'calendar-density160.png', 'calendar-density240.png', 'calendar-years.png', 'calendar-months.png', 'calendar-today-outline.png', 'style-editor.png', 'style-preview-card.png', 'style-onboarding.png', 'style-lock.png', 'launcher-mask-circle.png', 'launcher-mask-rounded.png', 'boarding-welcome-1.png', 'boarding-welcome-2.png', 'boarding-welcome-3.png', 'boarding-date.png', 'boarding-motivation.png', 'boarding-modules.png', 'boarding-sponsor.png', 'boarding-sponsor-expanded.png', 'html-closed.png', 'html-open.png', 'onboarding.png',
               'dashboard-closed.png', 'dashboard-open.png', 'picker-open.png',
               'picker-water-upgrade-preview.png', 'picker-water-upgrade-placed.png',
               'picker-water-upgrade-reset.png', 'picker-water-upgrade-cinema.png',
               'picker-water-upgrade-reward.png', 'picker-water-upgrade-reward-reopen.png',
               'picker-water-upgrade-v7-frontier.png',
               'picker-water-upgrade-v7-leghajokikoto.png',
               'picker-water-upgrade-v7-viharkertesz.png',
               'picker-water-upgrade-v7-castle-cards.png',
               'picker-water-upgrade-v7-castle-tukor.png',
               'picker-water-upgrade-v7-castle-hajnal.png',
               'picker-water-upgrade-v7-castle-bastya.png',
               'picker-water-upgrade-v7-lookout-photo.png',
               'picker-water-upgrade-v7-weaver-picker.png',
               'picker-water-upgrade-v7-weaver-2d.png',
               'picker-water-upgrade-v7-weaver-3d.png',
               'picker-water-upgrade-v5-compact.png',
               'picker-water-upgrade-v5-fullscreen-2d.png',
               'picker-water-upgrade-v5-fullscreen-3d.png',
               'picker-water-upgrade-v5-reward-titleless.png',
               'picker-water-upgrade-v5-cards-hidden.png',
               'picker-water-upgrade-v5-cards-hidden-relaunch.png',
               'picker-water-upgrade-v5-cards-restored.png',
               'picker-water-upgrade-v5-cards-shown-relaunch.png',
               'picker-water-upgrade-v5-load-Basic-before.png',
               'picker-water-upgrade-v5-load-Basic-after.png',
               'picker-water-upgrade-v5-load-Extended-before.png',
               'picker-water-upgrade-v5-load-Extended-after.png',
               'picker-water-upgrade-v3-1x1-2D-locked.png', 'picker-water-upgrade-v3-1x1-2D-reached.png', 'picker-water-upgrade-v3-1x1-3D-locked.png', 'picker-water-upgrade-v3-1x1-3D-reached.png', 'picker-water-upgrade-v3-2x2-2D-locked.png', 'picker-water-upgrade-v3-2x2-2D-reached.png', 'picker-water-upgrade-v3-2x2-3D-locked.png', 'picker-water-upgrade-v3-2x2-3D-reached.png',
               'picker-water-upgrade-v4-1x1-Basic-2D-locked.png',
               'picker-water-upgrade-v4-1x1-Basic-2D-reached.png',
               'picker-water-upgrade-v4-1x1-Basic-3D-locked.png',
               'picker-water-upgrade-v4-1x1-Basic-3D-reached.png',
               'picker-water-upgrade-v4-1x1-Extended-2D-locked.png',
               'picker-water-upgrade-v4-1x1-Extended-2D-reached.png',
               'picker-water-upgrade-v4-1x1-Extended-3D-locked.png',
               'picker-water-upgrade-v4-1x1-Extended-3D-reached.png',
               'picker-water-upgrade-v4-2x2-Basic-2D-locked.png',
               'picker-water-upgrade-v4-2x2-Basic-2D-reached.png',
               'picker-water-upgrade-v4-2x2-Basic-3D-locked.png',
               'picker-water-upgrade-v4-2x2-Basic-3D-reached.png',
               'picker-water-upgrade-v4-2x2-Extended-2D-locked.png',
               'picker-water-upgrade-v4-2x2-Extended-2D-reached.png',
               'picker-water-upgrade-v4-2x2-Extended-3D-locked.png',
               'picker-water-upgrade-v4-2x2-Extended-3D-reached.png',
               'picker-night.png', 'picker-before-upgrade.png', 'picker-after-upgrade.png',
               'lock-settings.png', 'lock-pin-setup.png', 'lock-biometric-step.png',
               'lock-real-setup.png', 'lock-launcher.png',
               'lock-settings-comparison.png', 'lock-pin-setup-comparison.png',
               'lock-biometric-step-comparison.png', 'editor-reflection.png', 'editor-panic.png', 'voice-list.png', 'voice-recording.png', 'voice-diagnostics.png')


def check(directory: str, commit: str) -> None:
    directory = Path(directory)
    review = json.loads((directory / 'visual-review.json').read_text())
    if review.get('commit') != commit or review.get('verdict') != 'approved':
        raise ValueError('Visual review must approve this exact commit')
    if not isinstance(review.get('notes'), str) or len(review['notes'].strip()) < 40:
        raise ValueError('Visual review needs actual comparison notes')
    checksums = review.get('screenshots', {})
    if set(checksums) != set(SCREENSHOTS):
        raise ValueError('Visual review must cover all screenshots and comparisons')
    for filename in SCREENSHOTS:
        data = (directory / filename).read_bytes()
        if len(data) < 24 or data[:8] != b'\x89PNG\r\n\x1a\n':
            raise ValueError(f'{filename}: expected a PNG')
        width, height = struct.unpack('>II', data[16:24])
        if filename.startswith('lock-'):
            if width < 300 or height < 600:
                raise ValueError(f'{filename}: image too small')
        elif filename.startswith('launcher-mask-'):
            if (width, height) != (288, 288):
                raise ValueError(f'{filename}: expected a 288x288 icon mask')
        elif filename == 'calendar-density240.png':
            if (width, height) != (618, 1338):
                raise ValueError(f'{filename}: expected a 618x1338 PNG')
        elif (width, height) != (412, 892):
            raise ValueError(f'{filename}: expected a 412x892 PNG')
        if hashlib.sha256(data).hexdigest() != checksums[filename]:
            raise ValueError(f'{filename}: review checksum differs')


if __name__ == '__main__':
    check(*sys.argv[1:])
