FUNCTION_BLOCK FB_NatsConnection
VAR_INPUT
    enable : BOOL;
    address : STRING(15) := '127.0.0.1';
    port : UINT := 4222;
    inboxId : STRING(48) := 'plc';
    handshakeTimeout : TIME := T#5S;
    retryDelay : TIME := T#2S;
    heartbeatInterval : TIME := T#30S;
    heartbeatTimeout : TIME := T#10S;
END_VAR
VAR_OUTPUT
    connected : BOOL;
    epoch : UDINT;
    error : E_NatsError;
    socketError : UDINT;
    serverError : STRING(255);
END_VAR
VAR
    // 0 stopped, 1 connecting, 2 awaiting INFO, 3 awaiting PONG, 4 online, 5 retry
    state : USINT;
    socket : SysTypes.RTS_IEC_HANDLE;
    socketOpen : BOOL;
    result : SysTypes.RTS_IEC_RESULT;
    reconnect : Standard.TON;
    handshake : Standard.TON;
    heartbeat : Standard.TON;
    pongTimer : Standard.TON;
    awaitingPong : BOOL;
    pongDebt : UINT;
    pending : ARRAY [0..16383] OF BYTE;
    txStart : DINT;
    txEnd : DINT;
    inputBytes : ARRAY [0..2047] OF BYTE;
    line : ARRAY [0..4100] OF BYTE;
    lineLength : DINT;
    lineCR : BOOL;
    frameSid : UDINT;
    frameTotal : DINT;
    framePosition : DINT;
    frameHeaderBytes : DINT;
    frameTrailer : DINT;
    statusLine : STRING(12);
    frame : ST_NatsMessage;
    slots : ARRAY [1..8] OF ST_NatsSlot;
    nextSid : UDINT;
    serverMax : DINT;
    inboxBase : STRING(100);
END_VAR
// IMPLEMENTATION
IF NOT enable THEN
    IF state <> 0 THEN Disconnect(E_NatsError.Ok); END_IF;
    state := 0;
    reconnect(IN := FALSE);
    handshake(IN := FALSE);
    heartbeat(IN := FALSE);
    pongTimer(IN := FALSE);
    RETURN;
END_IF;

reconnect(IN := state = 5, PT := retryDelay);
handshake(IN := (state >= 1) AND (state <= 3), PT := handshakeTimeout);
IF handshake.Q THEN
    Disconnect(E_NatsError.Timeout);
    handshake(IN := FALSE);
    RETURN;
END_IF;

CASE state OF
    0:
        OpenSocket();
    1:
        PollConnect();
    5:
        IF reconnect.Q THEN
            reconnect(IN := FALSE);
            state := 0;
        END_IF;
END_CASE;

IF (state >= 2) AND (state <= 4) THEN
    ReceiveBytes();
END_IF;
IF (state >= 2) AND (state <= 4) THEN
    ServiceControl();
END_IF;
IF (state >= 2) AND (state <= 4) THEN
    SendBytes();
END_IF;
