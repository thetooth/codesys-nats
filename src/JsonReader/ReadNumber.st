METHOD ReadNumber : BOOL
VAR
    ch : BYTE;
END_VAR
// IMPLEMENTATION
ReadNumber := FALSE;
IF Peek() = 45 THEN cursor := cursor + 1; END_IF;
IF Peek() = 48 THEN
    cursor := cursor + 1;
ELSIF NOT Digits() THEN
    RETURN;
END_IF;
IF Peek() = 46 THEN
    cursor := cursor + 1;
    IF NOT Digits() THEN RETURN; END_IF;
END_IF;
ch := Peek();
IF (ch = 69) OR (ch = 101) THEN
    cursor := cursor + 1;
    ch := Peek();
    IF (ch = 43) OR (ch = 45) THEN cursor := cursor + 1; END_IF;
    IF NOT Digits() THEN RETURN; END_IF;
END_IF;
ReadNumber := TRUE;
