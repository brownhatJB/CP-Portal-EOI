import { LightningElement, wire } from 'lwc';

import getEOI from '@salesforce/apex/EoiUnitSearchController.getEOI';
import getUnits from '@salesforce/apex/EoiUnitSearchController.getUnits';
import allocateUnit from '@salesforce/apex/EoiUnitSearchController.allocateUnit';

import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';

export default class EoiUnitSearchTable extends NavigationMixin(LightningElement) {

    recordId;

    projectId;
    projectName;
    unitTypeName;

    units = [];

    selectedUnitId;
    selectedRows = [];

    loading = false;


    columns = [
        {
            label: 'Unit',
            fieldName: 'Name'
        },
        {
            label: 'Unit Type',
            fieldName: 'Type__c'
        },
        {
            label: 'Unit View',
            fieldName: 'View__c'
        },
        {
            label: 'Status',
            fieldName: 'Status__c'
        },
        {
            label: 'Bedrooms',
            fieldName: 'Bedrooms__c'
        },
        {
            label: 'Unit Price',
            fieldName: 'Unit_Price__c',
            type: 'currency'
        },
        {
            label: 'Total Area',
            fieldName: 'Total_Area__c'
        }
    ];


    @wire(CurrentPageReference)
    getPageReference(pageRef) {

    if (pageRef) {

        const newRecordId = pageRef.state?.c__recordId;

        console.log('EOI Record Id:', newRecordId);

        if (newRecordId) {

            this.recordId = newRecordId;

            this.projectId = null;
            this.projectName = null;
            this.unitTypeName = null;
            this.units = [];
            this.selectedUnitId = null;
            this.selectedRows = [];

            this.loadEOI();
        }
    }
}

    loadEOI() {

    
    this.loading = true;

    getEOI({
        eoiId: this.recordId
    })
    .then(result => {

        console.log('Latest EOI Project:', result.Project__c);
        console.log('Latest EOI Project Name:', result.Project__r?.Name);
        console.log('Latest EOI Unit Type:', result.Unit_Type__c);

        this.projectId = result.Project__c;
        this.projectName = result.Project__r?.Name;
        this.unitTypeName = result.Unit_Type__c;

        return this.loadUnits();
    })
    .catch(error => {

        this.showToast(
            'Error',
            this.getError(error),
            'error'
        );

    })
    .finally(() => {

        this.loading = false;

    });
    }


    loadUnits() {

        if (!this.projectId || !this.unitTypeName) {

            this.units = [];

            return Promise.resolve();
        }

        return getUnits({
            projectId: this.projectId,
            unitTypeName: this.unitTypeName
        })
        .then(result => {

            this.units = result;

            console.log('Available Units:', this.units);
        })
        .catch(error => {

            this.showToast(
                'Error',
                this.getError(error),
                'error'
            );
        });
    }

    handleSelection(event) {

        const rows = event.detail.selectedRows;

        if (rows.length) {

            this.selectedUnitId = rows[0].Id;

            this.selectedRows = [
                this.selectedUnitId
            ];

        } else {

            this.selectedUnitId = null;
            this.selectedRows = [];
        }
    }


    handleAllocate() {

        if (!this.selectedUnitId) {

            this.showToast('Warning', 'Please select a unit.','warning' );

            return;
        }

        this.loading = true;

        allocateUnit({
            eoiId: this.recordId,
            unitId: this.selectedUnitId
        })
        .then(() => {

            this.showToast( 'Success', 'Unit allocated successfully.','success' );

            this.goBack(true);
        })
        .catch(error => {

            this.showToast(
                'Error',
                this.getError(error),
                'error'
            );
        })
        .finally(() => {

            this.loading = false;

        });
    }


    handleCancel() {

        this.goBack(false);
    }


    goBack(refresh) {

      this[NavigationMixin.Navigate]({

        type: 'standard__recordPage',

        attributes: {
            recordId: this.recordId,
            objectApiName: 'Expression_Of_Interest__c',
            actionName: 'view'
        }
    });

    if (refresh === true) {
        setTimeout(() => {
            window.location.reload();
        }, 1000);
    }
   }


    showToast(title, message, variant) {

        this.dispatchEvent(
            new ShowToastEvent({

                title: title,
                message: message,
                variant: variant
            })
        );
    }


    getError(error) {

        return error?.body?.message || error?.message  || 'Something went wrong.';
    }


    get disableAllocate() {
        return !this.selectedUnitId || this.loading;
    }


    get showNoUnits() {

        return !this.loading  && this.projectId  && this.unitTypeName  && this.units.length === 0;
    }
}