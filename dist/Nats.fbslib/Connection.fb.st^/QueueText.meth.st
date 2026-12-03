METHOD PRIVATE QueueText : BOOL
VAR_INPUT
    command : STRING(255);
    control : BOOL;
END_VAR
VAR
    count : DINT;
END_VAR

count := Standard.LEN(command);
QueueText := Reserve(count, control);
IF QueueText THEN AppendBytes(ADR(command), count); END_IF;
END_METHOD
