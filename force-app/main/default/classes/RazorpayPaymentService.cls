/**
 * @module            : Payment_Gateway_Integration
 * @description       : 
 * @author            : Jouhar C
 * @email             : jouhar@metadatacorp.com
 * @last modified on  : 2026-09-02
 **/

public without sharing class RazorpayPaymentService {
    
    private static final String NAMED_CREDENTIAL = 'callout:Razorpay_API';

    public class PaymentLinkResponse {
        @AuraEnabled public String id;
        @AuraEnabled public String shortUrl;
        @AuraEnabled public Decimal amount;
        @AuraEnabled public String currencyCode;
        @AuraEnabled public String status;
    }

    public static PaymentLinkResponse createPaymentLink(Invoice__c inv) {
        
        if(inv == null) {
            throw new AuraHandledException('Invoice is required');
        }

        if(inv.Invoice_Amount__c == null || inv.Invoice_Amount__c <= 0) {
            throw new AuraHandledException('Invoice amount must be greater than zero.');
        }

        Integer amountInPaise = Integer.valueOf(inv.Invoice_Amount__c * 100);

        Map<String, Object> requestBody = new Map<String, Object>{
            'amount' => amountInPaise,
            'currency' => 'INR',
            'description' => 'Payment for Invoice ' + inv.Name,
            'reference_id' => inv.Id,
            'notify' => new Map<String, Object>{
                'sms' => false,
                'email' => false
            }
        };

        if(inv?.Offer__r?.Originating_Lead__c != null) {
            requestBody.put(
                'callback_url', 'https://propertyflex-agentforce-dev-ed.develop.my.site.com/mdrealty/journeys?enquiryId=' + inv.Offer__r.Originating_Lead__c
            );
        }

        HttpRequest request = new HttpRequest();

        request.setEndpoint(NAMED_CREDENTIAL + '/payment_links');
        request.setMethod('POST');
        request.setHeader(
            'Content-Type', 
            'application/json'
        );

        request.setBody(JSON.serialize(requestBody));

        HttpResponse response;

        try {
            response = new Http().send(request);
        } catch(Exception e) {
            throw new AuraException('Unable to connect to razorpay: ' + e.getMessage());
        }

        if(response.getStatusCode() < 200 || response.getStatusCode() >= 300) {
            System.debug(
                LoggingLevel.ERROR,
                'Razorpay Payment Link Error: ' + response.getBody()
            );

            throw new AuraHandledException(
                'Razorpay payment link creation failed. ' +
                'Status: ' + response.getStatusCode() +
                ' | ' + response.getBody()
            );
        }

        Map<String, Object> razorpayResponse = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());

        PaymentLinkResponse result = new PaymentLinkResponse();

        result.id = (String) razorpayResponse.get('id');
        result.shortUrl = (String) razorpayResponse.get('short_url');
        result.amount = inv.Invoice_Amount__c;
        result.currencyCode = (String) razorpayResponse.get('currency');
        result.status = (String) razorpayResponse.get('status');

        return result;
    }

    public static PaymentLinkResponse createPaymentLinkForEoi(Expression_Of_Interest__c eoi) {

        if(eoi == null ) {
            throw new AuraHandledException('EOI is required');
        }

        if(eoi.EOI_Amount__c == null || eoi.EOI_Amount__c <= 0) {
            throw new AuraHandledException('EOI amount must be greater than zero.');
        }

        Integer amountInPaise = Integer.valueOf(eoi.EOI_Amount__c * 100);

        Map<String, Object> requestBody = new Map<String, Object>{
            'amount' => amountInPaise,
            'currency' => 'INR',
            'description' => 'Payment for EOI ' + eoi.Name,
            'reference_id' => eoi.Id,
            'notify' => new Map<String, Object>{
                'sms' => false,
                'email' => false
            },
            'callback_url' => 'https://pflex-portal-agent-v2-dev-ed.develop.my.site.com/mdrealty/eoi?eoiId=' + eoi.id
        };

        HttpRequest request = new HttpRequest();

        request.setEndPoint(NAMED_CREDENTIAL + '/payment_links');
        request.setMethod('POST');
        request.setHeader('Content-Type', 'application/json');

        request.setBody(JSON.serialize(requestBody));

        HttpResponse response;

        try {
            response = new Http().send(request);
        } catch(Exception e) {
            throw new AuraHandledException('Unable to connect to razorpay: ' + e.getMessage());
        }

        if(response.getStatusCode() < 200 || response.getStatusCode() >= 300) {

            System.debug(LoggingLevel.ERROR, 'Razorpay Payment Link Error: ' + response.getBody());
            throw new AuraHandledException('Razorpay payment link creation failed. ' + 'Status: ' + response.getStatusCode() + ' | ' + response.getBody());
        }

        Map<String, Object> razorpayResponse = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());

        PaymentLinkResponse result = new PaymentLinkResponse();

        result.id = (String) razorpayResponse.get('id');
        result.shortUrl = (String) razorpayResponse.get('short_url');
        result.amount = eoi.EOI_Amount__c;
        result.currencyCode = (String) razorpayResponse.get('currency');
        result.status = (String) razorpayResponse.get('status');

        return result;
    }

    public class RazorpayOrderResponse {
        public String orderId;
        public Decimal amount;
        public String currencyCode;
        public String status;
    }

    public static RazorpayOrderResponse createOrder(
        Invoice__c inv
    ) {
        if (inv == null) {
            throw new AuraHandledException('Invoice is required.');
        }

        if (inv.Invoice_Amount__c == null || inv.Invoice_Amount__c <= 0) {
            throw new AuraHandledException('Invoice amount must be greater than zero.');
        }

        // Razorpay expects INR amounts in paise.
        Integer amountInPaise = Integer.valueOf(
           inv.Invoice_Amount__c * 100
        );

        HttpRequest request = new HttpRequest();

        request.setEndpoint(NAMED_CREDENTIAL + '/orders');
        request.setMethod('POST');
        request.setHeader('Content-Type', 'application/json');

        request.setBody(JSON.serialize(new Map<String, Object>{
            'amount' => amountInPaise,
            'currency' => 'INR',
            'receipt' => 'INV-' + inv.Id
        }));

        HttpResponse response;

        try {
            response = new Http().send(request);
        } catch (Exception e) {
            throw new AuraHandledException(
                'Unable to connect to Razorpay: ' + e.getMessage()
            );
        }

        if (response.getStatusCode() < 200 ||
            response.getStatusCode() >= 300) {

            throw new AuraHandledException(
                'Razorpay order creation failed. ' +
                'Status: ' + response.getStatusCode() +
                ', Response: ' + response.getBody()
            );
        }

        Map<String, Object> razorpayResponse =
            (Map<String, Object>) JSON.deserializeUntyped(
                response.getBody()
            );

        RazorpayOrderResponse result = new RazorpayOrderResponse();

        result.orderId = (String) razorpayResponse.get('id');
        result.amount = inv.Invoice_Amount__c;
        result.currencyCode = (String) razorpayResponse.get('currency');
        result.status = (String) razorpayResponse.get('status');

        return result;
    }
}