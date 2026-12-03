TYPE Slot :
STRUCT
    sid : UDINT;
    closing : BOOL;
    head : DINT;
    count : DINT;
    dropped : UDINT;
    messages : ARRAY [0..1] OF Message;
END_STRUCT
END_TYPE
