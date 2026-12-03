METHOD PRIVATE PubHeader : STRING(255)
VAR_INPUT
    subject : STRING(120);
    replyTo : STRING(120);
    payloadSize : DINT;
END_VAR
// IMPLEMENTATION
PubHeader := Standard.CONCAT('PUB ', subject);
IF replyTo <> '' THEN PubHeader := Standard.CONCAT(Standard.CONCAT(PubHeader, ' '), replyTo); END_IF;
PubHeader := Standard.CONCAT(Standard.CONCAT(Standard.CONCAT(PubHeader, ' '), DINT_TO_STRING(payloadSize)), '$R$N');
