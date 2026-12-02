# Checklist de validation UX (manuelle)

À exécuter sur l'app lancée (`flutter run -d windows`), en gardant la fenêtre visible.

## Clavier
- [ ] Tab parcourt les champs du composer et les puces du sélecteur.
- [ ] Entrée envoie le message ; Maj+Entrée insère un retour à la ligne.
- [ ] Échap ferme la modale de paramètres / le menu déroulant.
- [ ] Ctrl/Cmd+K (ou raccourci configuré) focalise le composer.

## Écran étroit
- [ ] Redimensionner à ~900px : le dock se replie, pas de débordement.
- [ ] Les cartes d'outils (navigateur, terminal, preview) restent lisibles.
- [ ] Le sélecteur (agent/fournisseur/modèle) ne déborde pas horizontalement.

## Agrandissement du texte
- [ ] Réglage d'échelle du texte au maximum : aucun "bottom overflowed".
- [ ] Les bulles de chat et les boutons restent cliquables.
- [ ] Les paramètres (ListView) scrollent sans troncature.

## Persistance
- [ ] Créer/renommer/supprimer un chat, redémarrer : état conservé (SQLite desktop).
- [ ] Changer langue/thème, redémarrer : conservé.

## Navigateur / preview
- [ ] `tool_browser` ouvre la page dans le dock (WebView2).
- [ ] Preview React : bouton « Voir » ouvre l'aperçu isolé (sans CDN au runtime).
- [ ] Mode projet : le JSX est servi séparément, l'aperçu s'affiche.

## Sécurité (rapide)
- [ ] Un appel d'outil non autorisé déclenche une demande d'approbation.
- [ ] « Arrêter » interrompt la génération et tue les processus sandbox.