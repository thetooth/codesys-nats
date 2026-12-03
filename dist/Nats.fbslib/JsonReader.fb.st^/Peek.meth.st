METHOD Peek : BYTE

Peek := 0;
IF cursor < endOffset THEN Peek := document^.bytes[cursor]; END_IF;
END_METHOD
