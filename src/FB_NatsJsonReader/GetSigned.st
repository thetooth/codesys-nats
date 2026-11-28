METHOD GetSigned : BOOL
VAR_INPUT
    minimum : LINT;
    maximum : LINT;
END_VAR
VAR_IN_OUT
    value : LINT;
END_VAR
VAR
    data : POINTER TO BYTE;
    magnitude : ULINT;
    ceiling : ULINT;
END_VAR
// IMPLEMENTATION
GetSigned := FALSE;
IF kind <> 238 THEN RETURN; END_IF;
data := ADR(token);
IF data[0] = 45 THEN
    ceiling := LINT_TO_ULINT(-(minimum + 1)) + ULINT#1;
    IF NOT F_NatsUInt(data + 1, tokenLength - 1, ceiling, magnitude) THEN RETURN; END_IF;
    IF magnitude = 0 THEN
        value := 0;
    ELSE
        value := -ULINT_TO_LINT(magnitude - 1) - 1;
    END_IF;
ELSE
    IF NOT F_NatsUInt(data, tokenLength, LINT_TO_ULINT(maximum), magnitude) THEN RETURN; END_IF;
    value := ULINT_TO_LINT(magnitude);
END_IF;
Next();
GetSigned := TRUE;
