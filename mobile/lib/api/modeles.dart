// Modèles des réponses du serveur, repris de la bibliothèque `api` de l'application Parents web.

DateTime? _date(Object? valeur) => valeur == null ? null : DateTime.parse(valeur as String).toLocal();
double? _reel(Object? valeur) => (valeur as num?)?.toDouble();

class Enfant {
  Enfant.depuis(Map<String, dynamic> j)
    : id = j['id'] as String,
      prenom = j['prenom'] as String,
      nom = j['nom'] as String,
      dateNaissance = DateTime.parse(j['dateNaissance'] as String),
      ecole = (j['profil'] as Map?)?['ecole'] as String?,
      quartier = (j['profil'] as Map?)?['quartier'] as String?;

  final String id, prenom, nom;
  final DateTime dateNaissance;
  final String? ecole, quartier;

  String get initiale => prenom.isEmpty ? '?' : prenom.substring(0, 1).toUpperCase();

  int get age {
    final aujourdhui = DateTime.now();
    var age = aujourdhui.year - dateNaissance.year;
    if (aujourdhui.month < dateNaissance.month || (aujourdhui.month == dateNaissance.month && aujourdhui.day < dateNaissance.day)) age--;
    return age;
  }
}

class Position {
  Position.depuis(Map<String, dynamic> j)
    : latitude = _reel(j['latitude'])!,
      longitude = _reel(j['longitude'])!,
      precisionM = _reel(j['precisionM']) ?? 30,
      source = j['source'] as String? ?? 'GNSS',
      mesureeLe = _date(j['mesureeLe'])!;

  final double latitude, longitude, precisionM;
  final String source;
  final DateTime mesureeLe;
}

class EtatBracelet {
  EtatBracelet.depuis(Map<String, dynamic> j)
    : batterie = (j['batterie'] as num?)?.toInt(),
      signalDbm = (j['signalDbm'] as num?)?.toInt(),
      reseau = j['reseau'] as String?,
      operateur = j['operateur'] as String?,
      enLigne = j['enLigne'] as bool?,
      dernierContact = _date(j['dernierContact']);

  final int? batterie, signalDbm;
  final String? reseau, operateur;
  final bool? enLigne;
  final DateTime? dernierContact;
}

/// Dernière position et état du bracelet d'un enfant.
class Situation {
  Situation.depuis(Map<String, dynamic> j)
    : numeroSerie = j['numeroSerie'] as String,
      position = j['position'] == null ? null : Position.depuis(j['position'] as Map<String, dynamic>),
      etat = j['etat'] == null ? null : EtatBracelet.depuis(j['etat'] as Map<String, dynamic>);

  final String numeroSerie;
  final Position? position;
  final EtatBracelet? etat;
}

class ActionAlerte {
  ActionAlerte.depuis(Map<String, dynamic> j)
    : type = j['type'] as String,
      auteur = j['auteur'] as String,
      motif = j['motif'] as String?,
      effectueeLe = _date(j['effectueeLe'])!;

  final String type, auteur;
  final String? motif;
  final DateTime effectueeLe;
}

class Alerte {
  Alerte.depuis(Map<String, dynamic> j)
    : id = j['id'] as String,
      enfantId = j['enfantId'] as String,
      type = j['type'] as String,
      gravite = j['gravite'] as String,
      statut = j['statut'] as String,
      ouverteLe = _date(j['ouverteLe'])!,
      closeLe = _date(j['closeLe']),
      libelle = j['libelle'] as String?,
      latitude = _reel(j['latitude']),
      longitude = _reel(j['longitude']),
      actions = [for (final a in (j['actions'] as List? ?? const [])) ActionAlerte.depuis(a as Map<String, dynamic>)];

  final String id, enfantId, type, gravite, statut;
  final DateTime ouverteLe;
  final DateTime? closeLe;
  final String? libelle;
  final double? latitude, longitude;
  final List<ActionAlerte> actions;

  bool get enCours => statut == 'OUVERTE' || statut == 'ACQUITTEE' || statut == 'ESCALADEE';
  bool get critique => gravite == 'CRITIQUE';
}

class ApercuSignalement {
  ApercuSignalement.depuis(Map<String, dynamic> j)
    : prenom = (j['enfant'] as Map)['prenom'] as String,
      nom = (j['enfant'] as Map)['nom'] as String,
      ecole = (j['enfant'] as Map)['ecole'] as String?,
      quartier = (j['enfant'] as Map)['quartier'] as String?,
      informationsMedicales = [for (final i in ((j['enfant'] as Map)['informationsMedicales'] as List? ?? const [])) i as String],
      positionsDuTrajet = (j['positionsDuTrajet'] as num).toInt(),
      dernierePosition = j['dernierePosition'] == null ? null : Position.depuis(j['dernierePosition'] as Map<String, dynamic>),
      conventionActive = j['conventionActive'] as bool? ?? false;

  final String prenom, nom;
  final String? ecole, quartier;
  final List<String> informationsMedicales;
  final int positionsDuTrajet;
  final Position? dernierePosition;
  final bool conventionActive;
}

class Signalement {
  Signalement.depuis(Map<String, dynamic> j)
    : reference = j['reference'] as String,
      canal = j['canal'] as String,
      creeLe = _date(j['creeLe'])!,
      disponibleJusquAu = _date(j['disponibleJusquAu']),
      dossierDisponible = j['dossierDisponible'] as bool? ?? true,
      accuseLe = _date(j['accuseLe']);

  final String reference, canal;
  final DateTime creeLe;
  final DateTime? disponibleJusquAu, accuseLe;
  final bool dossierDisponible;
}

class Contact {
  Contact.depuis(Map<String, dynamic> j) : lien = j['lien'] as String, nom = j['nom'] as String, telephone = j['telephone'] as String;

  final String lien, nom, telephone;
}

class Zone {
  Zone.depuis(Map<String, dynamic> j)
    : nom = j['nom'] as String,
      categorie = j['categorie'] as String,
      forme = j['forme'] as String,
      centre = j['centre'] == null ? null : ((_reel((j['centre'] as Map)['latitude'])!, _reel((j['centre'] as Map)['longitude'])!)),
      rayonM = _reel(j['rayonM']),
      sommets = [for (final s in (j['sommets'] as List? ?? const [])) (_reel((s as Map)['latitude'])!, _reel(s['longitude'])!)],
      active = j['statut'] == 'ACTIVE',
      dansLaPlage = j['dansLaPlage'] as bool? ?? false,
      sortieEnCours = j['sortieEnCours'] as bool? ?? false,
      enfantDedans = j['enfantDedans'] as bool?;

  final String nom, categorie, forme;
  final (double, double)? centre;
  final double? rayonM;
  final List<(double, double)> sommets;
  final bool active, dansLaPlage, sortieEnCours;
  final bool? enfantDedans;
}

class ModeAlerte {
  ModeAlerte.depuis(Map<String, dynamic> j)
    : actif = j['actif'] as bool,
      jusquAu = _date(j['jusquAu']),
      alerteCritique = j['alerteCritique'] as bool? ?? false;

  final bool actif, alerteCritique;
  final DateTime? jusquAu;
}
