METHOD PRIVATE BeginFrame : BOOL
VAR_INPUT
    hasHeaders : BOOL;
END_VAR
VAR
    words : ARRAY [1..5] OF STRING(120);
    widths : ARRAY [1..5] OF DINT;
    fields : DINT;
    mandatory : DINT;
    cursor : DINT;
    width : DINT;
    data : POINTER TO BYTE;
    number : ULINT;
    sid : UDINT;
END_VAR
// IMPLEMENTATION
BeginFrame := FALSE;
cursor := 4;
mandatory := 3;
IF hasHeaders THEN
    cursor := 5;
    mandatory := 4;
END_IF;
fields := 0;
WHILE cursor < lineLength DO
    WHILE cursor < lineLength DO
        IF (line[cursor] <> 32) AND (line[cursor] <> 9) THEN EXIT; END_IF;
        cursor := cursor + 1;
    END_WHILE;
    IF cursor = lineLength THEN EXIT; END_IF;
    IF fields = 5 THEN RETURN; END_IF;
    fields := fields + 1;
    data := ADR(words[fields]);
    width := 0;
    WHILE cursor < lineLength DO
        IF (line[cursor] = 32) OR (line[cursor] = 9) THEN EXIT; END_IF;
        IF width < 120 THEN data[width] := line[cursor]; END_IF;
        width := width + 1;
        cursor := cursor + 1;
    END_WHILE;
    data[MIN(width, 120)] := 0;
    widths[fields] := width;
END_WHILE;
IF (fields < mandatory) OR (fields > mandatory + 1) THEN RETURN; END_IF;
IF (widths[2] > 10) OR (widths[fields] > 10) THEN RETURN; END_IF;
IF NOT F_NatsUInt(ADR(words[2]), Standard.LEN(words[2]), 4294967295, number) THEN RETURN; END_IF;
IF number = 0 THEN RETURN; END_IF;
sid := ULINT_TO_UDINT(number);
IF NOT F_NatsUInt(ADR(words[fields]), Standard.LEN(words[fields]), 2147483647, number) THEN RETURN; END_IF;
frameTotal := ULINT_TO_DINT(number);
frameHeaderBytes := 0;
IF hasHeaders THEN
    IF widths[fields - 1] > 10 THEN RETURN; END_IF;
    IF NOT F_NatsUInt(ADR(words[fields - 1]), Standard.LEN(words[fields - 1]), DINT_TO_ULINT(frameTotal), number) THEN RETURN; END_IF;
    IF number < 12 THEN RETURN; END_IF;
    frameHeaderBytes := ULINT_TO_DINT(number);
END_IF;
frame.subject := words[1];
frame.replyTo := '';
IF fields > mandatory THEN frame.replyTo := words[3]; END_IF;
frame.payload.length := frameTotal - frameHeaderBytes;
frame.error := E_NatsError.Ok;
IF (frame.payload.length > 4096) OR (widths[1] > 120)
   OR ((fields > mandatory) AND (widths[3] > 120)) THEN
    frame.payload.length := 0;
    frame.error := E_NatsError.TooLarge;
END_IF;
framePosition := 0;
frameTrailer := 0;
frameSid := sid;
BeginFrame := TRUE;
