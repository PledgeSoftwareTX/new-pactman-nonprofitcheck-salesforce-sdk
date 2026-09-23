@IsTest
private class PactmanSourcesTest {
    @IsTest
    static void projectionsCopyFieldsOneForOne() {
        PactmanNonprofit nonprofit = new PactmanNonprofit(PactmanFixtureMock.sampleOrganization('411787097'));

        PactmanPub78Source pub78 = PactmanSources.getPub78(nonprofit);
        Assert.areEqual(true, pub78.verified);
        Assert.areEqual('411787097', pub78.ein);
        Assert.areEqual('PC', pub78.indicator);
        Assert.areEqual(1, pub78.organization_types.size());

        PactmanBmfSource bmf = PactmanSources.getBmf(nonprofit);
        Assert.areEqual(true, bmf.status);
        Assert.areEqual('03', bmf.subsection);
        Assert.areEqual('Charitable Organization', bmf.subsection_description);

        PactmanOfacSource ofac = PactmanSources.getOfac(nonprofit);
        Assert.isTrue(ofac.status.contains('No OFAC SDN match'));
    }

    @IsTest
    static void anAbsentSourceIsNullNotAnEmptyView() {
        PactmanNonprofit nonprofit = new PactmanNonprofit(new Map<String, Object>{ 'ein' => '411787097' });

        Assert.isNull(PactmanSources.getPub78(nonprofit));
        Assert.isNull(PactmanSources.getBmf(nonprofit));
        Assert.isNull(PactmanSources.getAroe(nonprofit));
        Assert.isNull(PactmanSources.getOfac(nonprofit));
    }

    @IsTest
    static void aSourceReturnedAsNullIsStillPresent() {
        PactmanNonprofit nonprofit = new PactmanNonprofit(new Map<String, Object>{ 'pub78_verified' => null });
        PactmanPub78Source pub78 = PactmanSources.getPub78(nonprofit);

        Assert.isNotNull(pub78, 'The API returned the field, so the source is present.');
        Assert.isTrue(pub78.has('verified'));
        Assert.isNull(pub78.verified);
    }

    @IsTest
    static void projectionsDeriveNothing() {
        PactmanNonprofit nonprofit = new PactmanNonprofit(new Map<String, Object>{ 'pub78_verified' => false });
        PactmanPub78Source pub78 = PactmanSources.getPub78(nonprofit);

        Assert.areEqual(false, pub78.verified);
        Assert.areEqual(1, pub78.keys().size(), 'Nothing beyond what the API returned.');
    }

    @IsTest
    static void bmfMapsTheSuffixedExtractDate() {
        PactmanNonprofit nonprofit = new PactmanNonprofit(new Map<String, Object>{
            'bmf_status' => true,
            'most_recent_bmf' => '2026-07-01'
        });
        PactmanBmfSource bmf = PactmanSources.getBmf(nonprofit);

        Assert.areEqual(true, bmf.status);
        // The wire name is suffixed, not `bmf_`-prefixed, and still projects.
        Assert.areEqual('2026-07-01', bmf.most_recent);
    }

    @IsTest
    static void nullNonprofitYieldsNull() {
        Assert.isNull(PactmanSources.getPub78(null));
    }
}
