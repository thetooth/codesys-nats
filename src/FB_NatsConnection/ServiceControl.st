METHOD PRIVATE ServiceControl
VAR
    index : DINT;
END_VAR
// IMPLEMENTATION
IF pongDebt > 0 THEN
    IF QueueText('PONG$R$N', TRUE) THEN pongDebt := pongDebt - 1; END_IF;
END_IF;
IF state <> 4 THEN RETURN; END_IF;

heartbeat(IN := NOT awaitingPong, PT := heartbeatInterval);
pongTimer(IN := awaitingPong, PT := heartbeatTimeout);
IF pongTimer.Q THEN
    Disconnect(E_NatsError.Timeout);
    RETURN;
END_IF;
IF heartbeat.Q THEN
    IF QueueText('PING$R$N', TRUE) THEN
        awaitingPong := TRUE;
        heartbeat(IN := FALSE);
    END_IF;
END_IF;
FOR index := 1 TO 8 DO
    IF (slots[index].sid <> 0) AND slots[index].closing THEN
        IF QueueText(Standard.CONCAT(Standard.CONCAT('UNSUB ', UDINT_TO_STRING(slots[index].sid)), '$R$N'), TRUE) THEN
            slots[index].sid := 0;
        END_IF;
    END_IF;
END_FOR;
