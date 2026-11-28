METHOD HexQuad : DINT
VAR
    index : DINT;
    ch : BYTE;
    digit : DINT;
END_VAR
// IMPLEMENTATION
HexQuad := -1;
IF endOffset - cursor < 4 THEN RETURN; END_IF;
HexQuad := 0;
FOR index := 1 TO 4 DO
    ch := document^.bytes[cursor];
    CASE ch OF
        48..57: digit := BYTE_TO_DINT(ch) - 48;
        65..70: digit := BYTE_TO_DINT(ch) - 55;
        97..102: digit := BYTE_TO_DINT(ch) - 87;
    ELSE
        HexQuad := -1;
        RETURN;
    END_CASE;
    HexQuad := HexQuad * 16 + digit;
    cursor := cursor + 1;
END_FOR;
