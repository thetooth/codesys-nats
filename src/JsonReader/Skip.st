METHOD Skip : BOOL
VAR
    states : ARRAY [0..31] OF BYTE;
    depth : DINT;
    takeValue : BOOL;
END_VAR
// IMPLEMENTATION
Skip := FALSE;
depth := 0;
takeValue := TRUE;
REPEAT
    IF takeValue THEN
        CASE kind OF
            91, 123:
                IF depth = 32 THEN RETURN; END_IF;
                IF kind = 91 THEN states[depth] := 1; ELSE states[depth] := 4; END_IF;
                depth := depth + 1;
            102, 110, 115, 116, 238:
                // A scalar is complete after this token.
        ELSE
            RETURN;
        END_CASE;
        Next();
        takeValue := FALSE;
    ELSE
        CASE states[depth - 1] OF
            1, 2: // Array: first value or required value after comma
                IF (kind = 93) AND (states[depth - 1] = 1) THEN
                    depth := depth - 1;
                    Next();
                ELSE
                    states[depth - 1] := 3;
                    takeValue := TRUE;
                END_IF;
            3:
                CASE kind OF
                    44: states[depth - 1] := 2;
                    93: depth := depth - 1;
                ELSE RETURN;
                END_CASE;
                Next();
            4, 5: // Object: first key or required key after comma
                IF (kind = 125) AND (states[depth - 1] = 4) THEN
                    depth := depth - 1;
                    Next();
                ELSE
                    IF kind <> 115 THEN RETURN; END_IF;
                    Next();
                    IF kind <> 58 THEN RETURN; END_IF;
                    Next();
                    states[depth - 1] := 6;
                    takeValue := TRUE;
                END_IF;
            6:
                CASE kind OF
                    44: states[depth - 1] := 5;
                    125: depth := depth - 1;
                ELSE RETURN;
                END_CASE;
                Next();
        END_CASE;
    END_IF;
UNTIL depth = 0
END_REPEAT;
Skip := TRUE;
