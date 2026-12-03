TYPE Payload :
STRUCT
    length : DINT;
    bytes : ARRAY [0..4095] OF BYTE;
END_STRUCT
END_TYPE
