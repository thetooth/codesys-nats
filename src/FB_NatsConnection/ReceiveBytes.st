METHOD PRIVATE ReceiveBytes
VAR
    count : __XINT;
    index : DINT;
    ch : BYTE;
END_VAR
// IMPLEMENTATION
result := 0;
count := SysSocket.SysSockRecv(socket, ADR(inputBytes), SIZEOF(inputBytes), 0, ADR(result));
IF count <= 0 THEN
    IF result <> 16#206 THEN
        socketError := result;
        Disconnect(E_NatsError.SocketError);
    END_IF;
    RETURN;
END_IF;
FOR index := 0 TO TO_DINT(count) - 1 DO
    ch := inputBytes[index];
    IF frameSid <> 0 THEN
        IF NOT ReceiveFrameByte(ch) THEN Disconnect(E_NatsError.ProtocolError); END_IF;
    ELSIF lineCR THEN
        IF ch = 10 THEN
            HandleLine();
            lineLength := 0;
            lineCR := FALSE;
        ELSE
            Disconnect(E_NatsError.ProtocolError);
        END_IF;
    ELSIF ch = 13 THEN
        lineCR := TRUE;
    ELSIF (ch = 0) OR (ch = 10) OR (lineLength >= 4101) THEN
        Disconnect(E_NatsError.ProtocolError);
    ELSE
        line[lineLength] := ch;
        lineLength := lineLength + 1;
    END_IF;
    IF NOT socketOpen THEN RETURN; END_IF;
END_FOR;
