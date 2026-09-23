/**
 * Builds the SDK's exceptions and renders them for logging.
 *
 * The factory methods are package-internal — subscribers catch these
 * exceptions, they never construct them. {@link wireValue} and {@link toMap}
 * are `global` because structured logging needs them.
 */
global class PactmanErrors {
    /**
     * The stable wire string for a category — `bad_request`, `not_found`, and
     * so on.
     *
     * Derived from the constant name rather than a parallel lookup table, so
     * the two cannot drift. `PactmanErrorsTest` pins every value explicitly, which is
     * what makes renaming a constant a deliberate, failing change.
     */
    global static String wireValue(PactmanErrorCategory category) {
        return category == null ? null : category.name().toLowerCase();
    }

    /** The stable wire string for an origin — `local` or `api`. */
    global static String wireValue(PactmanErrorOrigin origin) {
        return origin == null ? null : origin.name().toLowerCase();
    }

    /**
     * A serializable view of an exception, for logs. Never contains the API key
     * — the key is not reachable from Apex at all.
     */
    global static Map<String, Object> toMap(PactmanException e) {
        if (e == null) {
            return null;
        }

        Map<String, Object> result = new Map<String, Object>{
            'name' => e.getTypeName(),
            'message' => e.getMessage(),
            'category' => wireValue(e.category),
            'origin' => wireValue(e.origin)
        };

        if (e instanceof PactmanValidationException) {
            List<Map<String, Object>> issues = new List<Map<String, Object>>();

            for (PactmanValidationIssue issue : ((PactmanValidationException) e).issues) {
                issues.add(issue.toMap());
            }

            result.put('issues', issues);
        } else if (e instanceof PactmanApiException) {
            PactmanApiException api = (PactmanApiException) e;
            result.put('status', api.status);
            result.put('apiMessage', api.apiMessage);
            result.put('apiCode', api.apiCode);
            result.put('requestId', api.requestId);
            result.put('retryAfterSeconds', api.retryAfterSeconds);
            result.put('attempts', api.attempts);
        } else if (e instanceof PactmanTimeoutException) {
            PactmanTimeoutException t = (PactmanTimeoutException) e;
            result.put('timeoutMs', t.timeoutMs);
            result.put('attempts', t.attempts);
        } else if (e instanceof PactmanNetworkException) {
            result.put('attempts', ((PactmanNetworkException) e).attempts);
        }

        return result;
    }

    /** Package-internal. */
    public static PactmanConfigurationException configuration(String message) {
        PactmanConfigurationException e = new PactmanConfigurationException(message);
        e.init(PactmanErrorCategory.CONFIGURATION, PactmanErrorOrigin.LOCAL);
        return e;
    }

    /** Package-internal. */
    public static PactmanValidationException validation(String message, List<PactmanValidationIssue> issues) {
        PactmanValidationException e = new PactmanValidationException(message);
        e.init(PactmanErrorCategory.VALIDATION, PactmanErrorOrigin.LOCAL);
        e.initIssues(issues);
        return e;
    }

    /** Package-internal. */
    public static PactmanTimeoutException timeout(String message, Integer timeoutMs, Integer attempts) {
        PactmanTimeoutException e = new PactmanTimeoutException(message);
        e.init(PactmanErrorCategory.TIMEOUT, PactmanErrorOrigin.LOCAL);
        e.initTimeout(timeoutMs, attempts);
        return e;
    }

    /** Package-internal. */
    public static PactmanNetworkException network(String message, Integer attempts) {
        PactmanNetworkException e = new PactmanNetworkException(message);
        e.init(PactmanErrorCategory.NETWORK, PactmanErrorOrigin.LOCAL);
        e.initNetwork(attempts);
        return e;
    }

    /**
     * Builds the exception subclass that matches an HTTP status code.
     *
     * Package-internal.
     */
    public static PactmanApiException fromStatus(PactmanApiErrorInit details) {
        String message = String.isNotBlank(details.apiMessage)
            ? details.apiMessage.trim()
            : defaultMessageForStatus(details.status);

        PactmanApiException e;
        PactmanErrorCategory category;

        if (details.status == 400) {
            e = new PactmanBadRequestException(message);
            category = PactmanErrorCategory.BAD_REQUEST;
        } else if (details.status == 401) {
            e = new PactmanAuthenticationException(message);
            category = PactmanErrorCategory.AUTHENTICATION;
        } else if (details.status == 403) {
            e = new PactmanAuthorizationException(message);
            category = PactmanErrorCategory.AUTHORIZATION;
        } else if (details.status == 404) {
            e = new PactmanNotFoundException(message);
            category = PactmanErrorCategory.NOT_FOUND;
        } else if (details.status == 429) {
            e = new PactmanRateLimitException(message);
            category = PactmanErrorCategory.RATE_LIMIT;
        } else if (details.status >= 500) {
            e = new PactmanServerException(message);
            category = PactmanErrorCategory.SERVER;
        } else {
            e = new PactmanApiException(message);
            category = PactmanErrorCategory.API;
        }

        e.init(category, PactmanErrorOrigin.API);
        e.initApi(details);
        return e;
    }

    private static String defaultMessageForStatus(Integer status) {
        if (status == 400) {
            return 'The Pactman API rejected the request.';
        }
        if (status == 401) {
            return 'The Pactman API key was rejected.';
        }
        if (status == 403) {
            return 'This Pactman API key is not permitted to access that resource.';
        }
        if (status == 404) {
            return 'No matching record was found.';
        }
        if (status == 429) {
            return 'The Pactman API rate limit was exceeded.';
        }
        if (status >= 500) {
            return 'The Pactman API returned a server error (HTTP ' + status + ').';
        }
        return 'The Pactman API returned an unexpected response (HTTP ' + status + ').';
    }
}
