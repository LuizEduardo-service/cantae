import 'dart:io';

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../theme/cantae_colors.dart';
import '../theme/cantae_spacing.dart';
import '../theme/cantae_typography.dart';

/// The profile's photo or the name's initial in an `accentSoft` circle; a
/// person glyph without a name. Shows the initial while the photo loads and
/// when it cannot be read (PRF-50). Read as one image, "Foto de perfil de
/// <nome>".
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.photoPath,
    this.size = CantaeSpacing.minTouchTarget,
  });

  /// The size in the profile form and the Perfil card.
  static const double large = 72;

  /// Initial size as a share of the circle.
  static const double _initialScale = 0.42;

  final String? name;

  /// Full path of the photo file, already resolved; null without a photo.
  final String? photoPath;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<CantaeColors>()!;
    final trimmed = name?.trim() ?? '';
    final path = photoPath;

    final Widget placeholder = trimmed.isEmpty
        ? Icon(
            Icons.person_outline,
            color: colors.onAccentSoft,
            size: size * _initialScale * 1.4,
          )
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              trimmed.characters.first.toUpperCase(),
              style: CantaeTypography.listTitle.copyWith(
                color: colors.onAccentSoft,
                fontSize: size * _initialScale,
              ),
            ),
          );

    return Semantics(
      image: true,
      label: trimmed.isEmpty
          ? context.l10n.profilePhoto
          : context.l10n.profilePhotoOf(trimmed),
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.accentSoft,
        ),
        child: path == null
            ? placeholder
            : Image.file(
                File(path),
                width: size,
                height: size,
                fit: BoxFit.cover,
                // Decode at the circle's size, not the photo's (up to 10 MB).
                cacheWidth:
                    (size * MediaQuery.devicePixelRatioOf(context)).round(),
                frameBuilder: (_, child, frame, wasSync) =>
                    frame == null && !wasSync ? placeholder : child,
                errorBuilder: (_, __, ___) => placeholder,
              ),
      ),
    );
  }
}
