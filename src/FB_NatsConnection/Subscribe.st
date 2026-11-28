METHOD Subscribe : E_NatsError
VAR_INPUT
    subject : STRING(120);
    queueGroup : STRING(120);
END_VAR
VAR_IN_OUT
    sid : UDINT;
END_VAR
VAR
    command : STRING(255);
    index : DINT;
END_VAR
// IMPLEMENTATION
Subscribe := E_NatsError.Offline;
IF NOT connected THEN RETURN; END_IF;
Subscribe := E_NatsError.InvalidSubject;
IF NOT F_NatsSubject(subject, TRUE) THEN RETURN; END_IF;
IF queueGroup <> '' THEN
    IF NOT F_NatsSubject(queueGroup, FALSE) OR (Standard.LEN(queueGroup) > 64) THEN RETURN; END_IF;
END_IF;
Subscribe := E_NatsError.NoSlot;
index := FindSlot(0);
IF (index = 0) OR (nextSid = 0) THEN RETURN; END_IF;
command := Standard.CONCAT('SUB ', subject);
IF queueGroup <> '' THEN command := Standard.CONCAT(Standard.CONCAT(command, ' '), queueGroup); END_IF;
command := Standard.CONCAT(Standard.CONCAT(Standard.CONCAT(command, ' '), UDINT_TO_STRING(nextSid)), '$R$N');
Subscribe := E_NatsError.Busy;
IF NOT QueueText(command, FALSE) THEN RETURN; END_IF;
sid := nextSid;
AssignSlot(index);
Subscribe := E_NatsError.Ok;
