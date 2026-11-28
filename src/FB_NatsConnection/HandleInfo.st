METHOD PRIVATE HandleInfo : BOOL
VAR
    json : FB_NatsJsonReader;
    payload : ST_NatsPayload;
    index : DINT;
    maximum : ULINT;
    clientId : ULINT;
    headers : BOOL;
    tls : BOOL;
    command : STRING(120);
END_VAR
// IMPLEMENTATION
HandleInfo := FALSE;
payload.length := lineLength - 5;
FOR index := 0 TO payload.length - 1 DO payload.bytes[index] := line[index + 5]; END_FOR;
json.Attach(ADR(payload));
IF json.kind <> 123 THEN RETURN; END_IF;
json.Next();
maximum := 0;
clientId := 0;
headers := FALSE;
tls := FALSE;
WHILE json.kind = 115 DO
    IF json.KeyEquals('max_payload') THEN
        json.Next();
        IF json.kind <> 58 THEN RETURN; END_IF;
        json.Next();
        IF NOT json.GetUnsigned(2147483647, maximum) THEN RETURN; END_IF;
    ELSIF json.KeyEquals('client_id') THEN
        json.Next();
        IF json.kind <> 58 THEN RETURN; END_IF;
        json.Next();
        IF NOT json.GetUnsigned(ULINT#18446744073709551615, clientId) THEN RETURN; END_IF;
    ELSIF json.KeyEquals('headers') OR json.KeyEquals('tls_required') THEN
        command := json.token;
        json.Next();
        IF json.kind <> 58 THEN RETURN; END_IF;
        json.Next();
        IF (json.kind <> 102) AND (json.kind <> 116) THEN RETURN; END_IF;
        IF command = 'headers' THEN headers := json.kind = 116; ELSE tls := json.kind = 116; END_IF;
        json.Next();
    ELSE
        json.Next();
        IF json.kind <> 58 THEN RETURN; END_IF;
        json.Next();
        IF NOT json.Skip() THEN RETURN; END_IF;
    END_IF;
    IF json.kind <> 44 THEN EXIT; END_IF;
    json.Next();
    IF json.kind <> 115 THEN RETURN; END_IF;
END_WHILE;
IF json.kind <> 125 THEN RETURN; END_IF;
json.Next();
IF json.kind <> 0 THEN RETURN; END_IF;
IF maximum > 0 THEN serverMax := ULINT_TO_DINT(maximum); END_IF;
IF state = 2 THEN
    IF tls THEN
        Disconnect(E_NatsError.TlsRequired);
        RETURN;
    END_IF;
    IF maximum = 0 THEN RETURN; END_IF;
    inboxBase := Standard.CONCAT(Standard.CONCAT(Standard.CONCAT('_INBOX.', inboxId), '.'), ULINT_TO_STRING(clientId));
    IF headers THEN
        command := 'CONNECT {"verbose":false,"pedantic":true,"protocol":1,"headers":true,"no_responders":true}$R$NPING$R$N';
    ELSE
        command := 'CONNECT {"verbose":false,"pedantic":true,"protocol":1}$R$NPING$R$N';
    END_IF;
    IF NOT QueueText(command, TRUE) THEN RETURN; END_IF;
    state := 3;
END_IF;
HandleInfo := TRUE;
