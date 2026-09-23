/** PactmanNonprofit lookups. Reached through {@link PactmanClient.nonprofits}. */
global class PactmanNonprofits {
    private final PactmanTransport sender;

    /** Package-internal: built by {@link PactmanClient}. */
    public PactmanNonprofits(PactmanTransport sender) {
        this.sender = sender;
    }

    /**
     * Checks a single nonprofit by EIN.
     *
     * The EIN is normalized and validated locally first; a malformed EIN throws
     * {@link PactmanValidationException} without making a callout.
     *
     * ```
     * pactman.PactmanSingleCheckResult result = client.nonprofits.check('41-1787097');
     * System.debug(result.nonprofit.organization_name);
     * ```
     *
     * @throws PactmanValidationException if the EIN is malformed. Nothing is sent.
     * @throws PactmanException for any other failure.
     */
    global PactmanSingleCheckResult check(String einValue) {
        return check(einValue, null);
    }

    /** Checks a single nonprofit by EIN, with per-request overrides. */
    global PactmanSingleCheckResult check(String einValue, PactmanRequestOptions options) {
        String path = PactmanConstants.SINGLE_CHECK_PATH.replace(
            '{ein}',
            EncodingUtil.urlEncode(PactmanEin.normalize(einValue), 'UTF-8')
        );

        PactmanTransportResponse response = sender.send('GET', path, null, options);
        Map<String, Object> envelope = response.envelopeOrEmpty();

        return new PactmanSingleCheckResult(
            checkCount(envelope),
            timeTakenMs(envelope),
            PactmanTransport.normalizeApiErrors(envelope.get('errors')),
            response.requestId,
            response.status,
            response.raw,
            extractNonprofit(envelope.get('data'))
        );
    }

    /**
     * Checks up to {@link PactmanConstants.MAX_BULK_EINS} nonprofits in one request.
     *
     * Every EIN is normalized and validated before anything is sent; if any one
     * fails, the whole call throws {@link PactmanValidationException} identifying the
     * offending index, and no callout is made. EINs are sent in the order
     * supplied and duplicates are kept unless `dedupe` is set — but the API
     * matches by set membership, so the response is not ordered to match and a
     * repeated EIN comes back once. Index `organizations` by EIN with
     * {@link PactmanBulkCheckResult.byEin} rather than pairing positionally.
     *
     * EINs the API has no record for are not an error: they arrive as HTTP 200
     * with the missing values in `notFoundEins`.
     *
     * This does not chunk automatically — see {@link PactmanEin.chunk}, and remember
     * that a transaction is capped at 100 callouts and 120 seconds of
     * cumulative callout time.
     *
     * @throws PactmanValidationException if the batch is empty, over the limit, or
     *     contains a malformed EIN. Nothing is sent.
     * @throws PactmanException for any other failure.
     */
    global PactmanBulkCheckResult checkBulk(List<String> eins) {
        return checkBulk(eins, null);
    }

    /** Checks a batch of nonprofits, with per-request overrides. */
    global PactmanBulkCheckResult checkBulk(List<String> eins, PactmanRequestOptions options) {
        List<String> payload = buildPayload(eins, options != null && options.dedupe == true);

        PactmanTransportResponse response = sender.send('POST', PactmanConstants.BULK_CHECK_PATH, payload, options);
        Map<String, Object> envelope = response.envelopeOrEmpty();
        List<PactmanApiErrorDetail> errors = PactmanTransport.normalizeApiErrors(envelope.get('errors'));

        return new PactmanBulkCheckResult(
            checkCount(envelope),
            timeTakenMs(envelope),
            errors,
            response.requestId,
            response.status,
            response.raw,
            extractOrganizations(envelope.get('data')),
            extractNotFoundEins(errors)
        );
    }

    private List<String> buildPayload(List<String> eins, Boolean dedupe) {
        if (eins == null || eins.isEmpty()) {
            throw PactmanErrors.validation('checkBulk requires at least one EIN.', null);
        }

        List<String> normalized = PactmanEin.normalizeMany(eins);
        List<String> payload = normalized;

        if (dedupe) {
            payload = new List<String>();
            Set<String> seen = new Set<String>();

            for (String ein : normalized) {
                if (seen.add(ein)) {
                    payload.add(ein);
                }
            }
        }

        if (payload.size() > PactmanConstants.MAX_BULK_EINS) {
            throw PactmanErrors.validation(
                'checkBulk accepts at most ' + PactmanConstants.MAX_BULK_EINS +
                    ' EINs per request, received ' + payload.size() +
                    '. Split the input into batches with PactmanEin.chunk; this SDK does not chunk automatically.',
                null
            );
        }

        return payload;
    }

    private Integer checkCount(Map<String, Object> envelope) {
        return PactmanDataObject.asInteger(envelope.get('nonprofit_check_count'));
    }

    private Decimal timeTakenMs(Map<String, Object> envelope) {
        return PactmanDataObject.asDecimal(envelope.get('timeTaken'));
    }

    private PactmanNonprofit extractNonprofit(Object data) {
        if (data instanceof Map<String, Object>) {
            Map<String, Object> fields = (Map<String, Object>) data;
            return fields.isEmpty() ? null : new PactmanNonprofit(fields);
        }

        if (data instanceof List<Object>) {
            List<Object> entries = (List<Object>) data;

            if (!entries.isEmpty() && entries[0] instanceof Map<String, Object>) {
                return new PactmanNonprofit((Map<String, Object>) entries[0]);
            }
        }

        return null;
    }

    /**
     * The published schema returns `data` as an array. Some deployments wrap it
     * as `{"organizations": [...]}`, so both are accepted rather than silently
     * yielding an empty list.
     */
    private List<PactmanNonprofit> extractOrganizations(Object data) {
        List<PactmanNonprofit> organizations = new List<PactmanNonprofit>();
        Object entries = data;

        if (data instanceof Map<String, Object>) {
            entries = ((Map<String, Object>) data).get('organizations');
        }

        if (entries instanceof List<Object>) {
            for (Object entry : (List<Object>) entries) {
                if (entry instanceof Map<String, Object>) {
                    organizations.add(new PactmanNonprofit((Map<String, Object>) entry));
                }
            }
        }

        return organizations;
    }

    private List<String> extractNotFoundEins(List<PactmanApiErrorDetail> errors) {
        List<String> found = new List<String>();

        for (PactmanApiErrorDetail detail : errors) {
            found.addAll(detail.eins);
        }

        return found;
    }
}
