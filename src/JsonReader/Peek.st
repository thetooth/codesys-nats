METHOD Peek : BYTE
// IMPLEMENTATION
Peek := 0;
IF cursor < endOffset THEN Peek := document^.bytes[cursor]; END_IF;
