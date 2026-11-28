FUNCTION F_NatsUtf8Width : DINT
VAR_INPUT
    data : POINTER TO BYTE;
    remaining : DINT;
END_VAR
VAR
    width : DINT;
    first : BYTE;
    second : BYTE;
    index : DINT;
END_VAR
// IMPLEMENTATION
F_NatsUtf8Width := 0;
IF remaining <= 0 THEN RETURN; END_IF;
first := data[0];
CASE first OF
    0..127: width := 1;
    194..223: width := 2;
    224..239: width := 3;
    240..244: width := 4;
ELSE
    RETURN;
END_CASE;
IF remaining < width THEN RETURN; END_IF;
FOR index := 1 TO width - 1 DO
    IF (data[index] < 128) OR (data[index] > 191) THEN RETURN; END_IF;
END_FOR;
IF width > 1 THEN
    second := data[1];
    IF ((first = 224) AND (second < 160)) OR ((first = 237) AND (second >= 160))
        OR ((first = 240) AND (second < 144)) OR ((first = 244) AND (second >= 144)) THEN RETURN; END_IF;
END_IF;
F_NatsUtf8Width := width;
