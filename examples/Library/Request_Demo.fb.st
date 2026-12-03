FUNCTION_BLOCK Request_Demo
VAR_INPUT
    execute : BOOL;
    subject : STRING(120);
    timeout : TIME := T#2S;
END_VAR
VAR_IN_OUT
    connection : Nats.Connection;
    data : Telemetry;
END_VAR
VAR_OUTPUT
    busy : BOOL;
    done : BOOL;
    error : Nats.ErrorCode;
    response : Command;
END_VAR
VAR
    previousExecute : BOOL;
    rising : BOOL;
    payload : Nats.Payload;
    writer : Nats.JsonWriter;
    sid : UDINT;
    session : UDINT;
    message : Nats.Message;
    reader : Nats.JsonReader;
    decoded : Command;
    timer : Standard.TON;
    requestTimeout : TIME;
    dropped : UDINT;
END_VAR

rising := execute AND NOT previousExecute;
previousExecute := execute;
done := FALSE;
timer(IN := busy, PT := requestTimeout);
IF busy THEN
    IF NOT connection.connected OR (connection.epoch <> session) THEN
        busy := FALSE;
        error := Nats.ErrorCode.Offline;
    ELSIF connection.Take(sid, session, message, dropped) THEN
        busy := FALSE;
        error := message.error;
        IF error <> Nats.ErrorCode.Ok THEN
            connection.Release(sid, session);
            RETURN;
        END_IF;
        connection.Release(sid, session);
        decoded := response;
        reader.Attach(ADR(message.payload));
        IF NOT Read_Command(reader, decoded) OR (reader.kind <> 0) THEN
            error := Nats.ErrorCode.JsonError;
            RETURN;
        END_IF;
        response := decoded;
        done := TRUE;
        RETURN;
    ELSIF timer.Q THEN
        busy := FALSE;
        error := Nats.ErrorCode.Timeout;
    END_IF;
    IF NOT busy THEN connection.Release(sid, session); END_IF;
    RETURN;
END_IF;
IF NOT rising THEN RETURN; END_IF;
IF timeout <= T#0MS THEN
    error := Nats.ErrorCode.InvalidConfiguration;
    RETURN;
END_IF;
writer.Attach(ADR(payload));
IF NOT Write_Telemetry(writer, data) THEN
    error := Nats.ErrorCode.JsonError;
    RETURN;
END_IF;
error := connection.Request(subject, payload, sid);
IF error = Nats.ErrorCode.Ok THEN
    session := connection.epoch;
    requestTimeout := timeout;
    busy := TRUE;
    timer(IN := TRUE, PT := requestTimeout);
END_IF;
END_FUNCTION_BLOCK
