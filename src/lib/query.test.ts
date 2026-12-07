/// <reference types="node" />
import assert from 'node:assert/strict';
import { test } from 'node:test';

import { buildQueryString, parseUrlParams } from './query.ts';

test('buildQueryString encode et ignore les valeurs vides', () => {
  assert.equal(
    buildQueryString({
      response_type: 'code',
      scope: 'basic browse',
      offset: 0,
      limit: 24,
      empty: '',
      missing: undefined,
      nul: null,
    }),
    'response_type=code&scope=basic%20browse&offset=0&limit=24',
  );
});

test('parseUrlParams lit la query string d’un deep link', () => {
  assert.deepEqual(
    parseUrlParams('devious://oauth2redirect?code=abc123&state=xyz'),
    { code: 'abc123', state: 'xyz' },
  );
});

test('parseUrlParams lit aussi un fragment', () => {
  assert.deepEqual(
    parseUrlParams('devious://oauth2redirect#access_token=tok&token_type=bearer'),
    { access_token: 'tok', token_type: 'bearer' },
  );
});

test('parseUrlParams gère les erreurs OAuth et le décodage', () => {
  assert.deepEqual(
    parseUrlParams(
      'devious://oauth2redirect?error=access_denied&error_description=refus%C3%A9+par+l%27utilisateur',
    ),
    { error: 'access_denied', error_description: "refusé par l'utilisateur" },
  );
});

test('parseUrlParams renvoie un objet vide sans paramètres', () => {
  assert.deepEqual(parseUrlParams('devious://oauth2redirect'), {});
});
