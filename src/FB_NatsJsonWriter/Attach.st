METHOD Attach
VAR_INPUT
    destination : POINTER TO ST_NatsPayload;
END_VAR
// IMPLEMENTATION
document := destination;
ok := destination <> 0;
IF NOT ok THEN RETURN; END_IF;
document^.length := 0;
