FUNCTION_BLOCK FB_NatsJsonReader
VAR_OUTPUT
    kind : BYTE;
    token : STRING(4096);
    tokenLength : DINT;
END_VAR
VAR
    document : POINTER TO ST_NatsPayload;
    cursor : DINT;
    endOffset : DINT;
END_VAR
// IMPLEMENTATION
