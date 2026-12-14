import 'package:material_ui/material_ui.dart';

/// Traductions minimalistes, sans dépendance à `intl` : une table par langue
/// et une substitution `{clef}`.
class L10n {
  const L10n(this.language);

  final String language;

  bool get isEnglish => language == 'en';

  String call(String key, [Map<String, Object?> args = const {}]) {
    final table = isEnglish ? _en : _fr;
    var value = table[key] ?? _fr[key] ?? key;
    args.forEach((name, replacement) {
      value = value.replaceAll('{$name}', '$replacement');
    });
    return value;
  }
}

class L10nScope extends InheritedWidget {
  const L10nScope({
    super.key,
    required this.l10n,
    required super.child,
  });

  final L10n l10n;

  static L10n of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<L10nScope>();
    return scope?.l10n ?? const L10n('fr');
  }

  @override
  bool updateShouldNotify(L10nScope oldWidget) =>
      oldWidget.l10n.language != l10n.language;
}

extension L10nBuildContext on BuildContext {
  L10n get l10n => L10nScope.of(this);

  String t(String key, [Map<String, Object?> args = const {}]) =>
      L10nScope.of(this).call(key, args);
}

const _fr = <String, String>{
  'app.name': 'Devious',
  'nav.feed': 'Flux',
  'nav.tags': 'Tags',
  'nav.favorites': 'Favoris',
  'nav.subscriptions': 'Abonnements',
  'nav.notifications': 'Notifications',
  'nav.profile': 'Profil',
  'nav.gallery': 'Ma galerie',
  'nav.search': 'Deviants',
  'nav.settings': 'Réglages',
  'nav.about': 'À propos',
  'nav.vault': 'Coffre-fort',
  'action.logout': 'Se déconnecter',
  'action.retry': 'Réessayer',
  'action.cancel': 'Annuler',
  'action.close': 'Fermer',
  'action.copy': 'Copier le lien',
  'action.copied': 'Lien copié',
  'action.open': 'Voir sur DeviantArt',
  'link.unavailable': 'Impossible d’ouvrir ce lien dans l’app.',
  'state.loading': 'Chargement…',
  'state.empty': 'Rien à afficher ici.',
  'state.offline': 'Impossible de joindre DeviantArt. Vérifie ta connexion.',
  'state.newItems': '{n} nouveauté(s)',
  'state.endOfFeed': 'Fin du flux',
  'state.unknown': 'inconnu',
  'feed.home': 'Accueil',
  'feed.watched': 'Abonnements',
  'feed.newest': 'Nouveautés',
  'feed.popular': 'Populaires',
  'feed.daily': 'Sélection',
  'filter.all': 'Tout',
  'filter.image': 'Art',
  'filter.literature': 'Littérature',
  'filter.journal': 'Journal',
  'tag.hint': 'digital painting, cosplay, pixelart…',
  'tag.history': 'Recherches récentes',
  'tag.clear': 'Effacer',
  'tag.empty': 'Cherche un tag pour parcourir ses deviations.',
  'tag.results': '#{tag} · {n} résultat(s)',
  'fav.title': 'Favoris',
  'fav.all': 'Tous',
  'fav.empty': 'Aucun favori ici.',
  'fav.added': 'Ajouté aux favoris',
  'fav.removed': 'Retiré des favoris',
  'fav.moveTo': 'Déplacer vers un dossier',
  'detail.fave': 'Ajouter aux favoris',
  'detail.faved': 'En favoris',
  'detail.unfave': 'Retirer des favoris',
  'detail.folder': 'Choisir un dossier',
  'detail.download': 'Télécharger',
  'detail.downloadOriginal': 'Original',
  'detail.downloadWeb': 'Version web',
  'detail.share': 'Partager',
  'detail.description': 'Description',
  'detail.lockedMedia': '{n} fichier(s) supplémentaire(s) indisponible(s) ici',
  'detail.lockedMediaHint':
      'La session web n’a pas pu les débloquer. Reconnecte-toi et vérifie que '
          'ton compte DeviantArt affiche bien le contenu mature.',
  'detail.reconnect': 'Se reconnecter',
  'detail.comments': 'Commentaires',
  'detail.similar': 'Deviations similaires',
  'detail.mature': 'Contenu sensible',
  'detail.matureBody':
      'Cette deviation est marquée comme sensible. L’afficher quand même ?',
  'detail.show': 'Afficher',
  'detail.noDownload': 'L’artiste n’autorise pas le téléchargement.',
  'detail.saved': 'Image enregistrée dans la galerie',
  'detail.noComments': 'Aucun commentaire.',
  'detail.fullscreen': 'Plein écran',
  'detail.published': 'Publié le {date}',
  'detail.downloadable': 'Téléchargeable',
  'detail.stackCount': '{index} / {total}',
  'detail.previous': 'Deviation précédente',
  'detail.next': 'Deviation suivante',
  'vault.title': 'Coffre-fort',
  'vault.empty':
      'Le coffre est vide.\nAjoute une image avec « Garder hors-ligne » sur une '
          'deviation.',
  'vault.hint':
      'Les fichiers sont chiffrés dans l’espace privé de l’app : la galerie du '
          'téléphone et les autres apps ne peuvent pas les lire.',
  'vault.add': 'Garder hors-ligne',
  'vault.remove': 'Retirer du coffre',
  'vault.added': 'Gardé dans le coffre chiffré',
  'vault.removed': 'Retiré du coffre',
  'vault.clear': 'Vider le coffre',
  'vault.clearConfirm':
      'Supprimer définitivement toutes les images du coffre ?',
  'vault.cleared': 'Coffre vidé',
  'vault.error': 'Impossible d’écrire dans le coffre chiffré.',
  'vault.unsupported': 'Les vidéos ne peuvent pas être gardées hors-ligne.',
  'vault.view': 'Voir',
  'vault.savedAt': 'Enregistré le {date}',
  'vault.count': '{n} image(s)',
  'video.unsupported': 'Vidéo indisponible.',
  'video.fullscreen': 'Plein écran',
  'action.delete': 'Supprimer',
  'action.confirm': 'Confirmer',
  'subs.title': 'Abonnements',
  'subs.empty': 'Tu ne suis personne pour l’instant.',
  'subs.watch': 'Suivre',
  'subs.unwatch': 'Ne plus suivre',
  'subs.watching': 'Suivi',
  'subs.friends': '{n} abonnements',
  'subs.watchers': '{n} abonnés',
  'notif.title': 'Notifications',
  'notif.comments': 'Commentaires',
  'notif.replies': 'Réponses',
  'notif.activity': 'Activité',
  'notif.empty': 'Aucune notification.',
  'notif.needRescope':
      'Cette fonction demande le scope « message ». Reconnecte-toi pour l’activer.',
  'profile.about': 'À propos',
  'profile.website': 'Site web',
  'profile.joined': 'Inscrit le {date}',
  'profile.gallery': 'Galerie',
  'profile.faves': 'Favoris',
  'profile.watchers': 'Abonnés',
  'profile.friends': 'Abonnements',
  'profile.me': 'Mon profil',
  'profile.empty': 'Profil indisponible.',
  'search.title': 'Rechercher un deviant',
  'search.hint': 'Nom du deviant',
  'search.empty': 'Aucun deviant trouvé.',
  'gallery.title': 'Galerie',
  'gallery.all': 'Tout',
  'gallery.empty': 'Galerie vide.',
  'settings.title': 'Réglages',
  'settings.appearance': 'Apparence',
  'settings.theme': 'Thème',
  'settings.system': 'Système',
  'settings.light': 'Clair',
  'settings.dark': 'Sombre',
  'settings.amoled': 'Noir AMOLED',
  'settings.amoledHint': 'Fond noir pur quand le thème sombre est actif',
  'settings.dynamic': 'Couleurs dynamiques (Material You)',
  'settings.accent': 'Couleur d’accent',
  'settings.layout': 'Affichage',
  'settings.columns': 'Colonnes de la grille',
  'settings.language': 'Langue',
  'settings.content': 'Contenu',
  'settings.mature': 'Afficher le contenu mature',
  'settings.matureWarning': 'Avertissement avant ouverture',
  'settings.data': 'Données',
  'settings.dataSaver': 'Économiseur de données',
  'settings.dataSaverHint': 'Miniatures légères, images chargées à la demande',
  'settings.offline': 'Cache hors-ligne',
  'settings.offlineHint': 'Garde les images vues pour les revoir sans réseau',
  'settings.clearCache': 'Vider le cache d’images',
  'settings.cacheCleared': 'Cache vidé',
  'settings.megabytes': '{size} Mo',
  'settings.navigation': 'Navigation',
  'settings.tabs': 'Onglets du bas',
  'settings.tabsHint': 'Choisis les sections affichées en bas de l’écran',
  'settings.privacy': 'Confidentialité',
  'settings.privacyMode': 'Mode privé',
  'settings.privacyHint':
      'Masque l’aperçu de l’app dans le sélecteur d’apps. Les captures '
          'd’écran restent possibles.',
  'settings.vault': 'Coffre-fort chiffré',
  'settings.vaultHint': 'Images gardées hors-ligne, invisibles pour la galerie',
  'settings.account': 'Compte',
  'about.title': 'À propos',
  'about.version': 'Version {version}',
  'about.source': 'Code source',
  'about.disclaimer':
      'Client non officiel, sans affiliation avec DeviantArt. Les œuvres '
          'restent la propriété de leurs auteurs.',
  'auth.cta': 'Se connecter avec DeviantArt',
  'auth.busy': 'Connexion…',
  'auth.pitch':
      'Un client Android non officiel pour DeviantArt, construit sur l’API publique.',
  'auth.privacy':
      'La connexion se fait dans une fenêtre intégrée à l’app, sans navigateur '
          'externe. La session est gardée chiffrée pour débloquer les fichiers '
          'réservés aux membres ; l’app ne voit jamais ton mot de passe.',
  'auth.webviewTitle': 'Connexion à DeviantArt',
  'auth.webviewHint':
      'Connexion intégrée à l’app. Aucune trace dans ton navigateur.',
  'auth.noClientId':
      'Aucun client id à la compilation.\nRebuild avec :\n'
          'flutter build apk --dart-define=DEVIANTART_CLIENT_ID=<id>',
};

