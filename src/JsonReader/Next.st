METHOD Next
VAR
    ch : BYTE;
    literal : STRING(5);
    data : POINTER TO BYTE;
    index : DINT;
    start : DINT;
END_VAR
// IMPLEMENTATION
kind := 255;
tokenLength := 0;
token := '';
IF document = 0 THEN RETURN; END_IF;
WHILE cursor < endOffset DO
    ch := document^.bytes[cursor];
    IF (ch <> 9) AND (ch <> 10) AND (ch <> 13) AND (ch <> 32) THEN EXIT; END_IF;
    cursor := cursor + 1;
END_WHILE;
IF cursor = endOffset THEN
    kind := 0;
    RETURN;
END_IF;

ch := document^.bytes[cursor];
CASE ch OF
    34:
        cursor := cursor + 1;
        IF ReadString() THEN kind := 115; END_IF;
    44, 58, 91, 93, 123, 125:
        cursor := cursor + 1;
        kind := ch;
    102, 110, 116:
        CASE ch OF
            102: literal := 'false';
            110: literal := 'null';
            116: literal := 'true';
        END_CASE;
        data := ADR(literal);
        FOR index := 0 TO Standard.LEN(literal) - 1 DO
            IF cursor >= endOffset THEN RETURN; END_IF;
            IF document^.bytes[cursor] <> data[index] THEN RETURN; END_IF;
            cursor := cursor + 1;
        END_FOR;
        kind := ch;
    45, 48..57:
        start := cursor;
        IF NOT ReadNumber() THEN RETURN; END_IF;
        tokenLength := cursor - start;
        data := ADR(token);
        FOR index := 0 TO tokenLength - 1 DO
            data[index] := document^.bytes[start + index];
        END_FOR;
        data[tokenLength] := 0;
        kind := 238;
END_CASE;
