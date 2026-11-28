TYPE ST_NatsSlot :
STRUCT
    sid : UDINT;
    closing : BOOL;
    head : DINT;
    count : DINT;
    dropped : UDINT;
    messages : ARRAY [0..1] OF ST_NatsMessage;
END_STRUCT
END_TYPE
