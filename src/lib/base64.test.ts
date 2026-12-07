/// <reference types="node" />
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { test } from 'node:test';

import { base64ToBase64Url, bytesToBase64Url } from './base64.ts';

test('reproduit le vecteur de test PKCE de la RFC 7636 (appendice B)', () => {
  const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
  const digest = createHash('sha256').update(verifier, 'ascii').digest('base64');

  assert.equal(
    base64ToBase64Url(digest),
    'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
  );
});

test('bytesToBase64Url produit le même résultat que Buffer (sans padding)', () => {
  for (const length of [0, 1, 2, 3, 4, 5, 31, 32, 48]) {
    const bytes = new Uint8Array(length);
    for (let index = 0; index < length; index += 1) {
      bytes[index] = (index * 37 + 11) % 256;
    }

    assert.equal(
      bytesToBase64Url(bytes),
      Buffer.from(bytes).toString('base64url'),
      `longueur ${length}`,
    );
  }
});

test('base64ToBase64Url retire le padding et convertit l’alphabet URL', () => {
  assert.equal(base64ToBase64Url('ab+/'), 'ab-_');
  assert.equal(base64ToBase64Url('YQ=='), 'YQ');
});
