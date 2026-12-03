FUNCTION_BLOCK Subscription_Demo
VAR_INPUT
    enable : BOOL;
    subject : STRING(120);
    queueGroup : STRING(120);
END_VAR
VAR_IN_OUT
    connection : Nats.Connection;
END_VAR
VAR_OUTPUT
    active : BOOL;
    received : BOOL;
    data : Command;
    receivedSubject : STRING(120);
    replyTo : STRING(120);
    dropped : UDINT;
    error : Nats.ErrorCode;
END_VAR
VAR
    sid : UDINT;
    session : UDINT;
    message : Nats.Message;
    reader : Nats.JsonReader;
    decoded : Command;
    boundSubject : STRING(120);
    boundQueue : STRING(120);
    previousDrops : UDINT;
END_VAR

received := FALSE;
error := Nats.ErrorCode.Ok;
IF NOT enable OR (boundSubject <> subject) OR (boundQueue <> queueGroup) THEN
    connection.Release(sid, session);
    sid := 0;
END_IF;
IF NOT connection.connected OR (session <> connection.epoch) THEN sid := 0; END_IF;
active := sid <> 0;
IF NOT enable THEN RETURN; END_IF;
IF NOT active THEN
    dropped := 0;
    error := connection.Subscribe(subject, queueGroup, sid);
    IF error <> Nats.ErrorCode.Ok THEN RETURN; END_IF;
    boundSubject := subject;
    boundQueue := queueGroup;
    session := connection.epoch;
    active := TRUE;
END_IF;
previousDrops := dropped;
IF NOT connection.Take(sid, session, message, dropped) THEN RETURN; END_IF;
IF dropped <> previousDrops THEN error := Nats.ErrorCode.Overflow; END_IF;
IF message.error <> Nats.ErrorCode.Ok THEN
    error := message.error;
    RETURN;
END_IF;
decoded := data;
reader.Attach(ADR(message.payload));
IF NOT Read_Command(reader, decoded) OR (reader.kind <> 0) THEN
    error := Nats.ErrorCode.JsonError;
    RETURN;
END_IF;
data := decoded;
receivedSubject := message.subject;
replyTo := message.replyTo;
received := TRUE;
END_FUNCTION_BLOCK
