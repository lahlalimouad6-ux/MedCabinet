// Paquets tiers (table_calendar, printing) encore écrits avec package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy show Material, MaterialType;
import 'package:material_ui/material_ui.dart';

/// Surface `Material` de l'ancienne bibliothèque pour les widgets tiers qui n'ont pas
/// migré vers `material_ui`.
///
/// Leurs `InkWell` / `IconButton` cherchent un ancêtre `Material` de
/// `package:flutter/material.dart`, qui est une classe différente de celle de
/// `material_ui` : sans ce widget, ils lèvent « No Material widget found ».
/// Le thème et les traductions sont déjà transmis par `MaterialUiCompatibilityBridge`
/// (voir app.dart) ; ce widget n'ajoute qu'une surface transparente, sans effet visuel.
class LegacyMaterialSurface extends StatelessWidget {
  const LegacyMaterialSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => legacy.Material(type: legacy.MaterialType.transparency, child: child);
}
