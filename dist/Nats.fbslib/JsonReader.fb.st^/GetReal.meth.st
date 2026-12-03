METHOD GetReal : BOOL
VAR_INPUT
    maximum : LREAL;
END_VAR
VAR_IN_OUT
    value : LREAL;
END_VAR

GetReal := FALSE;
IF (kind <> 238) OR (tokenLength > 80) THEN RETURN; END_IF;
value := STRING_TO_LREAL(token);
IF NOT ((value >= -maximum) AND (value <= maximum)) THEN RETURN; END_IF;
Next();
GetReal := TRUE;
END_METHOD
