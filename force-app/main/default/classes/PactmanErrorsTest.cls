/**
 * Pins the error taxonomy.
 *
 * The wire strings are derived from the enum constant names, so this test is
 * what makes renaming a constant a deliberate, failing change rather than a
 * silent break of parity with the Node, Python and PHP SDKs.
 */
@IsTest
private class PactmanErrorsTest {
    @IsTest
    static void categoryWireValuesMatchTheOtherSdks() {
        Assert.areEqual('configuration', PactmanErrors.wireValue(PactmanErrorCategory.CONFIGURATION));
        Assert.areEqual('validation', PactmanErrors.wireValue(PactmanErrorCategory.VALIDATION));
        Assert.areEqual('authentication', PactmanErrors.wireValue(PactmanErrorCategory.AUTHENTICATION));
        Assert.areEqual('authorization', PactmanErrors.wireValue(PactmanErrorCategory.AUTHORIZATION));
        Assert.areEqual('bad_request', PactmanErrors.wireValue(PactmanErrorCategory.BAD_REQUEST));
        Assert.areEqual('not_found', PactmanErrors.wireValue(PactmanErrorCategory.NOT_FOUND));
        Assert.areEqual('rate_limit', PactmanErrors.wireValue(PactmanErrorCategory.RATE_LIMIT));
        Assert.areEqual('server', PactmanErrors.wireValue(PactmanErrorCategory.SERVER));
        Assert.areEqual('timeout', PactmanErrors.wireValue(PactmanErrorCategory.TIMEOUT));
        Assert.areEqual('network', PactmanErrors.wireValue(PactmanErrorCategory.NETWORK));
        Assert.areEqual('api', PactmanErrors.wireValue(PactmanErrorCategory.API));
        Assert.areEqual(11, PactmanErrorCategory.values().size(), 'A category was added or removed.');
    }

    @IsTest
    static void originWireValuesMatchTheOtherSdks() {
        Assert.areEqual('local', PactmanErrors.wireValue(PactmanErrorOrigin.LOCAL));
        Assert.areEqual('api', PactmanErrors.wireValue(PactmanErrorOrigin.API));
        Assert.areEqual(2, PactmanErrorOrigin.values().size());
    }

    @IsTest
    static void statusMapsToTheMatchingSubclass() {
        Assert.isInstanceOfType(build(400), PactmanBadRequestException.class);
        Assert.isInstanceOfType(build(401), PactmanAuthenticationException.class);
        Assert.isInstanceOfType(build(403), PactmanAuthorizationException.class);
        Assert.isInstanceOfType(build(404), PactmanNotFoundException.class);
        Assert.isInstanceOfType(build(429), PactmanRateLimitException.class);
        Assert.isInstanceOfType(build(500), PactmanServerException.class);
        Assert.isInstanceOfType(build(503), PactmanServerException.class);
        Assert.isInstanceOfType(build(418), PactmanApiException.class);
    }

    @IsTest
    static void categoriesFollowTheStatus() {
        Assert.areEqual(PactmanErrorCategory.BAD_REQUEST, build(400).category);
        Assert.areEqual(PactmanErrorCategory.RATE_LIMIT, build(429).category);
        Assert.areEqual(PactmanErrorCategory.SERVER, build(500).category);
        Assert.areEqual(PactmanErrorCategory.API, build(418).category);
        Assert.areEqual(PactmanErrorOrigin.API, build(400).origin);
    }

    @IsTest
    static void fallsBackToADefaultMessagePerStatus() {
        Assert.areEqual('The Pactman API key was rejected.', build(401).getMessage());
        Assert.areEqual('No matching record was found.', build(404).getMessage());
        Assert.areEqual('The Pactman API rate limit was exceeded.', build(429).getMessage());
        Assert.areEqual(
            'The Pactman API returned a server error (HTTP 502).',
            build(502).getMessage()
        );
    }

    @IsTest
    static void prefersTheApiMessageWhenThereIsOne() {
        PactmanApiErrorInit details = new PactmanApiErrorInit();
        details.status = 400;
        details.apiMessage = '  EIN 12 is malformed.  ';

        Assert.areEqual('EIN 12 is malformed.', PactmanErrors.fromStatus(details).getMessage());
    }

    @IsTest
    static void toMapCarriesTheCategoryAndSubclassDetail() {
        PactmanApiErrorInit details = new PactmanApiErrorInit();
        details.status = 429;
        details.requestId = 'req-1';
        details.retryAfterSeconds = 30;
        details.attempts = 2;

        Map<String, Object> logged = PactmanErrors.toMap(PactmanErrors.fromStatus(details));

        Assert.areEqual('rate_limit', logged.get('category'));
        Assert.areEqual('api', logged.get('origin'));
        Assert.areEqual(429, logged.get('status'));
        Assert.areEqual('req-1', logged.get('requestId'));
        Assert.areEqual(30, ((Decimal) logged.get('retryAfterSeconds')).intValue());
        Assert.areEqual(2, logged.get('attempts'));
    }

    @IsTest
    static void toMapCarriesValidationIssues() {
        PactmanValidationException e = PactmanErrors.validation(
            'bad',
            new List<PactmanValidationIssue>{ new PactmanValidationIssue('EIN at index 0 is empty.', 0, '') }
        );

        Map<String, Object> logged = PactmanErrors.toMap(e);

        Assert.areEqual('validation', logged.get('category'));
        Assert.areEqual('local', logged.get('origin'));
        Assert.areEqual(1, ((List<Map<String, Object>>) logged.get('issues')).size());
    }

    @IsTest
    static void toMapNeverMentionsACredential() {
        String logged = JSON.serialize(PactmanErrors.toMap(build(401)));

        Assert.isFalse(logged.containsIgnoreCase('authorization'), logged);
        Assert.isFalse(logged.containsIgnoreCase('bearer'), logged);
        Assert.isFalse(logged.containsIgnoreCase('apikey'), logged);
    }

    private static PactmanApiException build(Integer status) {
        PactmanApiErrorInit details = new PactmanApiErrorInit();
        details.status = status;
        return PactmanErrors.fromStatus(details);
    }
}
