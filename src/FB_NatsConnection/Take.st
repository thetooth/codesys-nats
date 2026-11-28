METHOD Take : BOOL
VAR_INPUT
    sid : UDINT;
    session : UDINT;
END_VAR
VAR_IN_OUT
    message : ST_NatsMessage;
    dropped : UDINT;
END_VAR
VAR
    index : DINT;
END_VAR
// IMPLEMENTATION
Take := FALSE;
IF NOT connected OR (sid = 0) OR (session <> epoch) THEN RETURN; END_IF;
index := FindSlot(sid);
IF index = 0 THEN RETURN; END_IF;
dropped := slots[index].dropped;
IF slots[index].count = 0 THEN RETURN; END_IF;
message := slots[index].messages[slots[index].head];
slots[index].head := (slots[index].head + 1) MOD 2;
slots[index].count := slots[index].count - 1;
Take := TRUE;
