import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/l10n.dart';
import '../../../domain/entities/naipe.dart';
import '../../../domain/session/room_entry_rules.dart';
import '../../providers/profile_notifier.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cantae_scaffold.dart';
import '../../widgets/cantae_switch.dart';
import '../../widgets/footer_button_pair.dart';
import '../../widgets/mono_numbers_text.dart';
import '../../widgets/toast.dart';
import '../profile/profile_form.dart';

/// Primeiro uso (UI_SPEC §6.1, PRF-01..10): 1 "Tudo fica neste aparelho",
/// 2 the profile form, 3 "Nas salas". The values live here, so "Voltar"
/// keeps them (PRF-07); "Começar" saves them all at once (PRF-09).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  static Key barKey(int index) => ValueKey('onboarding-bar-$index');

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _name = TextEditingController();
  int _step = 1;
  Naipe? _naipe;
  String? _photoFile;
  bool _showName = true;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final name = validateDisplayName(_name.text)
        .when<String?>(success: (n) => n, failure: (_) => null);
    if (name == null || _saving) return;
    setState(() => _saving = true);
    final failed = await ref.read(profileProvider.notifier).completeOnboarding(
          name: name,
          naipe: _naipe,
          photoFile: _photoFile,
          showName: _showName,
        );
    if (!mounted) return;
    if (failed == null) {
      context.goNamed('library');
      return;
    }
    setState(() => _saving = false);
    Toast.show(context, context.l10n.saveFailedTryAgain);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final title = CantaeTypography.titlePage.copyWith(color: colors.text);
    final l10n = context.l10n;

    final content = switch (_step) {
      1 => [
          Text(l10n.onboardingLocalTitle, style: title),
          const SizedBox(height: CantaeSpacing.space3),
          Text(
            l10n.onboardingLocalBody,
            style: CantaeTypography.body.copyWith(color: colors.textBody),
          ),
        ],
      2 => [
          Text(l10n.onboardingNameTitle, style: title),
          const SizedBox(height: CantaeSpacing.space5),
          ProfileForm(
            name: _name,
            naipe: _naipe,
            onNaipeChanged: (n) => setState(() => _naipe = n),
            photoFile: _photoFile,
            onPhotoChanged: (f) => setState(() => _photoFile = f),
          ),
        ],
      _ => [
          Text(l10n.onboardingRoomsTitle, style: title),
          const SizedBox(height: CantaeSpacing.space5),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: CantaeSpacing.space4,
              vertical: CantaeSpacing.space2,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(CantaeRadii.radiusLg),
            ),
            child: CantaeSwitch(
              label: l10n.showNameInRooms,
              value: _showName,
              onChanged: (v) => setState(() => _showName = v),
            ),
          ),
          const SizedBox(height: CantaeSpacing.space3),
          Text(
            l10n.onboardingRoomsHint,
            style: CantaeTypography.bodySmall.copyWith(color: colors.text2),
          ),
        ],
    };

    // System back steps back like "Voltar"; only step 1 leaves the app.
    return PopScope(
      canPop: _step == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) setState(() => _step--);
      },
      child: CantaeScaffold(
        body: SingleChildScrollView(
          // Each step opens at its top, not at the previous step's scroll.
          key: ValueKey(_step),
          padding: const EdgeInsets.only(top: CantaeSpacing.space4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Progress(step: _step),
              const SizedBox(height: CantaeSpacing.space6),
              ...content,
              const SizedBox(height: CantaeSpacing.space4),
            ],
          ),
        ),
        footer: ValueListenableBuilder<TextEditingValue>(
          valueListenable: _name,
          builder: (context, value, _) => _footer(value.text),
        ),
      ),
    );
  }

  Widget _footer(String name) {
    if (_step == 1) {
      return PrimaryButton(
        label: context.l10n.continueAction,
        onPressed: () => setState(() => _step = 2),
      );
    }
    final primary = _step == 2
        ? PrimaryButton(
            label: context.l10n.continueAction,
            onPressed:
                name.trim().isEmpty ? null : () => setState(() => _step = 3),
          )
        : PrimaryButton(
            label: context.l10n.start,
            loading: _saving,
            onPressed: _start,
          );
    return FooterButtonPair(
      secondary: SecondaryButton(
        label: context.l10n.back,
        onPressed: _saving ? null : () => setState(() => _step--),
      ),
      primary: primary,
    );
  }
}

/// Three bars, the done ones in `accent`, and "Passo N de 3".
class _Progress extends StatelessWidget {
  const _Progress({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: CantaeSpacing.space1),
                Expanded(
                  child: Container(
                    key: OnboardingScreen.barKey(i),
                    height: CantaeSpacing.space1,
                    decoration: BoxDecoration(
                      color: i < step ? colors.accent : colors.fillField,
                      borderRadius:
                          BorderRadius.circular(CantaeSpacing.space1 / 2),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: CantaeSpacing.space2),
        MonoNumbersText(
          context.l10n.onboardingStep(step),
          style: CantaeTypography.caption.copyWith(
            color: colors.text2,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
