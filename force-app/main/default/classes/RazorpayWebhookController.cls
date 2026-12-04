/**
 * @module            : Payment_Gateway_Integration
 * @description       : 
 * @author            : Jouhar C
 * @email             : jouhar@metadatacorp.com
 * @last modified on  : 2026-09-02
 **/

@RestResource(urlMapping='/razorpay/webhook/*')
global without sharing class RazorpayWebhookController {
    
    @HttpPost
    global static void handleWebhook() {
        
        RestRequest request = RestContext.request;
        RestResponse response = RestContext.response;

        // System.debug('========== RAZORPAY WEBHOOK DEBUG ==========');
        // System.debug('Request URI: ' + request.requestURI);
        // System.debug('Request method: ' + request.httpMethod);
        // System.debug('Request body: ' + request.requestBody);

        // for (String headerName : request.headers.keySet()) {
        //     System.debug(
        //         'HEADER [' + headerName + '] = [' +
        //         request.headers.get(headerName) + ']'
        //     );
        // }

        // System.debug('============================================');

        String payload = request.requestBody.toString();

        String razorpaySignature = request.headers.get('X-Razorpay-Signature');

        System.debug('Razorpay Signature: ' + razorpaySignature);

        Razorpay_Setting__c setting = Razorpay_Setting__c.getOrgDefaults();

        if(setting == null || String.isBlank(setting.Webhook_Secret__c)) {

            response.statuscode = 500;
            response.responseBody = Blob.valueOf('Webhook configuration missing');

            return;
        }

        Boolean validSignature = RazorpayWebhookSecurity.verifySignature(payload, razorpaySignature, setting.Webhook_Secret__c);

        if(!validSignature) {

            System.debug('INVALID RAZORPAY WEBHOOK SIGNATURE');

            response.statuscode = 401;
            response.responseBody = Blob.valueOf('Invalid signature');

            return;
        }

        System.debug('VALID RAZORPAY WEBHOOK SIGNATURE');

        String eventId = request.headers.get('X-Razorpay-Event-Id');

        Map<String, Object> webhookData = (Map<String, Object>) JSON.deserializeUntyped(payload);

        String eventName = (String) webhookData.get('event');

        System.debug('Razorpay Event: ' + eventName);

        if(eventName == 'payment_link.paid') {
            handlePaymentLinkPaid(webhookData, eventId);
        }

        response.statuscode = 200;
        response.responseBody = Blob.valueOf('OK');
    }

    private static void handlePaymentLinkPaid( Map<String, Object> webhookData, String eventId) {

        Map<String, Object> payload = (Map<String, Object>) webhookData.get('payload');
        Map<String, Object> paymentLink = (Map<String, Object>) payload.get('payment_link');
        Map<String, Object> payment = (Map<String, Object>) payload.get('payment');
        Map<String, Object> paymentLinkEntity = (Map<String, Object>) paymentLink.get('entity');
        Map<String, Object> paymentEntity = (Map<String, Object>) payment.get('entity');

        //razorpay identifiers
        String paymentLinkId = (String) paymentLinkEntity.get('id');
        String paymentId = (String) paymentEntity.get('id');
        String currencyCode = (String) paymentEntity.get('currency');

        //Amounts
        Decimal paymentLinkAmount = ((Decimal) paymentLinkEntity.get('amount')) / 100;
        Decimal amountPaid = ((Decimal) paymentLinkEntity.get('amount_paid')) / 100;

        System.debug('paymentLinkAmount: ' + paymentLinkAmount);
        System.debug('amountPaid: ' + amountPaid);
        System.debug('currency: ' + currencyCode);
        System.debug('Payment Link: ' + paymentLinkId);
        System.debug('Payment Id: ' + paymentId);

        List<Invoice__c> invoices = [
            SELECT Id, Name, Invoice_Amount__c, Status__c, Razorpay_Payment_Link_Id__c, Razorpay_Payment_Id__c, Account__c, Contact__c, Units__c, Offer__c, Offer_Payment_Plan_Item__c
            FROM Invoice__c
            WHERE Razorpay_Payment_Link_Id__c = :paymentLinkId
            LIMIT 1 
        ];

        if(!invoices.isEmpty()) {
            processInvoicePayment(invoices[0].Id, paymentLinkId, paymentId, amountPaid, currencyCode,eventId);
            return;
        }

        List<Expression_Of_Interest__c> eois = [
            SELECT Id
            FROM Expression_Of_Interest__c
            WHERE Razorpay_Payment_Link_Id__c = :paymentLinkId
            LIMIT 1
        ];

        if (!eois.isEmpty()) {

            processEOIPayment(eois[0].Id, paymentLinkId, paymentId, amountPaid, currencyCode, eventId);
            return;
        }

        System.debug('No Invoice or EOI found for Razorpay payment link: ' + paymentLinkId);
    }

    private static void processInvoicePayment(Id invoiceId, String paymentLinkId, String paymentId, Decimal amountPaid, String currencyCode, String eventId) {

        Invoice__c inv = [
            SELECT
                Id,
                Name,
                Invoice_Amount__c,
                Status__c,
                Razorpay_Payment_Link_Id__c,
                Razorpay_Payment_Id__c,
                Razorpay_Payment_Link_Status__c,
                Account__c,
                Contact__c,
                Units__c,
                Offer__c,
                Offer_Payment_Plan_Item__c
            FROM Invoice__c
            WHERE Id = :invoiceId
            LIMIT 1
        ];

        if (!String.isBlank(inv.Razorpay_Payment_Id__c) && inv.Razorpay_Payment_Id__c == paymentId) {

            System.debug( 'Invoice payment already processed: ' + paymentId);
            return;
        }

        if (inv.Invoice_Amount__c == null || amountPaid != inv.Invoice_Amount__c) {

            System.debug('Invoice payment amount mismatch. ' + 'Invoice: ' + inv.Invoice_Amount__c + ', Razorpay: ' + amountPaid);
            return;
        }

        Receipt__c rec = new Receipt__c(
            Account__c = inv.Account__c,
            Contact__c = inv.Contact__c,
            Units__c = inv.Units__c,
            Offer__c = inv.Offer__c,
            Receipt_For__c = 'Apartment Price',
            Mode__c = 'Razorpay',
            Txn_Number__c = paymentId,
            Amount__c = amountPaid,
            Razorpay_Payment_Id__c = paymentId,
            Razorpay_Payment_Link_Id__c = paymentLinkId,
            Razorpay_Event_Id__c = eventId
        );

        insert rec;

        insert new Invoice_Receipt__c(
            Invoice__c = inv.Id,
            Receipt__c = rec.Id
        );

        Update new Invoice__c(
            Id = inv.Id,
            Razorpay_Payment_Id__c = paymentId,
            Razorpay_Payment_Link_Status__c = 'Paid',
            Gateway_Payment_Amount__c = amountPaid,
            Gateway_Payment_Date__c = System.now(),
            Gateway_Last_Sync__c  = System.now(),
            Last_Gateway_Event_Id__c = eventId,
            Status__c = 'Paid'
        );

        if (inv.Offer_Payment_Plan_Item__c != null) {

            Update new Offer_Payment_Plan_Item__c(
                Id = inv.Offer_Payment_Plan_Item__c,
                Status__c = 'Received'
            );
        }
    }

    private static void processEOIPayment(Id eoiId, String paymentLinkId, String paymentId, Decimal amountPaid, String currencyCode, String eventId) {

        Expression_Of_Interest__c eoi = [
            SELECT
                Id,
                Name,
                Razorpay_Payment_Link_Id__c,
                Razorpay_Payment_Id__c,
                Status__c,
                EOI_Amount__c,
                Lead__c
            FROM Expression_Of_Interest__c
            WHERE Id = :eoiId
            LIMIT 1
        ];

         Lead leadRecord = [
        SELECT 
            Id, 
            Contact__c, 
            Contact__r.AccountId
        FROM Lead 
        WHERE Id = :eoi.Lead__c 
        LIMIT 1
        ];

        if (!String.isBlank(eoi.Razorpay_Payment_Id__c) && eoi.Razorpay_Payment_Id__c == paymentId) {

            System.debug('EOI payment already processed: ' + paymentId);
            return;
        }

        //checking amount mismatch
        if(amountPaid != eoi.EOI_Amount__c) {
            System.debug('Amount mismatch. ' + 'EOI: ' + eoi.EOI_Amount__c + ', Razorpay: ' + amountPaid);
            return;
        }

        Receipt__c rec = new Receipt__c(
            Mode__c = 'Razorpay',
            Txn_Number__c = paymentId,
            Amount__c = amountPaid,
            Razorpay_Payment_Id__c = paymentId,
            Razorpay_Payment_Link_Id__c = paymentLinkId,
            Razorpay_Event_Id__c = eventId,
            Receipt_For__c = 'Expression Of Interest',
            Expression_Of_Interest__c = eoi.Id,
            Lead__c = leadRecord.Id,
            Contact__c = leadRecord.Contact__c,
            Account__c = leadRecord.Contact__r != null
                ? leadRecord.Contact__r.AccountId
                : null
        );

        insert rec;

        update new Expression_Of_Interest__c(
            Id = eoi.Id,
            Razorpay_Payment_Id__c = paymentId,
            Razorpay_Payment_Link_Status__c = 'Paid',
            Gateway_Payment_Amount__c = amountPaid,
            Gateway_Payment_Date__c = System.now(),
            Gateway_Last_Sync__c = System.now(),
            Last_Gateway_Event_Id__c = eventId,
            Status__c = 'Received',
            Payment_Gateway__c = 'Razorpay'
        );

    }
}