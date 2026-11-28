METHOD PRIVATE HandleLine
VAR
    prefix : STRING(5);
    data : POINTER TO BYTE;
    index : DINT;
    count : DINT;
END_VAR
// IMPLEMENTATION
data := ADR(prefix);
count := MIN(lineLength, 5);
FOR index := 0 TO count - 1 DO data[index] := line[index]; END_FOR;
data[count] := 0;
IF prefix = 'INFO ' THEN
    IF NOT HandleInfo() AND socketOpen THEN Disconnect(E_NatsError.ProtocolError); END_IF;
ELSIF (prefix = 'PING') AND (lineLength = 4) THEN
    IF pongDebt = 256 THEN
        Disconnect(E_NatsError.ProtocolError);
    ELSE
        pongDebt := pongDebt + 1;
    END_IF;
ELSIF (prefix = 'PONG') AND (lineLength = 4) THEN
    awaitingPong := FALSE;
    pongTimer(IN := FALSE);
    IF state = 3 THEN
        epoch := epoch + 1;
        IF epoch = 0 THEN epoch := 1; END_IF;
        nextSid := 1;
        connected := TRUE;
        error := E_NatsError.Ok;
        state := 4;
    END_IF;
ELSIF (prefix = '+OK') AND (lineLength = 3) THEN
    RETURN;
ELSIF (prefix = '-ERR ') OR (prefix = '-ERR') THEN
    data := ADR(serverError);
    count := MIN(lineLength, 255);
    FOR index := 0 TO count - 1 DO data[index] := line[index]; END_FOR;
    data[count] := 0;
    Disconnect(E_NatsError.ServerError);
ELSIF (state = 4) AND ((Standard.LEFT(prefix, 4) = 'MSG ') OR (prefix = 'HMSG ')) THEN
    IF NOT BeginFrame(prefix = 'HMSG ') THEN Disconnect(E_NatsError.ProtocolError); END_IF;
ELSE
    Disconnect(E_NatsError.ProtocolError);
END_IF;
