FUNCTION Read_Command : BOOL
VAR_IN_OUT
    json : Nats.JsonReader;
    data : Command;
END_VAR
VAR
    selected0 : DINT;
    seen1 : BOOL;
    seen2 : BOOL;
END_VAR

Read_Command := FALSE;
IF json.kind <> 123 THEN RETURN; END_IF;
json.Next();
WHILE json.kind = 115 DO
    selected0 := 0;
    IF json.KeyEquals('accepted') THEN selected0 := 1;
    ELSIF json.KeyEquals('detail') THEN selected0 := 2;
    END_IF;
    json.Next();
    IF json.kind <> 58 THEN RETURN; END_IF;
    json.Next();
    CASE selected0 OF
        1:
            IF seen1 THEN RETURN; END_IF;
            seen1 := TRUE;
            IF (json.kind <> 102) AND (json.kind <> 116) THEN RETURN; END_IF;
            data.accepted := json.kind = 116;
            json.Next();
        2:
            IF seen2 THEN RETURN; END_IF;
            seen2 := TRUE;
            IF NOT json.CopyString(ADR(data.detail), SIZEOF(data.detail)) THEN RETURN; END_IF;
    ELSE
        IF NOT json.Skip() THEN RETURN; END_IF;
    END_CASE;
    IF json.kind <> 44 THEN EXIT; END_IF;
    json.Next();
    IF json.kind <> 115 THEN RETURN; END_IF;
END_WHILE;
IF json.kind <> 125 THEN RETURN; END_IF;
json.Next();
Read_Command := seen1 AND seen2;
END_FUNCTION
