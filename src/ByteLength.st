FUNCTION ByteLength : DINT
VAR_INPUT
    source : POINTER TO BYTE;
    capacity : DINT;
END_VAR
// IMPLEMENTATION
ByteLength := 0;
WHILE ByteLength < capacity DO
    IF source[ByteLength] = 0 THEN
        RETURN;
    END_IF;
    ByteLength := ByteLength + 1;
END_WHILE;
