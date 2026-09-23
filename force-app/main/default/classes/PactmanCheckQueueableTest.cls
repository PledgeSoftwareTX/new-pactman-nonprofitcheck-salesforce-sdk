@IsTest
private class PactmanCheckQueueableTest {
    // A Queueable is serialized when it is enqueued, so the job runs against a
    // copy of the handler. Mutating instance state would be invisible to the
    // test that holds the original; statics survive the round trip.
    private static final List<PactmanBulkCheckResult> results = new List<PactmanBulkCheckResult>();
    private static final List<PactmanException> failures = new List<PactmanException>();

    private class Collector implements PactmanCheckQueueable.Handler {
        public void handle(PactmanBulkCheckResult result) {
            PactmanCheckQueueableTest.results.add(result);
        }

        public void handleFailure(PactmanException error) {
            PactmanCheckQueueableTest.failures.add(error);
        }
    }

    private static PactmanConfig config() {
        return new PactmanConfig().withEndpoint('https://pactman.example');
    }

    @IsTest
    static void runsABatchAndHandsBackTheResult() {
        Test.setMock(HttpCalloutMock.class, new PactmanFixtureMock().withOrganization('411787097'));

        Test.startTest();
        System.enqueueJob(
            new PactmanCheckQueueable(
                new List<String>{ '41-1787097', '99-6589560' },
                new Collector(),
                config()
            )
        );
        Test.stopTest();

        Assert.areEqual(1, results.size());
        Assert.areEqual(1, results[0].organizations.size());
        Assert.areEqual(new List<String>{ '996589560' }, results[0].notFoundEins);
        Assert.areEqual(0, failures.size());
    }

    @IsTest
    static void reportsAFailureRatherThanSwallowingIt() {
        Test.setMock(HttpCalloutMock.class, new PactmanFixtureMock().withStatus(500));

        Test.startTest();
        System.enqueueJob(
            new PactmanCheckQueueable(new List<String>{ '411787097' }, new Collector(), config())
        );
        Test.stopTest();

        Assert.areEqual(0, results.size());
        Assert.areEqual(1, failures.size());
        Assert.isInstanceOfType(failures[0], PactmanServerException.class);
    }

    @IsTest
    static void aRateLimitIsRescheduledRatherThanReportedAsAFailure() {
        Test.setMock(
            HttpCalloutMock.class,
            new PactmanFixtureMock().withStatus(429).withHeader('Retry-After', '120')
        );

        Test.startTest();
        System.enqueueJob(
            new PactmanCheckQueueable(new List<String>{ '411787097' }, new Collector(), config())
        );
        Test.stopTest();

        // Chaining is suppressed inside a test transaction, so the observable
        // outcome is that nothing was reported as a permanent failure.
        Assert.areEqual(0, results.size());
        Assert.areEqual(0, failures.size());
    }

    @IsTest
    static void requiresAHandler() {
        try {
            new PactmanCheckQueueable(new List<String>{ '411787097' }, null);
            Assert.fail('Expected a PactmanConfigurationException.');
        } catch (PactmanConfigurationException e) {
            Assert.areEqual('PactmanCheckQueueable requires a Handler.', e.getMessage());
        }
    }

    @IsTest
    static void anEmptyListIsANoOp() {

        Test.startTest();
        System.enqueueJob(new PactmanCheckQueueable(new List<String>(), new Collector(), config()));
        Test.stopTest();

        Assert.areEqual(0, results.size());
        Assert.areEqual(0, failures.size());
    }
}
