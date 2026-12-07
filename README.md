# Devious

Client Android non officiel pour DeviantArt, en Flutter (Material 3 / Material
You), construit sur l'API publique — OAuth 2.1 PKCE, client « public » sans
secret.

## Ce que fait l'app

- connexion OAuth 2.1 PKCE dans le navigateur système (aucun mot de passe
  stocké, jetons dans le Keystore Android via `flutter_secure_storage`) ;
- flux **Abonnements** (deviants suivis), Accueil, Nouveautés, Populaires
  (`/browse/*`), grille paginée avec pull-to-refresh ;
- parcours par tag (`/browse/tags`) ;
- vue détaillée d'une deviation (`/deviation/{uuid}`) : auteur, stats,
  catégorie, ajout aux favoris (`/collections/fave`) et **téléchargement de
  l'original** (`/deviation/download/{id}`) quand l'artiste l'autorise ;
- **galerie d'un artiste** (`/gallery/all`) accessible depuis le détail, et
  « Ma galerie » depuis l'onglet Compte ;
- écran compte (`/user/whoami`) et déconnexion ;
- thème **Material You** : couleurs dynamiques du fond d'écran sur Android 12+,
  repli sur un vert DeviantArt sinon.

**Pas encore là** : commentaires, notes/messages, notifications, retrait d'un
favori (l'API v1 n'expose que l'ajout), upload/sta.sh, mode hors-ligne.

## 1. Enregistrer l'application côté DeviantArt

1. https://www.deviantart.com/studio/apps → créer une application.
2. Type **Public** (mobile/natif, pas de `client_secret`).
3. Redirect URI à whitelister tel quel : `devious://oauth2redirect`
   (affiché aussi dans l'écran « Compte » de l'app).
4. Scopes : `basic`, `browse`, `user`, `collection`.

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

Sur un appareil, le redirect `devious://` est capté par
`CallbackActivity` (déclaré dans `android/app/src/main/AndroidManifest.xml`).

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
lib/src/media.dart         URLs d'image (media + repli legacy)
lib/src/screens/           flux, tags, détail, compte, login
test/                      PKCE, parsing des deviations, formatage
```

## Notes d'API

- Base : `https://www.deviantart.com/api/v1/oauth2`, `Authorization: Bearer …`.
- Les `deviationid` sont des UUID.
- Images : objet `media` (`baseUri` + suffixe + `?token=`), repli sur
  `content` / `preview` / `thumbs` pour les anciennes deviations.
- Un `User-Agent` est envoyé : l'API rejette les clients qui n'en envoient pas.
- Jetons : 1 h ; refresh token 3 mois.

## Licence et usage

Projet personnel, non affilié à DeviantArt. Le contenu affiché appartient à ses
auteurs ; l'usage de l'API est encadré par l'API License Agreement de
DeviantArt (attribution, rate limits, pas de redistribution du contenu).
