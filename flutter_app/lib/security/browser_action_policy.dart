/// Politique de détection des actions navigateur sensibles (Phase 5).
///
/// Identifie les actions pouvant modifier des données ou effectuer une
/// opération irréversible (formulaire, achat, suppression, publication) pour
/// forcer une confirmation explicite renforcée.
class BrowserActionPolicy {
  static const sensitiveTools = {
    'tool_browser_click',
    'tool_browser_playwright',
    'tool_browser_eval',
    'tool_browser_navigate',
  };

  static final List<(RegExp, String)> _rules = [
    (RegExp(r'\b(submit|valider|envoyer|send|onsubmit)\b'), 'Envoi de formulaire'),
    (RegExp(r'\b(buy|purchase|acheter|payer|pay|checkout|panier|cart|order|commander)\b'),
        'Achat / paiement'),
    (RegExp(r'\b(delete|remove|supprimer|effacer|destroy|drop)\b'),
        'Suppression de données'),
    (RegExp(r'\b(publish|publier|post|tweet|comment|partager|share|upload)\b'),
        'Publication en ligne'),
  ];

  /// Renvoie un message d'avertissement si l'action est sensible, sinon `null`.
  static String? reason(String toolName, Map<String, String> args) {
    if (!sensitiveTools.contains(toolName)) return null;
    final haystack = [
      args['text'],
      args['target'],
      args['selector'],
      args['script'],
      args['js'],
      args['url'],
    ].whereType<String>().join(' ').toLowerCase();
    if (haystack.isEmpty) return null;
    for (final r in _rules) {
      if (r.$1.hasMatch(haystack)) {
        return '${r.$2} : cette action peut modifier des données ou effectuer '
            'une opération irréversible. Vérifiez la cible avant de continuer.';
      }
    }
    return null;
  }
}