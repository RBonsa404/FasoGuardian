# ADR 0043 — Logiciel du bracelet sur la carte V1 : port STM32U585 et écarts au prototype

Statut : acceptée — 26 novembre 2026

## Contexte

ADR 0030 a écrit le noyau du logiciel embarqué (règles du bracelet) et renvoyé au prototype la partie matérielle :
pilotes, tâches FreeRTOS, liaison avec le module A7670E, mise à jour, sécurité. La carte V1 (ADR 0042) est fabriquée ;
le porteur veut un logiciel complet à charger dès réception des cartes, pour une démonstration le 5 décembre 2026. Le
port est écrit avant d'avoir la carte en main : tout ce qui peut être essayé sans elle l'est, le reste est à valider
sur la carte (voir « Conséquences »).

## Décision

1. **Port `firmware/ports/stm32u5`.** FreeRTOS (portage ARM_CM33_NTZ), bibliothèque HAL de ST, horloge HSI16 sans
   PLL (16 MHz suffisent et tiennent dans la plage de tension la plus basse). Trois tâches : *bracelet* (seule à
   appeler le noyau ; bouton lu toutes les 50 ms, capteurs et horloge chaque seconde), *modem*, *signaux*. Chien de
   garde de 60 s. Bibliothèques tierces récupérées à des versions figées par `dependances.sh`, hors du dépôt ;
   compilation dans `firmware/outils/Dockerfile.arm`.
2. **Liaison avec la plateforme par la pile du module.** MQTT 3.1.1 sur TLS 1.2 mutuel natif du A7670E
   (`AT+CMQTT*`, `AT+CSSLCFG`), session persistante, dernière volonté « hors ligne », abonnement à `fg/<id>/cmd` :
   le bracelet parle exactement comme le simulateur (docs/protocole-bracelet.md). SMS de repli par `AT+CMGS`, position
   par le GNSS du module (`AT+CGNSSINFO`), antenne active alimentée par `AT+CVAUXS`, heure par le réseau (`AT+CCLK`)
   ou, à défaut, par le GNSS. Pas de contrôle de flux matériel : messages courts, réception par interruption dans un
   tampon de 4 Kio.
3. **Signatures par le microcontrôleur, pas par l'ATECC608B.** Le module ne sait pas employer une clé enfermée dans
   l'élément sécurisé pour sa session TLS ; or la plateforme vérifie les SMS de repli avec la clé publique du
   *certificat* du bracelet (protocole, « Repli SMS »). La clé du bracelet est donc une seule clé P-256, chargée dans
   le module pour TLS et gardée en flash interne pour signer les SMS ; les commandes et les manifestes de mise à jour
   sont vérifiés par micro-ecc. L'ATECC608B câblé sur la carte reste inemployé au prototype.
4. **Configuration propre à chaque bracelet** (identifiant, clé, certificats, broker, APN, passerelle SMS) dans la
   dernière page de 8 Kio de chaque banque de flash, au format fixe de `config.h`, protégée par un CRC-32. Elle est
   préparée par `firmware/outils/provisionner.py` et écrite à l'atelier. Sans page valide, le bracelet n'émet rien et
   sa LED clignote en rouge.
5. **Mise à jour** : l'image est écrite dans la banque inactive de la flash à double banque, la page de configuration
   y est recopiée, puis l'octet d'option SWAP_BANK est inversé et la carte redémarre sur la nouvelle banque.
6. **Démonstration sur table** : sans l'option « capteurs de retrait » à l'atelier, le bracelet tient sa boucle pour
   fermée et son contact peau pour établi, pour ne pas lancer d'alerte de retrait quand ni la sangle ni l'électrode ne
   sont câblées.

## Écarts au document de conception (FG-DOC-08) et à ADR 0030, restant à réaliser

- **Pas de TrustZone ni d'amorce sécurisée** : pas de retour arrière automatique si une image mise à jour ne démarre
  pas (le chien de garde la redémarre en boucle ; il faut alors recharger le logiciel par SWD). La clé privée est en
  flash interne, à protéger par le niveau RDP 1 avant toute remise à un enfant.
- **Pas de mode Stop** : le microcontrôleur et le module restent éveillés ; l'autonomie est très en deçà du budget.
- **Tampon hors ligne en mémoire vive** seulement (W25Q64 non employée) ; dernier numéro de commande non conservé au
  redémarrage (une commande rejouée dans ses 15 minutes de validité serait acceptée après un redémarrage).
- **Pas de position par la cellule** quand le GNSS n'a pas de point.
- **Thermistance de carte non lue.**
- Une alerte levée avant que l'heure soit connue (premières dizaines de secondes après la mise en marche) porte
  l'heure 0 : la plateforme la refuse.

## Conséquences

- Essayé sans la carte : compilation sans alerte (`make -C firmware/ports/stm32u5`), essais du noyau (`make essais`),
  essais du port (`firmware/ports/stm32u5/essais/essais.py`) : page de configuration, signatures de micro-ecc
  vérifiées par une autre bibliothèque, commande signée comme par la plateforme acceptée puis refusée une fois
  altérée, SMS de repli signé, lecture des réponses du module (heure, position).
- À valider sur la carte, dans l'ordre du guide : horloges et LED, capteurs I²C (identifiants et valeurs), électrode
  (seuils du TSC), marche du module (PWRKEY, STATUS), SIM et inscription, TLS et MQTT avec le broker, SMS, GNSS,
  mise à jour. Les commandes AT suivent le manuel SIMCom ; leurs réponses exactes dépendent de la version du logiciel
  du module et peuvent demander des retouches.
- Le broker doit être joignable depuis Internet sous le nom inscrit dans la configuration, avec un certificat
  serveur qui porte ce nom.
