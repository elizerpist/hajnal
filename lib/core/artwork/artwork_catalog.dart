class ArtworkDefinition {
  const ArtworkDefinition({
    required this.id,
    required this.role,
    required this.asset,
    required this.source,
    required this.revision,
    required this.width,
    required this.height,
    required this.crop,
    required this.focus,
    required this.placeholder,
  });
  final String id, role, asset, source, revision, crop, focus;
  final int width, height;
  final bool placeholder;
  double get aspectRatio => width / height;
}

const dashboardArtwork = ArtworkDefinition(
  id: 'dashboard.default',
  role: 'dashboard.default',
  asset: 'assets/artwork/dashboard/placeholder.png',
  source: 'html-prototypes/app-shell/assets/backgrounds/index1.png',
  revision: 'bundle-1',
  width: 853,
  height: 1843,
  crop: 'cover',
  focus: 'center-top',
  placeholder: true,
);

const welcomeArtwork = 'assets/artwork/onboarding/welcome.svg';

const panicArtwork = 'assets/artwork/panic/panik1.png';
const relapseArtwork = 'assets/artwork/panic/milestone-60.svg';
const survivalArtworks = [
  'assets/artwork/survival/survival_stop_bg.png',
  'assets/artwork/survival/survival_breathe_bg.png',
  'assets/artwork/survival/survival_water_bg.png',
  'assets/artwork/survival/survival_environment_bg.png',
  'assets/artwork/survival/survival_contact_bg.png',
  'assets/artwork/survival/survival_wait_bg.png',
  'assets/artwork/survival/survival_reassess_bg.png',
];

const survivalV2WritingArtwork = 'assets/artwork/survival/v2/03-iras.svg';

const survivalV2Artworks = [
  'assets/artwork/survival/v2/01-megallas.svg',
  'assets/artwork/survival/v2/02-apro-lepes.svg',
  survivalV2WritingArtwork,
  'assets/artwork/survival/v2/04-visszajelzes.svg',
  'assets/artwork/panic/survival_v2_breathe.svg',
  'assets/artwork/panic/survival_v2_connect.svg',
];

const historyArtwork = 'assets/artwork/history/current_richer.png';
const reflectionMoodDawnArtwork =
    'assets/artwork/reflection/reflection_mood_dawn.svg';
const reflectionPracticeDawnArtwork =
    'assets/artwork/reflection/reflection_practice_dawn.svg';
const reflectionSharedDawnArtwork =
    'assets/artwork/reflection/reflection_shared_dawn_v2.svg';
const reflectionVoiceWaveArtwork =
    'assets/artwork/reflection/reflection_voice_wave_v2.svg';

const meetingsArtwork = 'assets/artwork/meetings/meetings_hero_soft.png';
const meetingMemoryArtwork = 'assets/artwork/meetings/timelinehero.png';

const sponsorArtwork = 'assets/artwork/sponsor/sponsor_hero_soft.png';
const sponsorAvatar = 'assets/artwork/sponsor/hero_s.png';
const sponsorWorkArtwork =
    'assets/artwork/sponsor/sponsor_shared_work_card.png';
