TYPE Message :
STRUCT
    subject : STRING(120);
    replyTo : STRING(120);
    error : ErrorCode;
    payload : Payload;
END_STRUCT
END_TYPE
