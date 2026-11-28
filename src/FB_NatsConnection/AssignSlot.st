METHOD PRIVATE AssignSlot
VAR_INPUT
    index : DINT;
END_VAR
// IMPLEMENTATION
slots[index].sid := nextSid;
slots[index].closing := FALSE;
slots[index].head := 0;
slots[index].count := 0;
slots[index].dropped := 0;
nextSid := nextSid + 1;
