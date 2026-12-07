import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/profile_notifier.dart';
import '../../theme/cantae_spacing.dart';
import '../../widgets/profile_avatar.dart';

/// [ProfileAvatar] for a stored photo file name: resolves its path first,
/// showing the initial meanwhile and when the file is gone (PRF-50).
class ProfilePhotoAvatar extends ConsumerWidget {
  const ProfilePhotoAvatar({
    super.key,
    required this.name,
    required this.photoFile,
    this.size = CantaeSpacing.minTouchTarget,
  });

  final String? name;
  final String? photoFile;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = photoFile;
    final path = file == null
        ? null
        : ref.watch(profilePhotoPathProvider(file)).valueOrNull;
    return ProfileAvatar(name: name, photoPath: path, size: size);
  }
}
