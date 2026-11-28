METHOD Publish : E_NatsError
VAR_INPUT
    subject : STRING(120);
    replyTo : STRING(120);
END_VAR
VAR_IN_OUT
    payload : ST_NatsPayload;
END_VAR
VAR
    header : STRING(255);
END_VAR
// IMPLEMENTATION
Publish := E_NatsError.Offline;
IF NOT connected THEN RETURN; END_IF;
Publish := E_NatsError.InvalidSubject;
IF NOT F_NatsSubject(subject, FALSE) OR ((replyTo <> '') AND NOT F_NatsSubject(replyTo, FALSE)) THEN RETURN; END_IF;
Publish := E_NatsError.TooLarge;
IF (payload.length < 0) OR (payload.length > MIN(4096, serverMax)) THEN RETURN; END_IF;
header := PubHeader(subject, replyTo, payload.length);
Publish := E_NatsError.Busy;
IF NOT Reserve(Standard.LEN(header) + payload.length + 2, FALSE) THEN RETURN; END_IF;
AppendPublish(header, payload);
Publish := E_NatsError.Ok;
