METHOD PutReal
VAR_INPUT
    value : LREAL;
END_VAR
VAR
    format : STRING(8) := '%.16e';
    converted : STRING(40);
    count : DINT;
END_VAR
// IMPLEMENTATION
IF NOT ok THEN RETURN; END_IF;
IF NOT ((value >= -1.7976931348623157E308) AND (value <= 1.7976931348623157E308)) THEN
    ok := FALSE;
    RETURN;
END_IF;
Stu.StuSprintf(ADR(format), ADR(value), __SYSTEM.TYPE_CLASS.TYPE_LREAL,
               ADR(converted), SIZEOF(converted));
count := F_NatsLength(ADR(converted), SIZEOF(converted));
IF (count = 0) OR (count = SIZEOF(converted)) THEN
    ok := FALSE;
    RETURN;
END_IF;
Raw(converted);
