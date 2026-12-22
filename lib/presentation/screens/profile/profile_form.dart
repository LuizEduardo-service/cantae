import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/l10n.dart';
import '../../../domain/entities/naipe.dart';
import '../../../domain/session/room_entry_rules.dart';
import '../../providers/profile_notifier.dart';
import '../../providers/song_repository_provider.dart';
import '../../theme/cantae_colors.dart';
import '../../theme/cantae_spacing.dart';
import '../../theme/cantae_typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/choice_tile.dart';
import '../../widgets/naipe_labels.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/toast.dart';
import 'profile_photo_avatar.dart';

/// The profile fields shared by the onboarding's step 2 and Editar perfil
/// (UI_SPEC §6.1): avatar with "Escolher foto (opcional)" / "Remover foto",
/// "Nome de exibição" (1–40 characters, PRF-05/06) and the 2×2 naipe
/// padrão grid (PRF-44). The parent keeps the values, so they survive
/// moving between steps (PRF-07).
class ProfileForm extends ConsumerWidget {
  const ProfileForm({
    super.key,
    required this.name,
    required this.naipe,
    required this.onNaipeChanged,
    required this.photoFile,
    required this.onPhotoChanged,
  });

  static const _naipes = [
    Naipe.soprano,
    Naipe.contralto,
    Naipe.tenor,
    Naipe.bass
  ];

  final TextEditingController name;
  final Naipe? naipe;
  final ValueChanged<Naipe?> onNaipeChanged;

  /// The chosen photo's file name inside the profile folder.
  final String? photoFile;
  final ValueChanged<String?> onPhotoChanged;

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final photos = ref.read(profilePhotoFilesProvider);
    final picked = await photos.pick();
    if (!context.mounted) return;
    final photo = picked.when(
      success: (p) => p,
      failure: (_) {
        Toast.show(context, 'Não deu para abrir as fotos.');
        return null;
      },
    );
    if (photo == null) return; // Cancelled: nothing changes (PRF-41).
    final stored = await photos.store(photo);
    if (!context.mounted) return;
    stored.when(
      success: (file) => _replace(ref, file),
      failure: (f) => Toast.show(
        context,
        f.code == 'profile.photo-invalid'
            ? 'Escolha uma foto JPG, PNG ou HEIC de até 10 MB.'
            : 'Não deu para guardar a foto. Tente de novo.',
      ),
    );
  }

  /// A photo picked in this form only lives here, so the one it replaces
  /// goes now; the saved photo goes once the edit is saved (PRF-43).
  void _replace(WidgetRef ref, String? file) {
    final previous = photoFile;
    final saved = ref.read(profileProvider).valueOrNull?.photoFile;
    if (previous != null && previous != saved) {
      ref.read(profilePhotoFilesProvider).delete(previous);
    }
    onPhotoChanged(file);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final radius = BorderRadius.circular(CantaeRadii.radiusMd);
    // Keeps the saved profile loaded for [_replace].
    ref.watch(profileProvider);

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: name,
      builder: (context, value, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(CantaeSpacing.space4),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(CantaeRadii.radiusLg),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ProfilePhotoAvatar(
                      name: value.text,
                      photoFile: photoFile,
                      size: ProfileAvatar.large,
                    ),
                    const SizedBox(width: CantaeSpacing.space4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TonalButton(
                            label: 'Escolher foto (opcional)',
                            onPressed: () => _pick(context, ref),
                          ),
                          if (photoFile != null) ...[
                            const SizedBox(height: CantaeSpacing.space2),
                            TonalButton(
                              label: 'Remover foto',
                              onPressed: () => _replace(ref, null),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: CantaeSpacing.space4),
                TextField(
                  controller: name,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(displayNameMaxLength),
                  ],
                  style: CantaeTypography.body.copyWith(color: colors.text),
                  decoration: InputDecoration(
                    labelText: 'Nome de exibição',
                    labelStyle:
                        CantaeTypography.body.copyWith(color: colors.text2),
                    helperText: value.text.trim().isEmpty
                        ? 'Digite seu nome para continuar.'
                        : null,
                    helperStyle:
                        CantaeTypography.caption.copyWith(color: colors.text2),
                    helperMaxLines: 2,
                    filled: true,
                    fillColor: colors.fillField,
                    border: OutlineInputBorder(
                      borderRadius: radius,
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: radius,
                      borderSide: BorderSide(color: colors.accent, width: 2),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: CantaeSpacing.space6),
          Text(
            'Naipe padrão (opcional)',
            style: CantaeTypography.caption.copyWith(
              color: colors.text2,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: CantaeSpacing.space2),
          for (var row = 0; row < 2; row++) ...[
            if (row > 0) const SizedBox(height: CantaeSpacing.space2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var col = 0; col < 2; col++) ...[
                  if (col > 0) const SizedBox(width: CantaeSpacing.space2),
                  Expanded(child: _tile(context, _naipes[row * 2 + col])),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, Naipe n) => ChoiceTile(
        label: naipeDisplayName(context.l10n, n),
        voicePart: voicePartForNaipe(n),
        selected: naipe == n,
        onChanged: (on) => onNaipeChanged(on ? n : null),
      );
}
