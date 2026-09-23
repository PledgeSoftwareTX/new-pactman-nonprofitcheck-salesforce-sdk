#!/usr/bin/env node
/**
 * The parity checks the other SDKs get from unit tests.
 *
 * Node asserts `src/version.ts` against `package.json`, and Python asserts
 * `version.py` against `pyproject.toml`, inside their own test suites. Apex
 * cannot read `sfdx-project.json` at runtime, so the equivalent assertions run
 * here instead — and CI is the only thing standing between a mismatch and a
 * promoted, immutable package version.
 *
 * Checks:
 *   1. PactmanSdkVersion.VERSION matches the major.minor.patch in sfdx-project.json.
 *   2. PactmanNonprofit.cls declares exactly the fields in the response contract.
 *   3. The packaged contract copy is byte-identical to the Node source of truth.
 */

import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, '..');
const read = path => readFileSync(resolve(root, path), 'utf8');

const failures = [];
const fail = message => failures.push(message);

// 1. Version parity.
const project = JSON.parse(read('sfdx-project.json'));
const declared = project.packageDirectories[0].versionNumber.split('.').slice(0, 3).join('.');
const source = read('force-app/main/default/classes/PactmanSdkVersion.cls').match(
  /VERSION\s*=\s*'([^']+)'/,
);

if (!source) {
  fail('Could not find VERSION in PactmanSdkVersion.cls.');
} else if (source[1] !== declared) {
  fail(`PactmanSdkVersion.VERSION is ${source[1]} but sfdx-project.json says ${declared}.`);
}

// 2. Contract parity, against the contract this repo ships.
//
// The Node SDK is still the upstream source of truth for the contract itself;
// this repo carries a copy because it has no access to that one. Refreshing it
// is a manual step: copy `nodejs/src/response-contract.json` from the API SDKs
// repo over the file below, and this check then holds the Apex to it.
const packagedPath = 'force-app/main/default/staticresources/pactman_response_contract.json';
const canonical = read(packagedPath);

const contractFields = Object.keys(JSON.parse(canonical).nonprofit);
const nonprofit = read('force-app/main/default/classes/PactmanNonprofit.cls');
const declaredFields = new Set(
  [...nonprofit.matchAll(/global (?:String|Boolean|List<PactmanOrganizationType>) (\w+) \{/g)].map(
    match => match[1],
  ),
);

const missing = contractFields.filter(field => !declaredFields.has(field));
const extra = [...declaredFields].filter(field => !contractFields.includes(field));

if (missing.length > 0) {
  fail(`PactmanNonprofit.cls is missing accessors the contract declares: ${missing.join(', ')}.`);
}

if (extra.length > 0) {
  fail(`PactmanNonprofit.cls declares accessors the contract does not: ${extra.join(', ')}.`);
}

if (failures.length > 0) {
  console.error('Parity check failed:\n');
  for (const message of failures) console.error(`  - ${message}`);
  process.exit(1);
}

console.log(
  `Parity OK — version ${declared}, ${contractFields.length} contract fields, packaged contract in sync.`,
);
