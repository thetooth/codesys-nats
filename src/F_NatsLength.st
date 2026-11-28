FUNCTION F_NatsLength : DINT
VAR_INPUT
    source : POINTER TO BYTE;
    capacity : DINT;
END_VAR
// IMPLEMENTATION
F_NatsLength := 0;
WHILE F_NatsLength < capacity DO
    IF source[F_NatsLength] = 0 THEN
        RETURN;
    END_IF;
    F_NatsLength := F_NatsLength + 1;
END_WHILE;
