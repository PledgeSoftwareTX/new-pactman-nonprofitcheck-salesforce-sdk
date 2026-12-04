# Pactman Nonprofit Check Plus — Salesforce (Apex)

Official Salesforce client for the **Pactman Nonprofit Check Plus API**: look up
US nonprofits by EIN and read the IRS and OFAC findings behind the result.

Distributed as **source, not as a package**. There is no AppExchange listing and
no install URL — you clone this repository and deploy the Apex into your own org,
where it becomes ordinary Apex that you own and can read.

> **Verified.** Every class compiles against Salesforce's own compiler, and the
> full suite — 107 tests — passes at 91% org-wide coverage.

---

## Install

```bash
git clone https://github.com/PledgeSoftwareTX/new-pactman-nonprofitcheck-salesforce-sdk.git
cd new-pactman-nonprofitcheck-salesforce-sdk
sf project deploy start --source-dir force-app --target-org <your-org>
```

`--source-dir force-app` matters. It deploys the SDK and nothing else;
`examples-app/` holds 41 example classes that belong in a sandbox, not in
production.

Salesforce requires **75% code coverage** to deploy Apex into a production org.
This SDK ships its own tests and covers 91%, so it clears that bar on its own —
but the tests run in *your* org during the deploy, alongside your own.

### Two things to set up afterwards

**1. Put the API key in the External Credential.** The SDK ships a Named
Credential (`Pactman_Nonprofit_Check`) backed by an External Credential
(`Pactman_API_Key`). In Setup → Named Credentials → External Credentials, open
`Pactman API Key`, add a Principal named `PactmanPrincipal`, and set its `ApiKey`
authentication parameter to your key.

**2. Assign the permission set.** `Pactman Nonprofit Check User` grants the Apex
classes and the credential principal the callout authenticates as. Without it,
callouts fail with a 401 even though the key is correct.

The key never appears in Apex. It is stored encrypted by the platform and
injected into the `Authorization` header at callout time, which is why this SDK
has no `apiKey` option and why it cannot leak through a debug log or a
serialized client.

### On the class names

Every class is prefixed `Pactman` — `PactmanClient`, `PactmanConfig`,
`PactmanErrors`. That is not a style choice. A managed package gets a namespace
that keeps its classes separate from yours; source you deploy yourself does not.
Without the prefix, a class named `Client` or `Config` would collide with one
your org already has and the deploy would simply fail.

## Quickstart

```apex
PactmanClient client = new PactmanClient();
PactmanSingleCheckResult result = client.nonprofits.check('41-1787097');

System.debug(result.nonprofit.organization_name);
System.debug(result.nonprofit.pub78_verified);
System.debug(result.checkCount);   // checks consumed this billing cycle
```

Field names mirror the wire format exactly, so what you read in the Pactman API
reference is what you access in code. That is why the accessors are `snake_case`
rather than Apex's usual camelCase — there is no rename table to keep in sync,
and `nonprofit.get('a_field_we_add_next_quarter')` keeps working without you
redeploying anything.

Ask `has()` when the difference between "the API returned null" and "the API did
not return this field" matters. It usually does:

```apex
if (result.nonprofit.has('ofac_status')) {
    // The API has an OFAC opinion, even if it is null.
}
```

`ofac_status` is prose, not a flag. Read it or show it to a reviewer; do not
pattern-match it into a boolean.

### Grouped source views

```apex
PactmanPub78Source pub78 = PactmanSources.getPub78(result.nonprofit);
PactmanBmfSource   bmf   = PactmanSources.getBmf(result.nonprofit);
```

These are projections, not derivations — every key is copied 1:1 from a field the
API returned. `null` means the API returned nothing at all for that source, which
is not the same as `pub78_verified == false`.

## Bulk

Up to 50 EINs per request. The API matches by set membership, so the response is
not ordered to match your input and a repeated EIN comes back once — index by
EIN rather than pairing positionally.

```apex
PactmanBulkCheckResult result = client.nonprofits.checkBulk(eins);

Map<String, PactmanNonprofit> found = result.byEin();
System.debug(result.notFoundEins);   // 200, not an error
```

Batches are not split automatically — silently chunking would misreport how much
quota a call consumed. Split explicitly with `PactmanEin.chunk(eins)`, and see
the governor limits below before you loop over the batches.

## Running checks from a trigger

Callouts are illegal from a trigger and after DML in the same transaction, which
is exactly where verification usually belongs. Use the Queueable:

```apex
public class VerifyAccounts implements PactmanCheckQueueable.Handler {
    public void handle(PactmanBulkCheckResult result) { /* write results back */ }
    public void handleFailure(PactmanException error) {
        System.debug(PactmanErrors.toMap(error));
    }
}

System.enqueueJob(new PactmanCheckQueueable(eins, new VerifyAccounts()));
```

It batches at 50, chains itself until the list is done, and re-enqueues with a
delay when the API rate-limits — the only real backoff Apex offers.

## Errors

Every failure is a `PactmanException` carrying a stable category and an origin.
Branch on the type or the category, never on message text.

```apex
try {
    client.nonprofits.check(ein);
} catch (PactmanValidationException e) {
    // Local. No callout was made; e.issues names each bad value by index.
} catch (PactmanRateLimitException e) {
    // e.retryAfterSeconds, when the server sent one.
} catch (PactmanException e) {
    System.debug(PactmanErrors.toMap(e));
}
```

`PactmanErrors.wireValue(e.category)` returns the same string the Node, Python
and PHP SDKs log for the same failure — `bad_request`, `rate_limit`, and so on.

