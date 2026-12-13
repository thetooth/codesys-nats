METHOD Put
VAR_INPUT
    ch : BYTE;
END_VAR

IF NOT ok THEN RETURN; END_IF;
IF document^.length >= 4096 THEN
    ok := FALSE;
    RETURN;
END_IF;
document^.bytes[document^.length] := ch;
document^.length := document^.length + 1;
END_METHOD
