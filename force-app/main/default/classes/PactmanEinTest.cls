@IsTest
private class PactmanEinTest {
    @IsTest
    static void normalizesBothAcceptedShapes() {
        Assert.areEqual('411787097', PactmanEin.normalize('41-1787097'));
        Assert.areEqual('411787097', PactmanEin.normalize('411787097'));
        Assert.areEqual('411787097', PactmanEin.normalize('  41-1787097  '));
    }

    @IsTest
    static void rejectsNull() {
        try {
            PactmanEin.normalize(null);
            Assert.fail('Expected a PactmanValidationException.');
        } catch (PactmanValidationException e) {
            Assert.areEqual('EIN is required.', e.getMessage());
            Assert.areEqual(PactmanErrorCategory.VALIDATION, e.category);
            Assert.areEqual(PactmanErrorOrigin.LOCAL, e.origin);
        }
    }

    @IsTest
    static void rejectsEmpty() {
        try {
            PactmanEin.normalize('   ');
            Assert.fail('Expected a PactmanValidationException.');
        } catch (PactmanValidationException e) {
            Assert.areEqual('EIN is empty.', e.getMessage());
        }
    }

    @IsTest
    static void rejectsWrongShapeAndQuotesWhatItSaw() {
        try {
            PactmanEin.normalize('4-11787097');
            Assert.fail('Expected a PactmanValidationException.');
        } catch (PactmanValidationException e) {
            Assert.areEqual(
                'EIN must be 9 digits, optionally hyphenated as XX-XXXXXXX. Received "4-11787097".',
                e.getMessage()
            );
        }
    }

    @IsTest
    static void reportsPositionWhenGivenOne() {
        try {
            PactmanEin.normalize('nope', 3);
            Assert.fail('Expected a PactmanValidationException.');
        } catch (PactmanValidationException e) {
            Assert.isTrue(e.getMessage().startsWith('EIN at index 3 must be 9 digits'), e.getMessage());
            Assert.areEqual(3, e.issues[0].index);
            Assert.areEqual('nope', e.issues[0].value);
        }
    }

    @IsTest
    static void normalizeManyKeepsOrderAndDuplicates() {
        List<String> result = PactmanEin.normalizeMany(
            new List<String>{ '41-1787097', '411787097', '99-6589560' }
        );

        Assert.areEqual(new List<String>{ '411787097', '411787097', '996589560' }, result);
    }

    @IsTest
    static void normalizeManyReportsEveryFailureAtOnce() {
        try {
            PactmanEin.normalizeMany(new List<String>{ '411787097', 'bad', '996589560', '' , 'also-bad' });
            Assert.fail('Expected a PactmanValidationException.');
        } catch (PactmanValidationException e) {
            Assert.areEqual(
                '3 of 5 EINs are invalid (at index 1, 3, 4). No request was sent.',
                e.getMessage()
            );
            Assert.areEqual(3, e.issues.size());
            Assert.areEqual(1, e.issues[0].index);
            Assert.areEqual(4, e.issues[2].index);
        }
    }

    @IsTest
    static void isValidNeverThrows() {
        Assert.isTrue(PactmanEin.isValid('41-1787097'));
        Assert.isFalse(PactmanEin.isValid(null));
        Assert.isFalse(PactmanEin.isValid('12345'));
    }

    @IsTest
    static void chunkSplitsAtTheBulkLimit() {
        List<String> eins = new List<String>();

        for (Integer i = 0; i < 120; i++) {
            eins.add('411787097');
        }

        List<List<String>> batches = PactmanEin.chunk(eins);

        Assert.areEqual(3, batches.size());
        Assert.areEqual(PactmanConstants.MAX_BULK_EINS, batches[0].size());
        Assert.areEqual(PactmanConstants.MAX_BULK_EINS, batches[1].size());
        Assert.areEqual(20, batches[2].size());
        Assert.areEqual(0, PactmanEin.chunk(new List<String>()).size());
    }
}
