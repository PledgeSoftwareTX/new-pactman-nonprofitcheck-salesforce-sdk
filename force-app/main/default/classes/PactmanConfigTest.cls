@IsTest
private class PactmanConfigTest {
    @IsTest
    static void defaultsToThePackagedNamedCredential() {
        PactmanConfig config = new PactmanConfig();

        Assert.areEqual(PactmanConstants.DEFAULT_NAMED_CREDENTIAL, config.namedCredential);
        Assert.areEqual(PactmanConstants.DEFAULT_TIMEOUT_MS, config.timeoutMs);
        Assert.areEqual('callout:' + PactmanConstants.DEFAULT_NAMED_CREDENTIAL, config.resolvedEndpoint());
    }

    @IsTest
    static void anExplicitEndpointWinsOverTheNamedCredential() {
        PactmanConfig config = new PactmanConfig().withEndpoint('https://pactman.example/');

        Assert.areEqual('https://pactman.example', config.resolvedEndpoint(), 'Trailing slash trimmed.');
    }

    @IsTest
    static void refusesARelativeEndpoint() {
        try {
            new PactmanConfig().withEndpoint('pactman.example');
            Assert.fail('Expected a PactmanConfigurationException.');
        } catch (PactmanConfigurationException e) {
            Assert.areEqual(PactmanErrorCategory.CONFIGURATION, e.category);
            Assert.areEqual(PactmanErrorOrigin.LOCAL, e.origin);
        }
    }

    @IsTest
    static void refusesABlankNamedCredential() {
        try {
            new PactmanConfig().withNamedCredential('  ');
            Assert.fail('Expected a PactmanConfigurationException.');
        } catch (PactmanConfigurationException e) {
            Assert.areEqual('namedCredential cannot be blank.', e.getMessage());
        }
    }

    @IsTest
    static void refusesATimeoutThePlatformWouldReject() {
        try {
            new PactmanConfig().withTimeoutMs(PactmanConstants.MAX_TIMEOUT_MS + 1);
            Assert.fail('Expected a PactmanConfigurationException.');
        } catch (PactmanConfigurationException e) {
            Assert.isTrue(e.getMessage().contains('cannot exceed'), e.getMessage());
        }

        try {
            new PactmanConfig().withTimeoutMs(0);
            Assert.fail('Expected a PactmanConfigurationException.');
        } catch (PactmanConfigurationException e) {
            Assert.isTrue(e.getMessage().contains('positive'), e.getMessage());
        }
    }

    @IsTest
    static void authorizationCannotBeSetFromApex() {
        try {
            new PactmanConfig().withHeader('authorization', 'Bearer sk-test');
            Assert.fail('Expected a PactmanConfigurationException.');
        } catch (PactmanConfigurationException e) {
            Assert.isTrue(e.getMessage().contains('External Credential'), e.getMessage());
        }

        try {
            new PactmanRequestOptions().withHeader('Authorization', 'Bearer sk-test');
            Assert.fail('Expected a PactmanConfigurationException.');
        } catch (PactmanConfigurationException e) {
            Assert.isTrue(e.getMessage().contains('External Credential'), e.getMessage());
        }
    }

    @IsTest
    static void toMapCarriesNoCredential() {
        String logged = JSON.serialize(new PactmanConfig().withHeader('X-Team', 'grants').toMap());

        Assert.isFalse(logged.containsIgnoreCase('bearer'), logged);
        Assert.isTrue(logged.contains(PactmanConstants.DEFAULT_NAMED_CREDENTIAL), logged);
    }

    @IsTest
    static void optionsCarryTimeoutAndDedupe() {
        PactmanRequestOptions options = new PactmanRequestOptions().withTimeoutMs(5000).withDedupe(true);

        Assert.areEqual(5000, options.timeoutMs);
        Assert.isTrue(options.dedupe);
        Assert.isFalse(new PactmanRequestOptions().dedupe, 'Dedupe is off by default.');
    }
}
