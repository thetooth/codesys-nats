METHOD CopyString : BOOL
VAR_INPUT
    destination : POINTER TO BYTE;
    capacity : DINT;
END_VAR
VAR
    source : POINTER TO BYTE;
    index : DINT;
END_VAR
// IMPLEMENTATION
CopyString := FALSE;
IF (kind <> 115) OR (destination = 0) OR (tokenLength >= capacity) THEN RETURN; END_IF;
source := ADR(token);
FOR index := 0 TO tokenLength - 1 DO
    IF source[index] = 0 THEN RETURN; END_IF;
    destination[index] := source[index];
END_FOR;
destination[tokenLength] := 0;
Next();
CopyString := TRUE;
