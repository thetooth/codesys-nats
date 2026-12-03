METHOD PRIVATE Reserve : BOOL
VAR_INPUT
    count : DINT;
    control : BOOL;
END_VAR
VAR
    freeLimit : DINT;
    remaining : DINT;
    index : DINT;
END_VAR
// IMPLEMENTATION
freeLimit := 16384;
IF NOT control THEN freeLimit := freeLimit - 256; END_IF;
remaining := txEnd - txStart;
Reserve := remaining + count <= freeLimit;
IF NOT Reserve THEN RETURN; END_IF;
IF (txEnd + count > freeLimit) AND (txStart > 0) THEN
    FOR index := 0 TO remaining - 1 DO pending[index] := pending[txStart + index]; END_FOR;
    txEnd := remaining;
    txStart := 0;
END_IF;
