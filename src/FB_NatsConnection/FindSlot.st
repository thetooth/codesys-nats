METHOD PRIVATE FindSlot : DINT
VAR_INPUT
    sid : UDINT;
END_VAR
VAR
    index : DINT;
END_VAR
// IMPLEMENTATION
FindSlot := 0;
FOR index := 1 TO 8 DO
    IF (slots[index].sid = sid) AND ((sid = 0) OR NOT slots[index].closing) THEN
        FindSlot := index;
        RETURN;
    END_IF;
END_FOR;
