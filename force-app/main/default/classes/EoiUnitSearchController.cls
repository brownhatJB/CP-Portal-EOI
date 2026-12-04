public with sharing class EoiUnitSearchController {

    @AuraEnabled(cacheable=true)
    public static Expression_Of_Interest__c getEOI(Id eoiId) {

        return [
            SELECT
                Id,
                Project__c, Project__r.Name,
                Unit_Type__c
            FROM Expression_Of_Interest__c
            WHERE Id = :eoiId
            LIMIT 1
        ];
    }


     @AuraEnabled(cacheable=true)
    public static List<Units__c> getUnits(
        Id projectId,
        String unitTypeName
    ) {

        if (projectId == null || String.isBlank(unitTypeName)) {
            return new List<Units__c>();
        }

        return [
            SELECT
                Id, Name,
                Project__c, Type__c,
                View__c, Status__c,
                Bedrooms__c, Unit_Price__c,
                Total_Area__c
            FROM Units__c
            WHERE Project__c = :projectId
            AND Type__c = :unitTypeName
            AND Status__c IN ('Available', 'Blocked')
            ORDER BY Name
        ];
    }

    @AuraEnabled
    public static void allocateUnit( Id eoiId, Id unitId ) {

        if (eoiId == null || unitId == null) {
            throw new AuraHandledException(
                'EOI and Unit are required.'
            );
        }

        Units__c unit = [
            SELECT
                Id,
                Project__c, Type__c,
                Status__c
            FROM Units__c
            WHERE Id = :unitId
            FOR UPDATE
        ];

        if (unit.Status__c != 'Available') {
            throw new AuraHandledException('Selected unit is no longer available.' );
        }

        Expression_Of_Interest__c eoi = [
            SELECT
                Id,  Project__c, Unit_Type__c
            FROM Expression_Of_Interest__c
            WHERE Id = :eoiId
            FOR UPDATE
        ];

        if (eoi.Project__c != unit.Project__c) {
            throw new AuraHandledException( 'Selected unit does not belong to the EOI Project.');
        }

        if (eoi.Unit_Type__c != unit.Type__c) {
            throw new AuraHandledException( 'Selected unit does not match the EOI Unit Type.' );
        }

        eoi.Allocated_Unit__c = unit.Id;
        unit.Status__c = 'Blocked';

        update eoi;
        update unit;
    }
}