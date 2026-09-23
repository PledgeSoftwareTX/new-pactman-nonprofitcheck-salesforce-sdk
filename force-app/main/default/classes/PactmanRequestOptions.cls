/**
 * Per-request overrides.
 *
 * Apex has no named or optional parameters, so these are set fluently:
 *
 * ```
 * client.nonprofits.check('41-1787097', new pactman.PactmanRequestOptions().withTimeoutMs(5000));
 * ```
 */
global class PactmanRequestOptions {
    /** Overrides the client's timeout for this request, or `null` to inherit it. */
    global Integer timeoutMs { get; private set; }

    /**
     * Remove duplicate EINs before sending, keeping first-seen order.
     *
     * Applies to {@link PactmanNonprofits.checkBulk} only; ignored by a single check.
     * Off by default: duplicates are sent exactly as supplied, because each one
     * consumes quota and silently dropping them would misreport what was
     * checked.
     */
    global Boolean dedupe { get; private set; }

    private final Map<String, String> headers = new Map<String, String>();

    global PactmanRequestOptions() {
        this.dedupe = false;
    }

    /** Overrides the client's timeout for this request. */
    global PactmanRequestOptions withTimeoutMs(Integer ms) {
        if (ms == null || ms <= 0) {
            throw PactmanErrors.configuration('timeoutMs must be a positive number of milliseconds.');
        }

        if (ms > PactmanConstants.MAX_TIMEOUT_MS) {
            throw PactmanErrors.configuration(
                'timeoutMs cannot exceed ' + PactmanConstants.MAX_TIMEOUT_MS +
                    ' — Salesforce rejects a longer callout timeout. Received ' + ms + '.'
            );
        }

        this.timeoutMs = ms;
        return this;
    }

    /** Removes duplicate EINs before sending. Bulk only. */
    global PactmanRequestOptions withDedupe(Boolean dedupe) {
        this.dedupe = dedupe == true;
        return this;
    }

    /** Adds a header to this request. Cannot set `Authorization`. */
    global PactmanRequestOptions withHeader(String name, String value) {
        if (String.isBlank(name)) {
            throw PactmanErrors.configuration('A header name cannot be blank.');
        }

        if (name.equalsIgnoreCase('Authorization')) {
            throw PactmanErrors.configuration(
                'Authorization cannot be set from Apex. The API key belongs in the External ' +
                    'Credential behind the Named Credential.'
            );
        }

        headers.put(name, value);
        return this;
    }

    /** The headers set on this request. A copy. Package-internal. */
    public Map<String, String> headerMap() {
        return headers.clone();
    }
}