const _en = <String, String>{
  'app.name': 'Devious',
  'nav.feed': 'Feed',
  'nav.tags': 'Tags',
  'nav.favorites': 'Favorites',
  'nav.subscriptions': 'Watching',
  'nav.notifications': 'Notifications',
  'nav.profile': 'Profile',
  'nav.gallery': 'My gallery',
  'nav.search': 'Deviants',
  'nav.settings': 'Settings',
  'nav.about': 'About',
  'nav.vault': 'Vault',
  'action.logout': 'Sign out',
  'action.retry': 'Retry',
  'action.cancel': 'Cancel',
  'action.close': 'Close',
  'action.copy': 'Copy link',
  'action.copied': 'Link copied',
  'action.open': 'Open on DeviantArt',
  'link.unavailable': 'Could not open this link in the app.',
  'state.loading': 'Loading…',
  'state.empty': 'Nothing here yet.',
  'state.offline': 'Can’t reach DeviantArt. Check your connection.',
  'state.newItems': '{n} new',
  'state.endOfFeed': 'End of feed',
  'state.unknown': 'unknown',
  'feed.home': 'Home',
  'feed.watched': 'Watching',
  'feed.newest': 'Newest',
  'feed.popular': 'Popular',
  'feed.daily': 'Daily',
  'filter.all': 'All',
  'filter.image': 'Art',
  'filter.literature': 'Literature',
  'filter.journal': 'Journal',
  'tag.hint': 'digital painting, cosplay, pixelart…',
  'tag.history': 'Recent searches',
  'tag.clear': 'Clear',
  'tag.empty': 'Search a tag to browse its deviations.',
  'tag.results': '#{tag} · {n} result(s)',
  'fav.title': 'Favorites',
  'fav.all': 'All',
  'fav.empty': 'No favorites here.',
  'fav.added': 'Added to favorites',
  'fav.removed': 'Removed from favorites',
  'fav.moveTo': 'Move to a folder',
  'detail.fave': 'Add to favorites',
  'detail.faved': 'Favorited',
  'detail.unfave': 'Remove from favorites',
  'detail.folder': 'Choose a folder',
  'detail.download': 'Download',
  'detail.downloadOriginal': 'Original',
  'detail.downloadWeb': 'Web version',
  'detail.share': 'Share',
  'detail.description': 'Description',
  'detail.lockedMedia': '{n} additional file(s) unavailable here',
  'detail.lockedMediaHint':
      'The web session could not unlock them. Sign in again and make sure '
          'your DeviantArt account shows mature content.',
  'detail.reconnect': 'Sign in again',
  'detail.comments': 'Comments',
  'detail.similar': 'More like this',
  'detail.mature': 'Sensitive content',
  'detail.matureBody': 'This deviation is marked mature. Show it anyway?',
  'detail.show': 'Show',
  'detail.noDownload': 'The artist does not allow downloads.',
  'detail.saved': 'Image saved to the gallery',
  'detail.noComments': 'No comments yet.',
  'detail.fullscreen': 'Full screen',
  'detail.published': 'Published {date}',
  'detail.downloadable': 'Downloadable',
  'detail.stackCount': '{index} / {total}',
  'detail.previous': 'Previous deviation',
  'detail.next': 'Next deviation',
  'vault.title': 'Vault',
  'vault.empty':
      'The vault is empty.\nUse “Keep offline” on a deviation to add an image.',
  'vault.hint':
      'Files are encrypted in the app’s private storage: the phone gallery '
          'and other apps cannot read them.',
  'vault.add': 'Keep offline',
  'vault.remove': 'Remove from vault',
  'vault.added': 'Saved to the encrypted vault',
  'vault.removed': 'Removed from the vault',
  'vault.clear': 'Empty the vault',
  'vault.clearConfirm': 'Permanently delete every image in the vault?',
  'vault.cleared': 'Vault emptied',
  'vault.error': 'Could not write to the encrypted vault.',
  'vault.unsupported': 'Videos cannot be kept offline.',
  'vault.view': 'View',
  'vault.savedAt': 'Saved {date}',
  'vault.count': '{n} image(s)',
  'video.unsupported': 'Video unavailable.',
  'video.fullscreen': 'Full screen',
  'action.delete': 'Delete',
  'action.confirm': 'Confirm',
  'subs.title': 'Watching',
  'subs.empty': 'You are not watching anyone yet.',
  'subs.watch': 'Watch',
  'subs.unwatch': 'Unwatch',
  'subs.watching': 'Watching',
  'subs.friends': '{n} watching',
  'subs.watchers': '{n} watchers',
  'notif.title': 'Notifications',
  'notif.comments': 'Comments',
  'notif.replies': 'Replies',
  'notif.activity': 'Activity',
  'notif.empty': 'No notifications.',
  'notif.needRescope':
      'This feature needs the “message” scope. Sign in again to enable it.',
  'profile.about': 'About',
  'profile.website': 'Website',
  'profile.joined': 'Joined {date}',
  'profile.gallery': 'Gallery',
  'profile.faves': 'Favorites',
  'profile.watchers': 'Watchers',
  'profile.friends': 'Watching',
  'profile.me': 'My profile',
  'profile.empty': 'Profile unavailable.',
  'search.title': 'Find a deviant',
  'search.hint': 'Deviant name',
  'search.empty': 'No deviant found.',
  'gallery.title': 'Gallery',
  'gallery.all': 'All',
  'gallery.empty': 'Empty gallery.',
  'settings.title': 'Settings',
  'settings.appearance': 'Appearance',
  'settings.theme': 'Theme',
  'settings.system': 'System',
  'settings.light': 'Light',
  'settings.dark': 'Dark',
  'settings.amoled': 'AMOLED black',
  'settings.amoledHint': 'Pure black background when dark theme is active',
  'settings.dynamic': 'Dynamic colors (Material You)',
  'settings.accent': 'Accent color',
  'settings.layout': 'Layout',
  'settings.columns': 'Grid columns',
  'settings.language': 'Language',
  'settings.content': 'Content',
  'settings.mature': 'Show mature content',
  'settings.matureWarning': 'Warning before opening',
  'settings.data': 'Data',
  'settings.dataSaver': 'Data saver',
  'settings.dataSaverHint': 'Light thumbnails, images loaded on demand',
  'settings.offline': 'Offline cache',
  'settings.offlineHint': 'Keep viewed images for offline browsing',
  'settings.clearCache': 'Clear image cache',
  'settings.cacheCleared': 'Cache cleared',
  'settings.megabytes': '{size} MB',
  'settings.navigation': 'Navigation',
  'settings.tabs': 'Bottom tabs',
  'settings.tabsHint': 'Pick the sections shown at the bottom of the screen',
  'settings.privacy': 'Privacy',
  'settings.privacyMode': 'Private mode',
  'settings.privacyHint':
      'Hides the app preview in the app switcher. Screenshots still work.',
  'settings.vault': 'Encrypted vault',
  'settings.vaultHint': 'Offline images the gallery cannot see',
  'settings.account': 'Account',
  'about.title': 'About',
  'about.version': 'Version {version}',
  'about.source': 'Source code',
  'about.disclaimer':
      'Unofficial client, not affiliated with DeviantArt. Artwork remains '
          'the property of its authors.',
  'auth.cta': 'Sign in with DeviantArt',
  'auth.busy': 'Signing in…',
  'auth.pitch':
      'An unofficial Android client for DeviantArt, built on the public API.',
  'auth.privacy':
      'Sign-in happens in a window inside the app, with no external browser. '
          'The session is kept encrypted to unlock members-only files; the app '
          'never sees your password.',
  'auth.webviewTitle': 'Sign in to DeviantArt',
  'auth.webviewHint':
      'Sign-in happens inside the app. Nothing is left in your browser.',
  'auth.noClientId':
      'No client id at build time.\nRebuild with:\n'
          'flutter build apk --dart-define=DEVIANTART_CLIENT_ID=<id>',
};
