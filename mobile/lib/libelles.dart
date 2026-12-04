import 'package:material_ui/material_ui.dart';

import 'api/modeles.dart';

/// Textes des alertes, repris à l'identique de l'application Parents web (alertes/libelles.ts).

String _de(String prenom) => RegExp(r'^[aeiouyhâàéèêëîïôöûüAEIOUYHÂÀÉÈÊËÎÏÔÖÛÜ]').hasMatch(prenom) ? "d'$prenom" : 'de $prenom';

IconData iconeAlerte(String type) => switch (type) {
  'SOS' => Icons.sos_rounded,
  'RETRAIT' => Icons.back_hand_outlined,
  'SIGNALEMENT' => Icons.campaign_outlined,
  'SORTIE_ZONE' => Icons.directions_walk_rounded,
  'BATTERIE_CRITIQUE' => Icons.battery_alert_rounded,
  _ => Icons.info_outline_rounded,
};

String titreCourt(Alerte a) => switch (a.type) {
  'SOS' => 'SOS · appui long',
  'RETRAIT' => 'Retrait non autorisé',
  'SIGNALEMENT' => 'Signalement',
  'SORTIE_ZONE' => a.libelle != null ? 'Sortie de zone · ${a.libelle}' : 'Sortie de zone',
  'BATTERIE_CRITIQUE' => 'Batterie critique',
  _ => 'Chute détectée',
};

String titreComplet(Alerte a, String prenom) => switch (a.type) {
  'SOS' => '$prenom a déclenché le SOS',
  'RETRAIT' => 'Le bracelet ${_de(prenom)} a été retiré',
  'SIGNALEMENT' => 'Signalement ouvert pour $prenom',
  'SORTIE_ZONE' => '$prenom a quitté « ${a.libelle ?? ''} »',
  'BATTERIE_CRITIQUE' => 'La batterie du bracelet ${_de(prenom)} est critique',
  _ => 'Le bracelet ${_de(prenom)} a détecté une chute',
};

String explication(Alerte a) => switch (a.type) {
  'SOS' => 'Le bouton SOS a été tenu plus de trois secondes. Le bracelet a vibré pour le confirmer à l\'enfant.',
  'RETRAIT' => 'Aucune autorisation de retrait n\'était active. Si vous avez coupé la sangle pour une urgence médicale, indiquez-le en levant l\'alerte.',
  'SIGNALEMENT' => 'Vous avez ouvert ce signalement. Vous restez seul à décider de la suite.',
  'SORTIE_ZONE' =>
    'La sortie a duré plus longtemps que le délai prévu pour cette zone. L\'alerte se fermera d\'elle-même au retour dans la zone.',
  'BATTERIE_CRITIQUE' => 'Le bracelet s\'éteindra bientôt. Pensez à le recharger ; l\'alerte se fermera à la mise en charge.',
  _ => 'L\'accéléromètre a détecté un choc suivi d\'une immobilité.',
};

String libelleStatut(String statut) => switch (statut) {
  'OUVERTE' => 'En attente',
  'ACQUITTEE' => 'Prise en charge',
  'ESCALADEE' => 'Signalée',
  'LEVEE' => 'Levée',
  _ => 'Fausse alerte',
};

String libelleAction(ActionAlerte a) {
  final quoi = switch (a.type) {
    'OUVERTURE' => 'Déclenchée',
    'ACQUITTEMENT' => 'Prise en charge',
    'ESCALADE' => 'Signalée aux forces de sécurité',
    'LEVEE' => 'Levée',
    'FAUSSE_ALERTE' => 'Classée fausse alerte',
    'RESOLUTION' => 'Levée automatiquement',
    'CONTACT_SOLLICITE' => 'Sans réponse de votre part',
    _ => 'Toujours sans réponse',
  };
  final qui = switch (a.auteur) {
    'VOUS' => 'par vous',
    'AUTRE_TUTEUR' => 'par un autre tuteur',
    _ => '',
  };
  return [quoi, qui, a.motif ?? ''].where((t) => t.isNotEmpty).join(' · ');
}

/// Les alertes critiques d'abord, puis les plus anciennes : c'est l'ordre dans lequel décider.
List<Alerte> parGravite(Iterable<Alerte> alertes) {
  const rang = {'SOS': 0, 'RETRAIT': 1, 'SIGNALEMENT': 2, 'SORTIE_ZONE': 3, 'CHUTE': 4, 'BATTERIE_CRITIQUE': 5};
  return alertes.toList()..sort(
    (a, b) => (rang[a.type] ?? 9).compareTo(rang[b.type] ?? 9) != 0
        ? (rang[a.type] ?? 9).compareTo(rang[b.type] ?? 9)
        : a.ouverteLe.compareTo(b.ouverteLe),
  );
}

const motifsLevee = ['Enfant retrouvé', 'Situation réglée', 'Urgence médicale, sangle coupée'];
const motifsFausseAlerte = ['Appui ou geste par erreur', 'Jeu ou chahut', 'Défaut du bracelet'];

const _mois = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
const _jours = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];

String heure(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String dateCourte(DateTime d) => '${d.day} ${_mois[d.month - 1]}';

String jourLong(DateTime d) {
  final aujourdhui = DateTime.now();
  final jour = DateTime(d.year, d.month, d.day);
  final ecart = DateTime(aujourdhui.year, aujourdhui.month, aujourdhui.day).difference(jour).inDays;
  if (ecart == 0) return 'Aujourd\'hui';
  if (ecart == 1) return 'Hier';
  return '${_jours[d.weekday - 1]} ${d.day} ${_mois[d.month - 1]}';
}

/// « à l'instant », « il y a 5 min », « il y a 2 h », « hier à 18:40 ».
String ilYA(DateTime d) {
  final ecart = DateTime.now().difference(d);
  if (ecart.inSeconds < 60) return 'à l\'instant';
  if (ecart.inMinutes < 60) return 'il y a ${ecart.inMinutes} min';
  if (ecart.inHours < 12) return 'il y a ${ecart.inHours} h';
  return '${jourLong(d).toLowerCase()} à ${heure(d)}';
}
