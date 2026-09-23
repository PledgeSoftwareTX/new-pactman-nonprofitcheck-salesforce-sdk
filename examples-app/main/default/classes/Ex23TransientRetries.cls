/**
 * EX-23 — What gets retried, and what never does.
 *
 * The other Pactman SDKs retry transient failures with jittered backoff, on a
 * single check and a bulk check alike. Apex cannot sleep, so this SDK retries
 * exactly one thing: a callout that produced no response at all, once,
 * immediately — for either endpoint.
 *
 * Everything else is surfaced.
 */
@IsTest
private class Ex23TransientRetries {
    /** Fails every callout with a lost response, and counts the attempts. */
    private class LostResponseMock implements HttpCalloutMock {
        public Integer attempts = 0;

        public HttpResponse respond(HttpRequest request) {
            attempts++;

            throw new CalloutException('Unable to tunnel through proxy');
        }
    }

    @IsTest
    static void retriesALostResponseOnceForEitherEndpoint() {
        ExampleOutput.heading('A GET with no response is retried once');

        LostResponseMock lostGet = new LostResponseMock();
        Test.setMock(HttpCalloutMock.class, lostGet);

        Test.startTest();

        try {
            ExampleApiMock.client().nonprofits.check(ExampleFixtures.PUBLIC_CHARITY);
            Assert.fail('Expected the callout to produce no response.');
        } catch (PactmanNetworkException e) {
            ExampleOutput.field('exception', 'PactmanNetworkException');
            ExampleOutput.field('category', PactmanErrors.wireValue(e.category));
            ExampleOutput.field('origin', PactmanErrors.wireValue(e.origin));
            ExampleOutput.field('attempts', e.attempts);
            ExampleOutput.field('callouts made', lostGet.attempts);

            Assert.areEqual(PactmanErrorCategory.NETWORK, e.category);
            Assert.areEqual(PactmanErrorOrigin.LOCAL, e.origin);
            Assert.areEqual(2, e.attempts, 'One attempt, then one immediate retry.');
            Assert.areEqual(2, lostGet.attempts);
        }

        ExampleOutput.heading('A POST with no response is retried once too');

        LostResponseMock lostPost = new LostResponseMock();
        Test.setMock(HttpCalloutMock.class, lostPost);

        try {
            ExampleApiMock.client()
                .nonprofits.checkBulk(new List<String>{ ExampleFixtures.PUBLIC_CHARITY });
            Assert.fail('Expected the callout to produce no response.');
        } catch (PactmanNetworkException e) {
            ExampleOutput.field('attempts', e.attempts);
            ExampleOutput.field('callouts made', lostPost.attempts);

            Assert.areEqual(2, e.attempts, 'One attempt, then one immediate retry, as for a GET.');
            Assert.areEqual(2, lostPost.attempts);
        }

        ExampleOutput.heading('An HTTP error is never retried');

        ExampleApiMock api = new ExampleApiMock();
        Test.setMock(HttpCalloutMock.class, api);

        try {
            ExampleApiMock.client().nonprofits.check(ExampleFixtures.CONTROL_RATE_LIMITED);
            Assert.fail('Expected a rate limit.');
        } catch (PactmanRateLimitException e) {
            ExampleOutput.field('status', e.status);
            ExampleOutput.field('attempts', e.attempts);
            ExampleOutput.field('callouts made', api.requests);

            Assert.areEqual(1, e.attempts);
            Assert.areEqual(1, api.requests);
        }

        Test.stopTest();

        ExampleOutput.note(
            'Retried: a callout that produced no HTTP response, once, immediately.\n' +
            'Never retried: a timeout, and every HTTP status including 429 and 503.\n\n' +
            'The reason is the transaction. A timeout has already spent its share of the\n' +
            '120-second cumulative callout budget, and an HTTP error cannot be waited out\n' +
            'without sleep.\n\n' +
            'What you get instead is Retry-After on the exception and PactmanCheckQueueable to\n' +
            'act on it. That is a real, working backoff - it is just asynchronous, which\n' +
            'is the only kind Apex has.'
        );
    }
}
