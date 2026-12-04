import assert from 'node:assert/strict';
import test from 'node:test';

import en from '../src/languages/en.js';
import lt from '../src/languages/lt.js';
import { getLanguage, text } from '../src/languages/index.js';

// The menu language follows the TV's language list at call time.
function withTvLanguages(languages, run) {
  const original = Object.getOwnPropertyDescriptor(globalThis, 'navigator');
  Object.defineProperty(globalThis, 'navigator', {
    value: { languages },
    configurable: true
  });
  try {
    return run();
  } finally {
    if (original) {
      Object.defineProperty(globalThis, 'navigator', original);
    } else {
      delete globalThis.navigator;
    }
  }
}

test('Lithuanian translates every string the English menu has', () => {
  assert.deepEqual(Object.keys(lt).sort(), Object.keys(en).sort());
  for (const section of Object.keys(en)) {
    assert.deepEqual(
      Object.keys(lt[section]).sort(),
      Object.keys(en[section]).sort(),
      `section ${section} is out of step with English`
    );
    for (const [key, value] of Object.entries(lt[section])) {
      assert.equal(typeof value, 'string', `${section}.${key} is not a string`);
      assert.ok(value.trim().length > 0, `${section}.${key} is empty`);
    }
  }
});

test('a TV set to Lithuanian shows the Lithuanian menu', () => {
  withTvLanguages(['lt-LT', 'en-US'], () => {
    assert.equal(getLanguage(), 'lt');
    assert.equal(text('ui', 'adblock'), 'Blokuoti reklamas');
    assert.equal(text('sponsorBlock', 'skipping'), 'Praleidžiama:');
  });
});

test('a TV set to English keeps the English menu', () => {
  withTvLanguages(['en-GB'], () => {
    assert.equal(getLanguage(), 'en');
    assert.equal(text('ui', 'adblock'), 'Enable AdBlocking');
  });
});

test('a language without a translation falls back to English', () => {
  withTvLanguages(['lv-LV'], () => {
    assert.equal(getLanguage(), 'en');
    assert.equal(text('ui', 'adblock'), 'Enable AdBlocking');
  });
});

test('a string missing from every language comes back as its key', () => {
  withTvLanguages(['lt-LT'], () => {
    assert.equal(text('ui', 'noSuchString'), 'noSuchString');
  });
});
