# Devious

Client Android non officiel pour DeviantArt, en React Native / Expo, construit
sur l'API publique (OAuth 2.1 + PKCE, client « public » sans secret).

## Ce que fait l'app

- connexion OAuth 2.1 PKCE dans le navigateur (aucun mot de passe stocké) ;
- flux Accueil / Nouveautés / Populaires (`/browse/*`) en grille, pagination
  infinie et pull-to-refresh ;
- parcours par tag (`/browse/tags`) ;
- vue détaillée d'une deviation (`/deviation/{uuid}`) avec auteur, stats,
  catégorie et lien vers le site ;
- écran compte (`/user/whoami`) avec déconnexion.

**Pas encore là** (à traiter ensuite si besoin) : commentaires, notes,
notifications, favoris, upload/sta.sh, mode hors-ligne, réglage du contenu
mature.

## 1. Enregistrer l'application côté DeviantArt

1. Connecte-toi sur https://www.deviantart.com/studio/apps (« Applications &
   Keys ») et crée une application.
2. Choisis le type **Public** (mobile/natif, pas de `client_secret`).
3. Ajoute exactement cette redirect URI dans la whitelist :

   ```
   devious://oauth2redirect
   ```

   Elle est affichée dans l'écran « Mon compte » de l'app pour vérification.
4. Scopes nécessaires : `basic`, `browse`, `user`.

## 2. Renseigner le client id

Le `client_id` n'est pas un secret. Deux façons de le fournir :

- à la main dans `app.json` → `expo.extra.deviantartClientId` ;
- via la variable de dépôt `DEVIANTART_CLIENT_ID` (le workflow l'injecte).

## 3. Développer

```bash
npm install
npm start
```

⚠️ Expo Go ne peut pas recevoir le redirect `devious://…` : pour tester la
connexion, utilise un build de développement (`npx expo run:android` avec le
SDK Android installé) ou installe l'APK produit par la CI.

Vérifications locales (sans SDK Android) :

```bash
npm run typecheck
npm test        # PKCE (vecteur RFC 7636), parsing OAuth, résolution des URLs d'image
```

## 4. Compiler l'APK sur GitHub Actions

`android/` n'est pas versionné : il est généré par `expo prebuild` dans la CI,
puis Gradle produit l'APK, qui est signé et publié en artifact.

Secrets / variables à créer dans le dépôt :

| Nom | Type | Contenu |
| --- | --- | --- |
| `ANDROID_KEYSTORE_BASE64` | secret | keystore `.jks` encodé en base64 (une ligne) |
| `ANDROID_KEYSTORE_PASSWORD` | secret | mot de passe du keystore |
| `ANDROID_KEY_ALIAS` | secret | alias de la clé |
| `ANDROID_KEY_PASSWORD` | secret | mot de passe de la clé |
| `DEVIANTART_CLIENT_ID` | variable | client id OAuth |

Générer le keystore une seule fois :

```bash
KEYSTORE_PASSWORD='un-mot-de-passe-solide' ./scripts/generate-keystore.sh
```

Puis `Actions → Android APK → Run workflow`. L'APK signé est téléchargeable
dans l'artifact `devious-apk-<n>`.

Sans keystore configuré, la CI produit quand même un APK signé avec la clé de
debug (installable, mais pas publiable et non compatible avec les mises à jour
signées).

## Structure

```
src/app/                 routes Expo Router (écrans)
src/components/          carte et grille de deviations
src/lib/api.ts           appels /api/v1/oauth2
src/lib/auth.tsx         contexte d'authentification + refresh du jeton
src/lib/oauth.ts         PKCE, échange de code, refresh
src/lib/deviation-media.ts  URLs d'image (media baseUri/token + repli legacy)
src/lib/config.ts        client id, redirect URI, scopes
```

## Notes d'API

- Base : `https://www.deviantart.com/api/v1/oauth2`, `Authorization: Bearer …`.
- Les `deviationid` sont des UUID ; `encodeURIComponent` est appliqué au passage.
- Les images passent par l'objet `media` (`baseUri` + suffixe de transformation
  + `?token=`), avec repli sur `content` / `preview` / `thumbs` pour les vieilles
  deviations.
- Un `User-Agent` est envoyé sur chaque requête : l'API rejette les clients qui
  n'en envoient pas.
- Jetons : 1 h ; refresh token 3 mois.

## Licence et usage

Projet personnel, non affilié à DeviantArt. Le contenu affiché appartient à ses
auteurs ; l'usage de l'API est encadré par l'API License Agreement de
DeviantArt (attribution, rate limits, pas de redistribution du contenu).
