FUNCTION_BLOCK JsonReader
VAR_OUTPUT
    kind : BYTE;
    token : STRING(4096);
    tokenLength : DINT;
END_VAR
VAR
    document : POINTER TO Payload;
    cursor : DINT;
    endOffset : DINT;
END_VAR


END_FUNCTION_BLOCK
