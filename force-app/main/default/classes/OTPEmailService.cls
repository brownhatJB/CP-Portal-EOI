/**
 * @module            : Real_Estate_Module
 * @description       : Handles branded email dispatches for OTP verifications under Guest contexts.
 * @author            : ABHISHEIK S R
 * @group             : Core Security
 * @last modified on  : 05-25-2026
 **/
public without sharing class OTPEmailService {

    private static final String STATUS_SENT             = 'Sent';
    private static final String TEMPLATE_DEVELOPER_NAME = 'Branded_OTP_Template';

    public static void sendOTPEmail(String otpRecordId, String recipientEmail, String otpCode) {

        // ── 1. Fetch Email Template (list-safe, no QueryException trap) ──
        List<EmailTemplate> tmplList = [
            SELECT Id, Subject, HtmlValue, Body
            FROM   EmailTemplate
            WHERE  DeveloperName = :TEMPLATE_DEVELOPER_NAME
            LIMIT  1
        ];

        if (tmplList.isEmpty()) {
            throw new CalloutException(
                '[OTPEmailService] Email template not found: ' + TEMPLATE_DEVELOPER_NAME
            );
        }

        EmailTemplate template = tmplList[0];

        // ── 2. Fetch Org-Wide Email Address ──────────────────────────────
        List<OrgWideEmailAddress> oweList = [
            SELECT Id, Address
            FROM   OrgWideEmailAddress
            LIMIT  1
        ];

        if (oweList.isEmpty()) {
            throw new CalloutException(
                '[OTPEmailService] No Org-Wide Email Address configured in org.'
            );
        }

        OrgWideEmailAddress orgWideAddress = oweList[0];
        System.debug('### OTPEmailService | OWE: ' + orgWideAddress.Address
                   + ' | Recipient: '              + recipientEmail
                   + ' | RecordId: '               + otpRecordId);

        // ── 3. Build email ───────────────────────────────────────────────
        String htmlBody = String.isNotBlank(template.HtmlValue)
            ? template.HtmlValue.replace('{!OTP_Code}', otpCode)
            : '';

        String textBody = String.isNotBlank(template.Body)
            ? template.Body.replace('{!OTP_Code}', otpCode)
            : '';

        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ recipientEmail });
        mail.setOrgWideEmailAddressId(orgWideAddress.Id);
        mail.setSubject(template.Subject);
        mail.setHtmlBody(htmlBody);
        mail.setPlainTextBody(textBody);
        mail.setUseSignature(false);
        mail.setSaveAsActivity(false);

        // ── 4. Send ──────────────────────────────────────────────────────
        Messaging.SendEmailResult[] results = Messaging.sendEmail(
            new List<Messaging.SingleEmailMessage>{ mail }
        );

        if (results[0].isSuccess()) {
            // ── 5. Update OTP record status ──────────────────────────────
            updateOTPStatusToSent(otpRecordId);

        } else {
            String emailError = results[0].getErrors()[0].getMessage();
            throw new CalloutException(
                '[OTPEmailService] Email send rejected: ' + emailError
            );
        }
    }

    private static void updateOTPStatusToSent(String otpRecordId) {
        update new OTP_Verification__c(
            Id        = (Id) otpRecordId,
            Status__c = STATUS_SENT
        );
    }
}