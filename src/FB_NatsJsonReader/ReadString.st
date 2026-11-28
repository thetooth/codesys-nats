METHOD ReadString : BOOL
VAR
    data : POINTER TO BYTE;
    ch : BYTE;
    width : DINT;
    index : DINT;
    scalar : DINT;
    low : DINT;
END_VAR
// IMPLEMENTATION
ReadString := FALSE;
data := ADR(token);
WHILE cursor < endOffset DO
    ch := document^.bytes[cursor];
    cursor := cursor + 1;
    IF ch = 34 THEN
        data[tokenLength] := 0;
        ReadString := TRUE;
        RETURN;
    END_IF;
    IF ch < 32 THEN RETURN; END_IF;
    IF ch >= 128 THEN
        width := F_NatsUtf8Width(ADR(document^.bytes[cursor - 1]), endOffset - cursor + 1);
        IF width = 0 THEN RETURN; END_IF;
        FOR index := 0 TO width - 1 DO
            data[tokenLength + index] := document^.bytes[cursor - 1 + index];
        END_FOR;
        tokenLength := tokenLength + width;
        cursor := cursor + width - 1;
    ELSIF ch = 92 THEN
        IF cursor >= endOffset THEN RETURN; END_IF;
        ch := document^.bytes[cursor];
        cursor := cursor + 1;
        CASE ch OF
            34, 47, 92: scalar := BYTE_TO_DINT(ch);
            98: scalar := 8;
            102: scalar := 12;
            110: scalar := 10;
            114: scalar := 13;
            116: scalar := 9;
            117:
                scalar := HexQuad();
                IF scalar < 0 THEN RETURN; END_IF;
                IF (scalar >= 16#D800) AND (scalar <= 16#DBFF) THEN
                    IF endOffset - cursor < 2 THEN RETURN; END_IF;
                    IF (document^.bytes[cursor] <> 92) OR (document^.bytes[cursor + 1] <> 117) THEN RETURN; END_IF;
                    cursor := cursor + 2;
                    low := HexQuad();
                    IF (low < 16#DC00) OR (low > 16#DFFF) THEN RETURN; END_IF;
                    scalar := 16#10000 + (scalar - 16#D800) * 1024 + low - 16#DC00;
                ELSIF (scalar >= 16#DC00) AND (scalar <= 16#DFFF) THEN
                    RETURN;
                END_IF;
        ELSE
            RETURN;
        END_CASE;
        IF scalar < 128 THEN
            data[tokenLength] := DINT_TO_BYTE(scalar);
        ELSIF scalar < 2048 THEN
            data[tokenLength] := DINT_TO_BYTE(192 + scalar / 64);
            tokenLength := tokenLength + 1;
            data[tokenLength] := DINT_TO_BYTE(128 + scalar MOD 64);
        ELSIF scalar < 65536 THEN
            data[tokenLength] := DINT_TO_BYTE(224 + scalar / 4096);
            data[tokenLength + 1] := DINT_TO_BYTE(128 + (scalar / 64) MOD 64);
            tokenLength := tokenLength + 2;
            data[tokenLength] := DINT_TO_BYTE(128 + scalar MOD 64);
        ELSE
            data[tokenLength] := DINT_TO_BYTE(240 + scalar / 262144);
            data[tokenLength + 1] := DINT_TO_BYTE(128 + (scalar / 4096) MOD 64);
            data[tokenLength + 2] := DINT_TO_BYTE(128 + (scalar / 64) MOD 64);
            tokenLength := tokenLength + 3;
            data[tokenLength] := DINT_TO_BYTE(128 + scalar MOD 64);
        END_IF;
        tokenLength := tokenLength + 1;
    ELSE
        data[tokenLength] := ch;
        tokenLength := tokenLength + 1;
    END_IF;
END_WHILE;
