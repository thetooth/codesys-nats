METHOD PRIVATE AppendPublish
VAR_INPUT
    header : STRING(255);
END_VAR
VAR_IN_OUT
    payload : ST_NatsPayload;
END_VAR
VAR
    trailer : STRING(2) := '$R$N';
END_VAR
// IMPLEMENTATION
AppendBytes(ADR(header), Standard.LEN(header));
AppendBytes(ADR(payload.bytes), payload.length);
AppendBytes(ADR(trailer), 2);
