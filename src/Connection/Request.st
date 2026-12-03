METHOD Request : ErrorCode
VAR_INPUT
    subject : STRING(120);
END_VAR
VAR_IN_OUT
    payload : Payload;
    sid : UDINT;
END_VAR
VAR
    index : DINT;
    inbox : STRING(120);
    sidText : STRING(10);
    subscription : STRING(255);
    header : STRING(255);
END_VAR
// IMPLEMENTATION
Request := ErrorCode.Offline;
IF NOT connected THEN RETURN; END_IF;
Request := ErrorCode.InvalidSubject;
IF NOT ValidSubject(subject, FALSE) THEN RETURN; END_IF;
Request := ErrorCode.TooLarge;
IF (payload.length < 0) OR (payload.length > MIN(4096, serverMax)) THEN RETURN; END_IF;
Request := ErrorCode.NoSlot;
index := FindSlot(0);
IF (index = 0) OR (nextSid = 0) THEN RETURN; END_IF;
sidText := UDINT_TO_STRING(nextSid);
inbox := Standard.CONCAT(Standard.CONCAT(Standard.CONCAT(Standard.CONCAT(inboxBase, '.'), UDINT_TO_STRING(epoch)), '.'), sidText);
subscription := Standard.CONCAT(Standard.CONCAT(Standard.CONCAT('SUB ', inbox), ' '), sidText);
subscription := Standard.CONCAT(Standard.CONCAT(Standard.CONCAT(subscription, '$R$NUNSUB '), sidText), ' 1$R$N');
header := PubHeader(subject, inbox, payload.length);
Request := ErrorCode.Busy;
IF NOT Reserve(Standard.LEN(subscription) + Standard.LEN(header) + payload.length + 2, FALSE) THEN RETURN; END_IF;
AppendBytes(ADR(subscription), Standard.LEN(subscription));
AppendPublish(header, payload);
sid := nextSid;
AssignSlot(index);
Request := ErrorCode.Ok;
