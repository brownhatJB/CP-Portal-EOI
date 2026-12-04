import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';

import createPaymentLinkForEoi from '@salesforce/apex/RazorpayPaymentController.createPaymentLinkForEoi';

export default class EoiPaymentLinkAction extends LightningElement {

    _recordId;

    isLoading = true;

    paymentUrl;
    paymentLinkId;
    paymentStatus;
    errorMessage;
    
    @api
    set recordId(value) {

        this._recordId = value;

        if (value) {
            this.generatePaymentLink();
        }
    }

    get recordId() {
        return this._recordId;
    }


    async generatePaymentLink() {
        console.log('Generating payment link for eoi:', this.recordId);
        this.isLoading = true;
        this.errorMessage = undefined;

        try {

            if(this.recordId) {
                const result = await createPaymentLinkForEoi({
                    eoiId: this.recordId
                });

                this.paymentUrl = result.shortUrl;
                this.paymentLinkId = result.id;
                this.paymentStatus = result.status;
            }

        } catch (error) {

            console.error(
                'Payment link error:',
                error
            );

            this.errorMessage =
                error?.body?.message ||
                error?.message ||
                'Unable to generate payment link.';

        } finally {

            this.isLoading = false;
        }
    }


    handleOpenPayment() {

        if (!this.paymentUrl) {
            return;
        }

        window.open(
            this.paymentUrl,
            '_blank'
        );
    }


    async handleCopy() {

        if (!this.paymentUrl) {
            return;
        }

        try {

            await navigator.clipboard.writeText(
                this.paymentUrl
            );

            this.showToast(
                'Success',
                'Payment link copied to clipboard.',
                'success'
            );

        } catch (error) {

            this.showToast(
                'Error',
                'Unable to copy payment link.',
                'error'
            );
        }
    }


    handleClose() {
        this.dispatchEvent(
            new CloseActionScreenEvent()
        );
    }


    showToast(title, message, variant) {

        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant
            })
        );
    }
}