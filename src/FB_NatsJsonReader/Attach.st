METHOD Attach
VAR_INPUT
    source : POINTER TO ST_NatsPayload;
END_VAR
// IMPLEMENTATION
document := source;
cursor := 0;
IF source = 0 THEN
    Next();
    RETURN;
END_IF;
endOffset := source^.length;
IF (endOffset < 0) OR (endOffset > 4096) THEN
    document := 0;
END_IF;
Next();
