FUNCTION Write_Telemetry : BOOL
VAR_IN_OUT
    json : Nats.JsonWriter;
    data : Telemetry;
END_VAR
VAR
    index0 : DINT;
END_VAR

json.Put(123);
json.Raw('"machine"');
json.Put(58);
json.Quoted(ADR(data.machine), SIZEOF(data.machine));
json.Put(44);
json.Raw('"running"');
json.Put(58);
IF data.running THEN json.Raw('true'); ELSE json.Raw('false'); END_IF;
json.Put(44);
json.Raw('"speed"');
json.Put(58);
json.PutReal(REAL_TO_LREAL(data.speed));
json.Put(44);
json.Raw('"counters"');
json.Put(58);
json.Put(91);
FOR index0 := 1 TO 2 DO
    IF index0 <> 1 THEN
        json.Put(44);
    END_IF;
    json.Raw(ULINT_TO_STRING(TO_ULINT(data.counters[index0])));
    IF NOT json.ok THEN EXIT; END_IF;
END_FOR;
json.Put(93);
json.Put(125);
Write_Telemetry := json.ok;
END_FUNCTION
