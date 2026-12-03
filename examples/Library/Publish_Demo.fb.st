FUNCTION_BLOCK Publish_Demo
VAR_INPUT
    execute : BOOL;
    subject : STRING(120);
    replyTo : STRING(120);
END_VAR
VAR_IN_OUT
    connection : Nats.Connection;
    data : Telemetry;
END_VAR
VAR_OUTPUT
    done : BOOL;
    error : Nats.ErrorCode;
END_VAR
VAR
    previousExecute : BOOL;
    rising : BOOL;
    payload : Nats.Payload;
    writer : Nats.JsonWriter;
END_VAR

rising := execute AND NOT previousExecute;
previousExecute := execute;
done := FALSE;
IF NOT rising THEN RETURN; END_IF;
writer.Attach(ADR(payload));
IF NOT Write_Telemetry(writer, data) THEN
    error := Nats.ErrorCode.JsonError;
    RETURN;
END_IF;
error := connection.Publish(subject, replyTo, payload);
done := error = Nats.ErrorCode.Ok;
END_FUNCTION_BLOCK
