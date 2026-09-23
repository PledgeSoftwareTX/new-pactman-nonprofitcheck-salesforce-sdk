/**
 * Input failed local validation. No callout was made.
 *
 * Distinguishable from an API-side 400 by `origin == PactmanErrorOrigin.LOCAL`.
 */
global class PactmanValidationException extends PactmanException {
    /** Every value that failed, in the order supplied. Never null. */
    global List<PactmanValidationIssue> issues { get; private set; }

    /** Package-internal. */
    public PactmanValidationException initIssues(List<PactmanValidationIssue> issues) {
        this.issues = issues == null ? new List<PactmanValidationIssue>() : issues;
        return this;
    }
}
