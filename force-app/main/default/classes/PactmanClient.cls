/**
 * The Pactman PactmanNonprofit Check Plus client.
 *
 * ```
 * pactman.PactmanClient client = new pactman.PactmanClient();
 * pactman.PactmanSingleCheckResult result = client.nonprofits.check('41-1787097');
 * System.debug(result.nonprofit.organization_name);
 * System.debug(result.checkCount);
 * ```
 *
 * The API key is not passed here and is not reachable from Apex — it lives in
 * the External Credential behind the Named Credential. See {@link PactmanConfig}.
 *
 * Callouts are illegal from a trigger and after DML in the same transaction,
 * which is where nonprofit verification usually needs to happen. Use
 * {@link PactmanCheckQueueable} from those contexts.
 */
global class PactmanClient {
    /** PactmanNonprofit lookups. */
    global PactmanNonprofits nonprofits { get; private set; }

    /** The resolved configuration. Contains no credential. */
    global PactmanConfig configuration { get; private set; }

    /** Builds a client on the packaged Named Credential and default timeout. */
    global PactmanClient() {
        this(new PactmanConfig());
    }

    /** Builds a client on an explicit configuration. */
    global PactmanClient(PactmanConfig configuration) {
        this.configuration = configuration == null ? new PactmanConfig() : configuration;
        this.nonprofits = new PactmanNonprofits(new PactmanTransport(this.configuration));
    }

    global override String toString() {
        return 'PactmanClient(' + configuration.resolvedEndpoint() + ')';
    }
}
