import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/entities/local_profile.dart';
import '../../../domain/entities/naipe.dart';
import '../../../domain/session/room_entry_rules.dart';
import '../../../l10n/l10n.dart';
import '../../providers/profile_notifier.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/cantae_scaffold.dart';
import '../../widgets/nav_pill.dart';
import '../../widgets/toast.dart';
import 'profile_form.dart';

/// Editar perfil (PRF-14/15): the onboarding's form with the saved values;
/// "Salvar perfil" saves them and goes back to Perfil with "Perfil salvo.".
class ProfileEditScreen extends ConsumerStatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends ConsumerState<ProfileEditScreen> {
  final _name = TextEditingController();
  bool _filled = false;
  Naipe? _naipe;
  String? _photoFile;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Takes the saved values once, when the profile is first there.
  void _fill(LocalProfile p) {
    _filled = true;
    _name.text = p.displayName ?? '';
    _naipe = p.defaultNaipe;
    _photoFile = p.photoFile;
  }

  Future<void> _save() async {
    final name = validateDisplayName(_name.text)
        .when<String?>(success: (n) => n, failure: (_) => null);
    if (name == null || _saving) return;
    setState(() => _saving = true);
    final failed = await ref
        .read(profileProvider.notifier)
        .saveEdit(name: name, naipe: _naipe, photoFile: _photoFile);
    if (!mounted) return;
    if (failed != null) {
      setState(() => _saving = false);
      Toast.show(context, context.l10n.saveFailedTryAgain);
      return;
    }
    Toast.show(context, context.l10n.profileSaved);
    context.goNamed('profile');
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final profile = ref.watch(profileProvider).valueOrNull;
    if (profile != null && !_filled) _fill(profile);

    return CantaeScaffold(
      topLeft: NavPill(
        variant: NavPillVariant.back,
        label: context.l10n.profile,
        onTap: () => context.goNamed('profile'),
      ),
      body: !_filled
          ? Center(
              child: Text(
                context.l10n.profileLoading,
                style: CantaeTypography.body.copyWith(color: colors.text2),
              ),
            )
          : SingleChildScrollView(
              padding:
                  const EdgeInsets.symmetric(vertical: CantaeSpacing.space4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.l10n.profileEditTitle,
                    style:
                        CantaeTypography.titlePage.copyWith(color: colors.text),
                  ),
                  const SizedBox(height: CantaeSpacing.space5),
                  ProfileForm(
                    name: _name,
                    naipe: _naipe,
                    onNaipeChanged: (n) => setState(() => _naipe = n),
                    photoFile: _photoFile,
                    onPhotoChanged: (f) => setState(() => _photoFile = f),
                  ),
                ],
              ),
            ),
      footer: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _name,
        builder: (context, value, _) => PrimaryButton(
          label: context.l10n.profileSave,
          loading: _saving,
          onPressed: !_filled || value.text.trim().isEmpty ? null : _save,
        ),
      ),
    );
  }
}
