FUNCTION F_NatsSubject : BOOL
VAR_INPUT
    subject : STRING(120);
    wildcards : BOOL;
END_VAR
VAR
    data : POINTER TO BYTE;
    length : DINT;
    index : DINT;
    tokenLength : DINT;
    wildcard : BOOL;
    ch : BYTE;
END_VAR
// IMPLEMENTATION
F_NatsSubject := FALSE;
data := ADR(subject);
length := F_NatsLength(data, 120);
tokenLength := 0;
wildcard := FALSE;
FOR index := 0 TO length - 1 DO
    ch := data[index];
    IF ch = 46 THEN
        IF tokenLength = 0 THEN RETURN; END_IF;
        tokenLength := 0;
        wildcard := FALSE;
    ELSE
        IF (ch <= 32) OR (ch = 127) OR wildcard THEN RETURN; END_IF;
        IF (ch = 42) OR (ch = 62) THEN
            IF NOT wildcards OR (tokenLength <> 0) THEN RETURN; END_IF;
            IF (ch = 62) AND (index <> length - 1) THEN RETURN; END_IF;
            wildcard := TRUE;
        END_IF;
        tokenLength := tokenLength + 1;
    END_IF;
END_FOR;
F_NatsSubject := tokenLength > 0;
