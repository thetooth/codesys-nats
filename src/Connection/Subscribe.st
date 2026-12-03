METHOD Subscribe : ErrorCode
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
Subscribe := ErrorCode.Offline;
IF NOT connected THEN RETURN; END_IF;
Subscribe := ErrorCode.InvalidSubject;
IF NOT ValidSubject(subject, TRUE) THEN RETURN; END_IF;
IF queueGroup <> '' THEN
    IF NOT ValidSubject(queueGroup, FALSE) OR (Standard.LEN(queueGroup) > 64) THEN RETURN; END_IF;
END_IF;
Subscribe := ErrorCode.NoSlot;
index := FindSlot(0);
IF (index = 0) OR (nextSid = 0) THEN RETURN; END_IF;
command := Standard.CONCAT('SUB ', subject);
IF queueGroup <> '' THEN command := Standard.CONCAT(Standard.CONCAT(command, ' '), queueGroup); END_IF;
command := Standard.CONCAT(Standard.CONCAT(Standard.CONCAT(command, ' '), UDINT_TO_STRING(nextSid)), '$R$N');
Subscribe := ErrorCode.Busy;
IF NOT QueueText(command, FALSE) THEN RETURN; END_IF;
sid := nextSid;
AssignSlot(index);
Subscribe := ErrorCode.Ok;
