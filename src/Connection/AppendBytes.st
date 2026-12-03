METHOD PRIVATE AppendBytes
VAR_INPUT
    data : POINTER TO BYTE;
    count : DINT;
END_VAR
VAR
    index : DINT;
END_VAR
// IMPLEMENTATION
FOR index := 0 TO count - 1 DO
    pending[txEnd + index] := data[index];
END_FOR;
txEnd := txEnd + count;
