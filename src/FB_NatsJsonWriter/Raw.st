METHOD Raw
VAR_INPUT
    token : STRING(122);
END_VAR
VAR
    data : POINTER TO BYTE;
    index : DINT;
END_VAR
// IMPLEMENTATION
data := ADR(token);
FOR index := 0 TO Standard.LEN(token) - 1 DO
    Put(data[index]);
END_FOR;
