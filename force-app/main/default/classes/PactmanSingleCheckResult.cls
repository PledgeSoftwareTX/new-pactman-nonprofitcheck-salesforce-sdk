/** The result of {@link PactmanNonprofits.check}. */
global class PactmanSingleCheckResult extends PactmanCheckResult {
    /** The organization, or `null` when the API returned no record. */
    global PactmanNonprofit nonprofit { get; private set; }

    public PactmanSingleCheckResult(
        Integer checkCount,
        Decimal timeTakenMs,
        List<PactmanApiErrorDetail> errors,
        String requestId,
        Integer status,
        Object raw,
        PactmanNonprofit nonprofit
    ) {
        super(checkCount, timeTakenMs, errors, requestId, status, raw);
        this.nonprofit = nonprofit;
    }
}
