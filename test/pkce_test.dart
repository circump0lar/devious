import 'package:devious/src/pkce.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reproduit le vecteur de test PKCE de la RFC 7636 (appendice B)', () {
    const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
    expect(
      codeChallenge(verifier),
      'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
    );
  });

  test('le code verifier respecte le format imposé', () {
    final verifier = createCodeVerifier();
    expect(verifier.length, inInclusiveRange(43, 128));
    expect(RegExp(r'^[A-Za-z0-9\-._~]+$').hasMatch(verifier), isTrue);
    expect(verifier.contains('='), isFalse);
  });

  test('deux verifiers générés diffèrent', () {
    expect(createCodeVerifier(), isNot(createCodeVerifier()));
  });

  test('base64UrlNoPadding ne produit ni +, ni /, ni =', () {
    final encoded = base64UrlNoPadding(List<int>.generate(64, (i) => i * 4 % 256));
    expect(encoded.contains('+'), isFalse);
    expect(encoded.contains('/'), isFalse);
    expect(encoded.contains('='), isFalse);
  });
}
