METHOD Quoted
VAR_INPUT
    source : POINTER TO BYTE;
    capacity : DINT;
END_VAR
VAR
    digits : STRING(16) := '0123456789abcdef';
    hex : POINTER TO BYTE;
    length : DINT;
    index : DINT;
    width : DINT;
    offset : DINT;
    ch : BYTE;
END_VAR
// IMPLEMENTATION
IF NOT ok THEN RETURN; END_IF;
length := F_NatsLength(source, capacity);
IF length = capacity THEN
    ok := FALSE;
    RETURN;
END_IF;
hex := ADR(digits);
Put(34);
index := 0;
WHILE ok AND (index < length) DO
    ch := source[index];
    IF (ch = 34) OR (ch = 92) THEN
        Put(92);
        Put(ch);
        index := index + 1;
    ELSIF ch < 32 THEN
        Raw('\u00');
        Put(hex[BYTE_TO_DINT(ch) / 16]);
        Put(hex[BYTE_TO_DINT(ch) MOD 16]);
        index := index + 1;
    ELSE
        width := F_NatsUtf8Width(source + index, length - index);
        IF width = 0 THEN
            ok := FALSE;
            RETURN;
        END_IF;
        FOR offset := 0 TO width - 1 DO
            Put(source[index + offset]);
        END_FOR;
        index := index + width;
    END_IF;
END_WHILE;
Put(34);
