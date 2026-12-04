@IsTest
private class EoiUnitSearchControllerTest {

    @TestSetup
    static void setupData() {

        Project__c project = new Project__c(
            Name = 'Test Project'
        );
        insert project;

        Expression_Of_Interest__c eoi =
            new Expression_Of_Interest__c(
                Project__c = project.Id,
                Unit_Type__c = 'Apartment'
            );
        insert eoi;

        Units__c unit = new Units__c(
            Project__c = project.Id,
            Type__c = 'Apartment',
            Status__c = 'Available',
            Unit_Price__c = 100000,
            Total_Area__c = 1000
        );
        insert unit;
    }

    @IsTest
    static void testGetEOI() {

        Expression_Of_Interest__c eoi = [
            SELECT Id
            FROM Expression_Of_Interest__c
            LIMIT 1
        ];

        Test.startTest();
        Expression_Of_Interest__c result =
            EoiUnitSearchController.getEOI(eoi.Id);
        Test.stopTest();

        System.assertEquals(eoi.Id, result.Id);
        System.assertNotEquals(null, result.Project__c);
    }

    @IsTest
    static void testGetUnits() {

        Expression_Of_Interest__c eoi = [
            SELECT Project__c, Unit_Type__c
            FROM Expression_Of_Interest__c
            LIMIT 1
        ];

        Test.startTest();
        List<Units__c> result =
            EoiUnitSearchController.getUnits(
                eoi.Project__c,
                eoi.Unit_Type__c
            );
        Test.stopTest();

        System.assertEquals(1, result.size());
        System.assertEquals('Available', result[0].Status__c);
    }

    @IsTest
    static void testGetUnitsWithNullValues() {

        Test.startTest();
        List<Units__c> result =
            EoiUnitSearchController.getUnits(null, null);
        Test.stopTest();

        System.assertEquals(0, result.size());
    }

    @IsTest
    static void testAllocateUnit() {

        Expression_Of_Interest__c eoi = [
            SELECT Id, Project__c, Unit_Type__c
            FROM Expression_Of_Interest__c
            LIMIT 1
        ];

        Units__c unit = [
            SELECT Id
            FROM Units__c
            WHERE Status__c = 'Available'
            LIMIT 1
        ];

        Test.startTest();
        EoiUnitSearchController.allocateUnit(eoi.Id, unit.Id);
        Test.stopTest();

        Expression_Of_Interest__c updatedEOI = [
            SELECT Allocated_Unit__c
            FROM Expression_Of_Interest__c
            WHERE Id = :eoi.Id
        ];

        Units__c updatedUnit = [
            SELECT Status__c
            FROM Units__c
            WHERE Id = :unit.Id
        ];

        System.assertEquals(unit.Id, updatedEOI.Allocated_Unit__c);
        System.assertEquals('Blocked', updatedUnit.Status__c);
    }

    @IsTest
    static void testAllocateUnitWithNullIds() {

        Test.startTest();

        try {
            EoiUnitSearchController.allocateUnit(null, null);
            System.assert(false, 'Expected an exception.');
        } catch (AuraHandledException e) {
            System.assert(true);
        }

        Test.stopTest();
    }

    @IsTest
    static void testAllocateAlreadyBlockedUnit() {

        Expression_Of_Interest__c eoi = [
            SELECT Id
            FROM Expression_Of_Interest__c
            LIMIT 1
        ];

        Units__c unit = [
            SELECT Id, Status__c
            FROM Units__c
            LIMIT 1
        ];

        unit.Status__c = 'Blocked';
        update unit;

        Test.startTest();

        try {
            EoiUnitSearchController.allocateUnit(eoi.Id, unit.Id);
            System.assert(false, 'Expected an exception.');
        } catch (AuraHandledException e) {
            System.assert(true);
        }

        Test.stopTest();
    }
}