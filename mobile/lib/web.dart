import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import 'widgets/communs.dart';

/// Espace parent web, pour ce que l'application mobile ne fait pas elle-même (inscription, vérification
/// d'identité, abonnement, Safe Zones…) : `--dart-define=FG_WEB=https://fasoguardian.ist-club.bf/app`.
const adresseWeb = String.fromEnvironment('FG_WEB', defaultValue: 'https://fasoguardian.ist-club.bf/app');

Future<void> ouvrirEspaceWeb(BuildContext context, String chemin) async {
  final ok = await launchUrl(Uri.parse('$adresseWeb$chemin'), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) afficherMessage(context, 'Impossible d\'ouvrir le navigateur.');
}

Future<void> appeler(BuildContext context, String telephone) async {
  final ok = await launchUrl(Uri(scheme: 'tel', path: telephone));
  if (!ok && context.mounted) afficherMessage(context, 'Impossible de lancer l\'appel.');
}
