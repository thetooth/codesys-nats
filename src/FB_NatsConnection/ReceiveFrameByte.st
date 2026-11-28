METHOD PRIVATE ReceiveFrameByte : BOOL
VAR_INPUT
    ch : BYTE;
END_VAR
VAR
    data : POINTER TO BYTE;
    index : DINT;
    tail : DINT;
END_VAR
// IMPLEMENTATION
ReceiveFrameByte := TRUE;
IF framePosition < frameTotal THEN
    IF framePosition < frameHeaderBytes THEN
        IF framePosition < 12 THEN
            data := ADR(statusLine);
            data[framePosition] := ch;
            data[framePosition + 1] := 0;
        END_IF;
    ELSIF frame.error = E_NatsError.Ok THEN
        frame.payload.bytes[framePosition - frameHeaderBytes] := ch;
    END_IF;
    framePosition := framePosition + 1;
    RETURN;
END_IF;
IF frameTrailer = 0 THEN
    ReceiveFrameByte := ch = 13;
    frameTrailer := 1;
    RETURN;
END_IF;
IF ch <> 10 THEN
    ReceiveFrameByte := FALSE;
    RETURN;
END_IF;

IF (frameHeaderBytes > 0) AND (statusLine = 'NATS/1.0 503') AND (frameTotal = frameHeaderBytes) THEN
    frame.error := E_NatsError.NoResponders;
END_IF;
FOR index := 1 TO 8 DO
    IF (slots[index].sid = frameSid) AND NOT slots[index].closing THEN
        IF slots[index].count = 2 THEN
            slots[index].dropped := slots[index].dropped + 1;
        ELSE
            tail := (slots[index].head + slots[index].count) MOD 2;
            slots[index].messages[tail] := frame;
            slots[index].count := slots[index].count + 1;
        END_IF;
        EXIT;
    END_IF;
END_FOR;
frameSid := 0;
