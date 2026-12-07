/// <reference types="node" />
import assert from 'node:assert/strict';
import { test } from 'node:test';

import { deviationAspectRatio, deviationImageUrl } from './deviation-media.ts';
import type { Deviation } from './types.ts';

const base: Deviation = {
  deviationid: 'abc',
  title: 'Test',
  thumbs: [
    { src: 'https://cdn/small.jpg', width: 100, height: 100 },
    { src: 'https://cdn/large.jpg', width: 400, height: 300 },
  ],
};

test('préfère le plus grand thumb', () => {
  assert.equal(deviationImageUrl(base, 'thumb'), 'https://cdn/large.jpg');
});

test('utilise content pour la vue détaillée', () => {
  assert.equal(
    deviationImageUrl(
      {
        ...base,
        content: { src: 'https://cdn/full.jpg', width: 1600, height: 1200 },
      },
      'full',
    ),
    'https://cdn/full.jpg',
  );
});

test('construit l’URL media (baseUri + suffixe + token)', () => {
  const deviation: Deviation = {
    ...base,
    media: {
      baseUri: 'https://images-wixmp.example/customAPI/f/cc0/',
      prettyName: 'art-by-someone',
      token: ['tok-0', 'tok-1'],
      types: [
        { t: 'preview', c: '/v1/fill/w_414,h_414,strp/art-by-someone.jpg', w: 414, h: 414, r: 0 },
        { t: 'fullview', c: '/v1/fit/w_1920,h_1080/art-by-someone.jpg', w: 1920, h: 1080, r: 1 },
      ],
    },
  };

  assert.equal(
    deviationImageUrl(deviation, 'full'),
    'https://images-wixmp.example/customAPI/f/cc0//v1/fit/w_1920,h_1080/art-by-someone.jpg?token=tok-1',
  );
});

test('retombe sur preview quand media ne connaît pas fullview', () => {
  const deviation: Deviation = {
    ...base,
    media: {
      baseUri: 'https://images-wixmp.example/base',
      token: ['tok'],
      types: [{ t: 'preview', c: '/preview.jpg', w: 10, h: 10 }],
    },
  };

  assert.equal(
    deviationImageUrl(deviation, 'full'),
    'https://images-wixmp.example/base/preview.jpg?token=tok',
  );
});

test('accepte un token unique (non tableau)', () => {
  const deviation: Deviation = {
    ...base,
    media: {
      baseUri: 'https://img/base',
      token: 'solo',
      types: [{ t: 'fullview', c: '/f.jpg', w: 1, h: 1, r: 7 }],
    },
  };

  assert.equal(deviationImageUrl(deviation, 'full'), 'https://img/base/f.jpg?token=solo');
});

test('renvoie null quand aucune image n’est disponible', () => {
  assert.equal(
    deviationImageUrl({ deviationid: 'x', title: 'vide' }, 'full'),
    null,
  );
});

test('calcule un ratio à partir du premier thumb', () => {
  assert.equal(deviationAspectRatio(base), 1);
  assert.equal(deviationAspectRatio({ deviationid: 'y', title: 't' }), 1);
});
