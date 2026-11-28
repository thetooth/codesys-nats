METHOD PRIVATE Disconnect
VAR_INPUT
    reason : E_NatsError;
END_VAR
VAR
    index : DINT;
END_VAR
// IMPLEMENTATION
IF socketOpen THEN SysSocket.SysSockClose(socket); END_IF;
socketOpen := FALSE;
connected := FALSE;
error := reason;
state := 5;
txStart := 0;
txEnd := 0;
lineLength := 0;
lineCR := FALSE;
frameSid := 0;
frameTrailer := 0;
pongDebt := 0;
awaitingPong := FALSE;
heartbeat(IN := FALSE);
pongTimer(IN := FALSE);
FOR index := 1 TO 8 DO
    slots[index].sid := 0;
END_FOR;
