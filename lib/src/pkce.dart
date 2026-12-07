import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Base64url sans padding, tel que l'exige la RFC 7636.
String base64UrlNoPadding(List<int> bytes) =>
    base64Url.encode(bytes).replaceAll('=', '');

/// Code verifier : 48 octets aléatoires → 64 caractères (RFC 7636 : 43–128).
String createCodeVerifier([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(48, (_) => rng.nextInt(256));
  return base64UrlNoPadding(bytes);
}

/// Valeur anti-CSRF renvoyée par le serveur au retour du redirect.
String createState([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  return base64UrlNoPadding(bytes);
}

/// `BASE64URL(SHA256(verifier))` — seule méthode acceptée par DeviantArt.
String codeChallenge(String verifier) =>
    base64UrlNoPadding(sha256.convert(utf8.encode(verifier)).bytes);
