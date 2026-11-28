TYPE ST_NatsMessage :
STRUCT
    subject : STRING(120);
    replyTo : STRING(120);
    error : E_NatsError;
    payload : ST_NatsPayload;
END_STRUCT
END_TYPE
