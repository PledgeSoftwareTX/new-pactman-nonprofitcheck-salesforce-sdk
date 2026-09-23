/** IRS Automatic Revocation of Exemption findings. Built by {@link PactmanSources.getAroe}. */
global class PactmanAroeSource extends PactmanDataObject {
    global PactmanAroeSource(Map<String, Object> fields) {
        super(fields);
    }

    global String revocation_code {
        get { return getString('revocation_code'); }
    }

    global String revocation_date {
        get { return getString('revocation_date'); }
    }

    global String reinstatement_date {
        get { return getString('reinstatement_date'); }
    }

}
