METHOD GetUnsigned : BOOL
VAR_INPUT
    ceiling : ULINT;
END_VAR
VAR_IN_OUT
    value : ULINT;
END_VAR
// IMPLEMENTATION
GetUnsigned := FALSE;
IF kind <> 238 THEN RETURN; END_IF;
IF NOT F_NatsUInt(ADR(token), tokenLength, ceiling, value) THEN RETURN; END_IF;
Next();
GetUnsigned := TRUE;
