/**
 * @module            : Payment_Gateway_Integration
 * @description       : 
 * @author            : Jouhar C
 * @email             : jouhar@metadatacorp.com
 * @last modified on  : 2026-09-02
 **/

public with sharing class RazorpayWebhookSecurity {
    
    public static Boolean verifySignature(String payload, String razorpaySignature, String webhookSecret) {

        if(String.isBlank(payload) || String.isBlank(razorpaySignature) || String.isBlank(webhookSecret)) {
            
            return false;
        }

        Blob key = Blob.valueOf(webhookSecret);
        Blob message = Blob.valueOf(payload);

        Blob digest = Crypto.generateMac('HmacSHA256', message, key);

        String calculatedSignature = EncodingUtil.convertToHex(digest);

        return calculatedSignature.equalsIgnoreCase(razorpaySignature);
    }
}