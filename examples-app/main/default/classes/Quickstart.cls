/**
 * Quickstart — the smallest useful lookup.
 *
 * In a subscriber org the key lives in the External Credential behind the
 * Named Credential, so `new PactmanClient()` is the whole setup and Apex never sees
 * the key. Here the client points at the bundled mock instead.
 */
@IsTest
private class Quickstart {
    @IsTest
    static void checksOneNonprofit() {
        Test.setMock(HttpCalloutMock.class, new ExampleApiMock());

        String einValue = '41-1787097';

        Test.startTest();
        PactmanSingleCheckResult result = ExampleApiMock.client().nonprofits.check(einValue);
        Test.stopTest();

        if (result.nonprofit == null) {
            ExampleOutput.note('No record for EIN ' + einValue + '.');
            Assert.fail('The fixture API holds a record for ' + einValue + '.');
        }

        PactmanNonprofit nonprofit = result.nonprofit;

        ExampleOutput.field('Organization', nonprofit.organization_name);
        ExampleOutput.field('EIN', nonprofit.ein);
        ExampleOutput.field('Location', nonprofit.city + ', ' + nonprofit.state);
        ExampleOutput.field('Profile', nonprofit.pactman_org_url);
        ExampleOutput.field('Checks used', result.checkCount);

        // Source-specific findings, read straight from the API response.
        PactmanPub78Source pub78 = PactmanSources.getPub78(nonprofit);
        PactmanBmfSource bmf = PactmanSources.getBmf(nonprofit);
        PactmanOfacSource ofac = PactmanSources.getOfac(nonprofit);

        ExampleOutput.heading('IRS Publication 78');
        ExampleOutput.bullet(
            pub78 == null ? 'not returned' : 'listed: ' + pub78.verified + ', as of ' + pub78.most_recent
        );

        ExampleOutput.heading('IRS Business Master File');
        ExampleOutput.bullet(
            bmf == null
                ? 'not returned'
                : 'status: ' + bmf.status + ', subsection: ' + bmf.subsection_description
        );

        ExampleOutput.heading('OFAC');
        ExampleOutput.bullet(ofac == null ? 'not returned' : ofac.status);

        Assert.areEqual(PactmanEin.normalize(einValue), nonprofit.ein);
        Assert.isNotNull(pub78, 'The fixture record carries Publication 78 findings.');

        // A syntactically valid EIN and a clean set of findings are not an
        // eligibility decision. Apply your own grantmaking, compliance and risk
        // policy.
    }
}
