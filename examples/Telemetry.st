TYPE ST_Telemetry :
STRUCT
    machine : STRING(64);
    running : BOOL;
    speed : REAL;
    counters : ARRAY [1..2] OF UDINT;
END_STRUCT
END_TYPE
