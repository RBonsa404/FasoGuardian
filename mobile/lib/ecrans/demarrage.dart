import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../widgets/communs.dart';

/// Écran de lancement animé, dans la continuité de l'écran natif (fond nuit, symbole au centre) : le bouclier
/// grandit, deux ondes partent du symbole, puis le nom et la promesse apparaissent. Il dure le temps que la
/// session soit rétablie, au moins 1,8 s.
class Demarrage extends StatefulWidget {
  const Demarrage({super.key, required this.travail, required this.suite});

  /// Ce qui se fait pendant l'animation (rétablir la session…).
  final Future<void> Function() travail;
  final VoidCallback suite;

  @override
  State<Demarrage> createState() => _DemarrageState();
}

class _DemarrageState extends State<Demarrage> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..forward();

  @override
  void initState() {
    super.initState();
    unawaited(
      Future.wait([widget.travail(), Future<void>.delayed(const Duration(milliseconds: 1900))]).then((_) {
        if (mounted) widget.suite();
      }),
    );
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Couleurs.nuit.fond,
      body: SizedBox.expand(
        child: AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            final t = _anim.value;
            final debut = (t / 0.45).clamp(0.0, 1.0);
            // Le bouclier part de la taille de l'écran natif, puis respire une fois.
            final echelle = Curves.easeOut.transform(debut);
            final souffle = 1 + 0.08 * math.sin(math.pi * debut);
            final texte = Curves.easeOut.transform(((t - 0.45) / 0.4).clamp(0, 1));
            // Toute la surface de l'écran : le contenu est centré (et pas posé en haut à gauche).
            return Stack(
              alignment: Alignment.center,
              children: [
                // Halo électrique derrière le symbole.
                Container(
                  width: 320,
                  height: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Couleurs.nuit.accent.withValues(alpha: 0.28 * echelle.clamp(0, 1)),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
                for (final decalage in [0.15, 0.4]) _Onde(progression: ((t - decalage) / 0.6).clamp(0, 1)),
                // Symbole au centre exact de l'écran, à la taille de l'écran natif (pas de saut entre les deux).
                Transform.scale(scale: souffle, child: SvgPicture.asset('assets/symbole.svg', width: 120, height: 120)),
                // Nom et promesse sous le symbole.
                Transform.translate(
                  offset: Offset(0, 130 + 12 * (1 - texte)),
                  child: Opacity(
                    opacity: texte,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('FasoGuardian', style: Textes.titreEcran.copyWith(color: Couleurs.nuit.texte, fontSize: 30)),
                        const SizedBox(height: 8),
                        Text("Toujours près d'eux.", style: Textes.corps.copyWith(color: Couleurs.nuit.texte2)),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  bottom: 40 + MediaQuery.paddingOf(context).bottom,
                  child: Opacity(
                    opacity: texte,
                    child: Text('Conçu et suivi au Burkina Faso', style: Textes.legende.copyWith(color: Couleurs.nuit.texte3)),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Onde extends StatelessWidget {
  const _Onde({required this.progression});

  final double progression;

  @override
  Widget build(BuildContext context) {
    if (progression <= 0 || progression >= 1) return const SizedBox.shrink();
    final taille = 120 + 220 * Curves.easeOut.transform(progression);
    return Container(
      width: taille,
      height: taille,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Couleurs.nuit.accent.withValues(alpha: 0.5 * (1 - progression)), width: 2),
      ),
    );
  }
}

/// Une page du tutoriel : une illustration, un titre, une phrase.
class _PageTuto {
  const _PageTuto(this.icone, this.couleur, this.titre, this.texte, this.details);

  final IconData icone;
  final Color Function(Couleurs) couleur;
  final String titre, texte;
  final List<(IconData, String)> details;
}

final _pages = [
  _PageTuto(
    Icons.place_rounded,
    (c) => c.accent,
    'Voir où il est',
    'L\'accueil montre la position de votre enfant, s\'il est dans sa Safe Zone, et la batterie de son bracelet.',
    [
      (Icons.my_location_rounded, 'Localiser maintenant : une position fraîche en un appui'),
      (Icons.swipe_down_rounded, 'Tirez l\'écran vers le bas pour actualiser'),
    ],
  ),
  _PageTuto(
    Icons.notifications_active_rounded,
    (c) => c.alerte,
    'Être prévenu tout de suite',
    'SOS, bracelet retiré, sortie de zone : le bandeau orange et l\'onglet Alertes vous préviennent, le téléphone vibre.',
    [
      (Icons.back_hand_outlined, 'J\'ai pris en charge : les autres tuteurs le voient'),
      (Icons.call_outlined, 'Appeler un proche en un appui'),
    ],
  ),
  _PageTuto(
    Icons.timeline_rounded,
    (c) => c.succes,
    'Suivre et retracer',
    'L\'onglet Carte suit votre enfant en direct et rejoue ses trajets des sept derniers jours.',
    [
      (Icons.radar_rounded, 'Suivi rapproché : une position par minute pendant 30 min'),
      (Icons.play_arrow_rounded, 'Rejouez un trajet avec le bouton lecture'),
    ],
  ),
  _PageTuto(
    Icons.flag_rounded,
    (c) => c.danger,
    'Signaler une disparition',
    'En cas de disparition, l\'application prépare le dossier pour la police : fiche, dernière position, trajet.',
    [(Icons.sms_outlined, 'Confirmé par un code SMS'), (Icons.picture_as_pdf_outlined, 'Dossier PDF à montrer ou envoyer au commissariat')],
  ),
];

/// Tutoriel de la première ouverture, revisible depuis les Réglages.
class Tutoriel extends StatefulWidget {
  const Tutoriel({super.key, required this.fin});

  final VoidCallback fin;

  @override
  State<Tutoriel> createState() => _TutorielState();
}

class _TutorielState extends State<Tutoriel> {
  final _pagination = PageController();
  double _page = 0;

  @override
  void initState() {
    super.initState();
    _pagination.addListener(() => setState(() => _page = _pagination.page ?? 0));
  }

  @override
  void dispose() {
    _pagination.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final derniere = _page.round() == _pages.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: widget.fin,
                child: Text('Passer', style: Textes.labelFort.copyWith(color: c.texte2)),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pagination,
                itemCount: _pages.length,
                itemBuilder: (context, i) {
                  final p = _pages[i];
                  // Effet de parallaxe : l'illustration glisse moins vite que le texte.
                  final ecart = (_page - i).clamp(-1.0, 1.0);
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Transform.translate(
                          offset: Offset(ecart * 80, 0),
                          child: _Illustration(icone: p.icone, couleur: p.couleur(c), rang: i),
                        ),
                        const SizedBox(height: 40),
                        Text(
                          p.titre,
                          textAlign: TextAlign.center,
                          style: Textes.titreEcran.copyWith(color: c.texte),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          p.texte,
                          textAlign: TextAlign.center,
                          style: Textes.corps.copyWith(color: c.texte2, fontSize: 16),
                        ),
                        const SizedBox(height: 24),
                        for (final (icone, texte) in p.details)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: p.couleur(c).withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(Rayons.sm),
                                  ),
                                  child: Icon(icone, size: 20, color: p.couleur(c)),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(texte, style: Textes.label.copyWith(color: c.texte)),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _page.round() == i ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(color: _page.round() == i ? c.accent : c.traitFort, borderRadius: BorderRadius.circular(4)),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
              child: Bouton(
                derniere ? 'Commencer' : 'Suivant',
                onPressed: derniere
                    ? widget.fin
                    : () => _pagination.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Illustration animée : un grand pictogramme dans des anneaux qui respirent.
class _Illustration extends StatefulWidget {
  const _Illustration({required this.icone, required this.couleur, required this.rang});

  final IconData icone;
  final Color couleur;
  final int rang;

  @override
  State<_Illustration> createState() => _IllustrationState();
}

class _IllustrationState extends State<_Illustration> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox.square(
      dimension: 220,
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, _) => Stack(
          alignment: Alignment.center,
          children: [
            for (var k = 0; k < 2; k++)
              Builder(
                builder: (context) {
                  final p = (_anim.value + k / 2) % 1;
                  return Container(
                    width: 110 + 110 * p,
                    height: 110 + 110 * p,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: widget.couleur.withValues(alpha: 0.4 * (1 - p)), width: 2),
                    ),
                  );
                },
              ),
            Transform.rotate(
              angle: math.sin(_anim.value * 2 * math.pi) * 0.04,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [widget.couleur, Color.lerp(widget.couleur, c.primaire, 0.55)!],
                  ),
                  boxShadow: [BoxShadow(color: widget.couleur.withValues(alpha: 0.4), blurRadius: 32, offset: const Offset(0, 12))],
                ),
                child: Icon(widget.icone, size: 56, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
