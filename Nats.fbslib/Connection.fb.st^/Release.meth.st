METHOD Release
VAR_INPUT
    sid : UDINT;
    session : UDINT;
END_VAR
VAR
    index : DINT;
END_VAR

IF NOT connected OR (sid = 0) OR (session <> epoch) THEN RETURN; END_IF;
index := FindSlot(sid);
IF index <> 0 THEN slots[index].closing := TRUE; END_IF;
END_METHOD
