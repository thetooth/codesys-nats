METHOD Digits : BOOL
VAR
    ch : BYTE;
    start : DINT;
END_VAR

start := cursor;
ch := Peek();
WHILE (ch >= 48) AND (ch <= 57) DO
    cursor := cursor + 1;
    ch := Peek();
END_WHILE;
Digits := cursor > start;
END_METHOD