## Testing your own code

Apex forbids callouts in tests, so the SDK ships a mock that reproduces the real
API's response shapes:

```apex
@IsTest
static void verifiesAKnownNonprofit() {
    Test.setMock(HttpCalloutMock.class,
        new PactmanFixtureMock().withOrganization('41-1787097'));

    Test.startTest();
    PactmanSingleCheckResult result = new PactmanClient().nonprofits.check('41-1787097');
    Test.stopTest();

    Assert.areEqual('411787097', result.nonprofit.ein);
}
```

Seed the EINs your test expects to resolve; an unseeded EIN comes back as a 404
for a single check and in `notFoundEins` for a bulk check, exactly as the live
API reports it. `withStatus(429).withHeader('Retry-After', '30')` reproduces a
rate limit, and `withBody(...)` lets you test a malformed response.

## How this SDK differs from the others

Four places where Apex forced a real divergence, rather than a stylistic one.

**No `apiKey` option.** The other SDKs take the key as a constructor argument
and work to keep it out of logs. Salesforce already has an encrypted,
admin-managed store, so the key lives there and Apex never sees it.

**No exponential backoff.** Apex has no sleep primitive, and a busy-wait loop
burns the 10-second synchronous CPU limit and takes the transaction down. So:
a callout that returns no response at all is retried once, immediately, for a
single check and a bulk check alike, as the other SDKs retry a transport failure
on either endpoint; timeouts and HTTP errors are never retried in-transaction.
`Retry-After` is surfaced on the exception, and `PactmanCheckQueueable` is where
real backoff happens.

**No client-side rate limiter.** `maxRequestsPerSecond` in the other SDKs is
implemented with sleep. Rather than ship a version that does not throttle, it is
omitted.

**Map-backed models.** `JSON.deserialize` into a typed Apex class rejects
attributes the class does not declare, and production already omits fields the
contract lists. So responses are decoded untyped and read through typed
accessors over the raw map — the same forward-compatibility the Node SDK gets
from an index signature.

## Governor limits

- **100 callouts per transaction**, and **120 seconds of cumulative callout
  time**. The timeout is what usually binds first. The SDK refuses to send with
  a clear message when the budget is exhausted, rather than letting a bare
  governor limit surface.
- **A single callout is capped at 120 seconds**, so `withTimeoutMs` refuses
  anything higher up front.
- **Queueable chaining** is one job deep per transaction;
  `PactmanCheckQueueable` reports a failure rather than silently dropping EINs
  when it cannot enqueue.

For volumes beyond a few thousand EINs, drive `checkBulk` from Batch Apex with
`Database.AllowsCallouts` rather than chaining Queueables.

## Examples

Thirty worked examples live in [`examples-app/`](./examples-app), matching
`ex-01` – `ex-30` in the Node, Python, Go, Java and .NET SDKs: client setup,
every source on a record, each error category, bulk semantics and five
end-to-end workflows. [`examples-app/README.md`](./examples-app/README.md) lists
what each one demonstrates.

They are Apex test classes, because `Test.setMock` is the only context in which
a revoked exemption, an OFAC match or an HTTP 429 can be produced on demand — so
every example asserts what it claims, and the whole set runs on every push.

Deploy them to a sandbox or developer org to read them run:

```bash
sf project deploy start --target-org <your-dev-org>
sf apex run test --target-org <your-dev-org> --test-level RunLocalTests \
  --result-format human --wait 20
```

Four of them reach different conclusions from their counterparts elsewhere,
because the platform leaves no choice — no readable credential (EX-01), no
sleep (EX-22, EX-23) and no cancellation (EX-24). Those are the ones to read
first if you already know another Pactman SDK.

## Development

```bash
npm install
sf org login web --alias pactman-dev
sf project deploy start --target-org pactman-dev
sf apex run test --target-org pactman-dev --test-level RunLocalTests \
  --code-coverage --result-format human
npm run check
```

A free Developer Edition org is enough. Nothing here needs a Dev Hub, a scratch
org or a Salesforce partner account — the org is a compiler and a test bench,
and deleting it would not affect anyone using this SDK.

`npm run check` runs two things that need no org at all:

- `scripts/check-parity.mjs` — the equivalent of the version and contract tests
  the other SDKs run in-process. Apex cannot read `sfdx-project.json` at
  runtime, so the assertions that `PactmanSdkVersion.VERSION` matches the
  declared version and that `PactmanNonprofit.cls` declares exactly the
  contract's fields live here instead.
- `scripts/check-apex.mjs` — parses every `.cls` with the Apex grammar and
  resolves every `Type.member` reference in the examples against what the SDK
  actually declares. An org is the only real Apex compiler; this is the part of
  it that runs in four seconds. It is what catches a method named after a
  reserved word, which reads perfectly and does not parse.

`namespace` in `sfdx-project.json` is empty and stays that way. This SDK is not
packaged, so there is no namespace to register — the `Pactman` class prefix does
that job instead. `versionNumber` in the same file is the version source of
truth; `check-parity.mjs` holds `PactmanSdkVersion` to it.

The response contract in
`force-app/main/default/staticresources/pactman_response_contract.json` is a copy.
The Node SDK is upstream for it, so refreshing it is a manual step: copy
`nodejs/src/response-contract.json` from the API SDKs repository over it and run
`npm run check`.

## Other links

[Migrate an Apex GuideStar charity check to Pactman](https://pactman.org/blog/16558/migrate-an-apex-guidestar-charity-check-to-pactman/)

## License

MIT — see [LICENSE](./LICENSE).
