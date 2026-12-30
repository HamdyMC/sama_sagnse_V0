import 'dart:convert';

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Affiche une photo de tissu embarquée (`assets/...`), encodée en base64
/// (`data:image/...;base64,...`, choisie depuis la galerie/caméra Admin),
/// ou distante (`http...`).
class SamaFabricImage extends StatelessWidget {
  const SamaFabricImage({
    super.key,
    required this.source,
    this.fit = BoxFit.cover,
  });

  final String source;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (source.isEmpty) {
      return _fallback();
    }
    if (source.startsWith('data:image/')) {
      final commaIdx = source.indexOf(',');
      if (commaIdx != -1) {
        try {
          final bytes = base64Decode(source.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            fit: fit,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => _fallback(),
          );
        } catch (_) {
          return _fallback();
        }
      }
    }
    if (source.startsWith('assets/')) {
      return Image.asset(
        source,
        fit: fit,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }
    return Image.network(
      source,
      fit: fit,
      errorBuilder: (_, __, ___) => _fallback(),
    );
  }

  Widget _fallback() {
    return Container(
      color: SamaSagnsePalette.pureLinen,
      child: const Center(
        child: Icon(
          Icons.texture_outlined,
          color: SamaSagnsePalette.taupeGrey,
          size: 32,
        ),
      ),
    );
  }
}
