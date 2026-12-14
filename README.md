# Devious

Client Android non officiel pour DeviantArt, en Flutter (Material 3 / Material
You), construit sur l'API publique — OAuth 2.1 PKCE, client « public » sans
secret.

## Ce que fait l'app

- connexion OAuth 2.1 PKCE dans une **WebView interne** (aucun navigateur
  externe ; la WebView et son cache sont nettoyés en sortie, et les cookies de
  session d’authentification sont conservés chiffrés dans le Keystore pour
  débloquer les fichiers réservés aux comptes connectés) ;
- flux **Accueil**, Abonnements, Nouveautés, Populaires (`/browse/*`), grille
  paginée avec pull-to-refresh et bandeau de nouveautés ;
- parcours par tag (`/browse/tags`) avec historique local ;
- vue détaillée (`/deviation/{uuid}`) : auteur, stats, catégorie, favoris avec
  dossiers, retrait, similaires, commentaires, partage du lien, métadonnées ;
- **vidéos** : lecteur intégré (lecture/pause, scrub, son) et plein écran
  immersif ;
- **piles d'images** : navigation par pages entre les fichiers d'une
  publication multi-images ;
- **téléchargement** de l'original (`/deviation/download/{id}`) quand l'artiste
  l'autorise, ou de la version web, vers la galerie Android ;
- **galerie d'un artiste** (`/gallery/all`) et **Ma galerie**, favoris du
  compte, abonnements + watch/unwatch, notifications, profil, recherche de
  deviants ;
- **coffre-fort chiffré** (AES-GCM, clé dans le Keystore) pour garder des
  favoris hors-ligne hors de portée de la galerie système ;
- **mode AMOLED** (noir pur) et **mode privé** (aperçu masqué dans le
  sélecteur d'apps, captures d'écran toujours possibles) ;
- thème **Material You**, couleur d'accent, colonnes de grille, FR/EN,
  économiseur de données et cache hors-ligne.

**Limites connues** : l'API OAuth ne renvoie que le premier fichier d'une
publication multi-images ; les autres sont lus dans la page publique. Les
publications matures servent des aperçus flous aux clients anonymes : la
session web issue de la connexion est réutilisée pour obtenir les URLs nettes,
si le compte a l'affichage du contenu mature activé. Pas d'upload ni de Sta.sh.

## 1. Enregistrer l'application côté DeviantArt

1. https://www.deviantart.com/studio/apps → créer une application.
2. Type **Public** (mobile/natif, pas de `client_secret`).
3. Redirect URI à whitelister tel quel : `devious://oauth2redirect`
   (affiché aussi dans l'écran « Compte » de l'app).
4. Scopes : `basic`, `browse`, `user`, `collection`, `message`.

## 2. Fournir le client id

Il n'est pas secret, il est injecté à la compilation :

```bash
flutter build apk --release --dart-define=DEVIANTART_CLIENT_ID=<client_id>
```

En CI, il vient de la variable de dépôt `DEVIANTART_CLIENT_ID`.

## 3. Développer

```bash
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=DEVIANTART_CLIENT_ID=<client_id>
```

La WebView de connexion intercepte elle-même le redirect `devious://` : aucun
schéma n'est exposé aux autres navigateurs, et les cookies sont effacés après
la connexion.

## 4. Compiler l'APK sur GitHub Actions

`.github/workflows/android.yml`, aligné sur `prepahub` : un job `test`
(`flutter analyze` + `flutter test`) puis `build-android`, qui écrit
`android/key.properties` + `release.keystore` depuis les secrets et lance
`flutter build apk --release`. Un push sur `main` publie l'APK en artifact ; un
tag `v*` crée en plus une release GitHub avec l'APK.

Secrets / variables du dépôt :

| Nom | Type | Contenu |
| --- | --- | --- |
| `DEVIANTART_CLIENT_ID` | variable | client id OAuth |
| `ANDROID_KEYSTORE_BASE64` | secret | keystore `.jks` en base64 (une ligne) |
| `ANDROID_KEYSTORE_PASSWORD` | secret | mot de passe du keystore |
| `ANDROID_KEY_ALIAS` | secret | alias de la clé |
| `ANDROID_KEY_PASSWORD` | secret | mot de passe de la clé |

Génération du keystore (une seule fois, jamais commité) :

```bash
KEYSTORE_PASSWORD='un-mot-de-passe-solide' ./scripts/generate-keystore.sh
```

Sans keystore, la CI produit un APK signé avec la clé debug (installable, pas
publiable, incompatible avec des mises à jour signées par ta clé).

## Structure

```
lib/main.dart              app + thème (dynamic color + repli seed)
lib/src/app_scope.dart     API + auth accessibles aux routes
lib/src/api.dart           client /api/v1/oauth2
lib/src/auth.dart          PKCE, refresh, stockage des jetons
lib/src/pkce.dart          verifier / challenge (testé RFC 7636)
lib/src/media.dart         URLs d'image + vidéo (media + repli legacy)
lib/src/stack.dart         fichiers supplémentaires (additionalMedia)
lib/src/vault.dart         coffre local chiffré (AES-GCM)
lib/src/privacy.dart       masque du sélecteur d'apps
lib/src/screens/           flux, tags, détail, coffre, réglages, login
test/                      PKCE, parsing, piles, formatage
```

## Notes d'API

- Base : `https://www.deviantart.com/api/v1/oauth2`, `Authorization: Bearer …`.
- Les `deviationid` sont des UUID.
- Images : objet `media` (`baseUri` + suffixe + `?token=`), repli sur
  `content` / `preview` / `thumbs` pour les anciennes deviations.
- Un `User-Agent` est envoyé : l'API rejette les clients qui n'en envoient pas.
- Multi-images : `additionalMedia` dans la page publique ; l'API OAuth ne
  renvoie que le premier fichier.
- Jetons : 1 h ; refresh token 3 mois.

## Licence et usage

Projet personnel, non affilié à DeviantArt. Le contenu affiché appartient à ses
auteurs ; l'usage de l'API est encadré par l'API License Agreement de
DeviantArt (attribution, rate limits, pas de redistribution du contenu).
