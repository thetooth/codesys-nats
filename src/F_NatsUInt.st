FUNCTION F_NatsUInt : BOOL
VAR_INPUT
    source : POINTER TO BYTE;
    length : DINT;
    ceiling : ULINT;
END_VAR
VAR_IN_OUT
    value : ULINT;
END_VAR
VAR
    index : DINT;
    digit : ULINT;
END_VAR
// IMPLEMENTATION
F_NatsUInt := FALSE;
value := 0;
IF length <= 0 THEN RETURN; END_IF;
FOR index := 0 TO length - 1 DO
    IF (source[index] < 48) OR (source[index] > 57) THEN RETURN; END_IF;
    digit := BYTE_TO_ULINT(source[index] - 48);
    IF digit > ceiling THEN RETURN; END_IF;
    IF value > (ceiling - digit) / 10 THEN RETURN; END_IF;
    value := value * 10 + digit;
END_FOR;
F_NatsUInt := TRUE;
