METHOD Publish : ErrorCode
VAR_INPUT
    subject : STRING(120);
    replyTo : STRING(120);
END_VAR
VAR_IN_OUT
    payload : Payload;
END_VAR
VAR
    header : STRING(255);
END_VAR
// IMPLEMENTATION
Publish := ErrorCode.Offline;
IF NOT connected THEN RETURN; END_IF;
Publish := ErrorCode.InvalidSubject;
IF NOT ValidSubject(subject, FALSE) OR ((replyTo <> '') AND NOT ValidSubject(replyTo, FALSE)) THEN RETURN; END_IF;
Publish := ErrorCode.TooLarge;
IF (payload.length < 0) OR (payload.length > MIN(4096, serverMax)) THEN RETURN; END_IF;
header := PubHeader(subject, replyTo, payload.length);
Publish := ErrorCode.Busy;
IF NOT Reserve(Standard.LEN(header) + payload.length + 2, FALSE) THEN RETURN; END_IF;
AppendPublish(header, payload);
Publish := ErrorCode.Ok;
