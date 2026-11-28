PROGRAM PLC_PRG
VAR
    connection : Nats.FB_NatsConnection;
    subscription : FB_NatsSubscription_Demo;
    publisher : FB_NatsPublish_Demo;
    request : FB_NatsRequest_Demo;
    telemetry : ST_Telemetry;
    lastCommand : ST_Command;
    publishExecute : BOOL;
    requestExecute : BOOL;
    serverAddress : STRING(15) := '127.0.0.1';
    serverPort : UINT := 4222;
END_VAR
// IMPLEMENTATION
connection(enable := TRUE, address := serverAddress, port := serverPort, inboxId := 'demo-plc');

subscription(enable := TRUE, subject := 'plc.demo.command', connection := connection);
IF subscription.received THEN lastCommand := subscription.data; END_IF;

telemetry.machine := 'Demo PLC';
telemetry.running := TRUE;
telemetry.speed := 42.5;
telemetry.counters[1] := 10;
telemetry.counters[2] := 20;
publisher(execute := publishExecute, subject := 'plc.demo.telemetry',
          connection := connection, data := telemetry);
request(execute := requestExecute, subject := 'plc.demo.check', timeout := T#2S,
        connection := connection, data := telemetry);
IF request.done THEN lastCommand := request.response; END_IF;
