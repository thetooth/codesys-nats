# NATS Client for CODESYS

Vibe coded NATS client for CODESYS V3.5 and 4. No additional licenses are required. And can be used as a translation layer to a larger MQTT network.

The library uses one cyclic `Nats.Connection` for Core NATS publish, subscribe, and request/reply. The DUT generator creates strongly typed Structured Text blocks from your application structures and imports them through PLCopen XML.

The [alarm manager example](examples/AlarmManager/README.md) is a CODESYS 4 library that publishes periodic snapshots from built-in alarm groups and subscribes to individual alarm acknowledgement commands.

## Install and run the example

### CODESYS 4

1. In the application, open `Libraries.json`. Click `Add library`, then `Library project`. Select the [Nats.fbslib](Nats.fbslib) folder at the repository root and enter the namespace `Nats`.
2. In the project tree, right click the imported library and choose `Resolve Libraries`, this creates the library cache and resolves the missing system libraries.
3. Copy the [Library](examples/Library) folder into your projects application directory (`Application.iecapp^`). These are the generated FBs and DUTs.
4. Put the declaration and implementation from [PLC_PRG.st](examples/PLC_PRG.st) in a cyclic ST program. Set `serverAddress` and `serverPort` to the broker's IPv4 address and port as seen from the PLC. Run the program in a cyclic task.
5. Once `connection.connected` is true, toggle `publishExecute` from false to true to publish `Telemetry` on `plc.demo.telemetry`. Publish the JSON below to `plc.demo.command` to update `lastCommand`. Toggle `requestExecute` to send telemetry on `plc.demo.check`. A service subscribed to that subject can publish an `Command` JSON object to the request's reply subject.

### CODESYS V3.5

1. In CODESYS, install [Nats.compiled-library-v3](dist/Nats.compiled-library-v3) through **Tools → Library Repository**. Add **NATS Client** from **CODESYS NATS Project** in the application's Library Manager. The default namespace is `Nats`.
2. Select the application and use **Project → Import PLCopenXML** to import [NatsDemo.xml](examples/NatsDemo.xml). It includes `Telemetry`, `Command`, the codecs, and all three demo blocks.

   <img src="import.png" alt="Click the Application item in the project tree before importing" width="200"/>
3. Put the declaration and implementation from [PLC_PRG.st](examples/PLC_PRG.st) in a cyclic ST program. Set `serverAddress` and `serverPort` to the broker's IPv4 address and port as seen from the PLC. Run the program in a cyclic task.
4. Once `connection.connected` is true, toggle `publishExecute` from false to true to publish `Telemetry` on `plc.demo.telemetry`. Publish the JSON below to `plc.demo.command` to update `lastCommand`. Toggle `requestExecute` to send telemetry on `plc.demo.check`. A service subscribed to that subject can publish an `Command` JSON object to the request's reply subject.

```json
{"accepted":true,"detail":"Ready"}
```

For a local broker and PLC on the same machine, run `nats-server -a 127.0.0.1 -p 4222`. These CLI calls monitor PLC telemetry, send a command, and run a request responder. Run the monitor and responder in separate terminals.

```powershell
nats sub plc.demo.telemetry --server nats://127.0.0.1:4222
nats pub plc.demo.command '{"accepted":true,"detail":"Ready"}' --server nats://127.0.0.1:4222
nats reply plc.demo.check '{"accepted":true,"detail":"Checked"}' --server nats://127.0.0.1:4222
```

The [CODESYS PLCopen XML import instructions](https://content.helpme-codesys.com/en/CODESYS%20Development%20System/_cds_cmd_import_plcopenxml.html) describe the import dialog. The [NATS request/reply documentation](https://docs.nats.io/concepts/request-reply) describes how responders use the reply subject.

## Generate blocks for your DUTs

Save each relevant structure or enum `TYPE … END_TYPE` declaration to a text file. Supply the declarations for any nested structures and enum fields too. Run the generator with Python 3.9 or later.

```powershell
python tooling/generate_dut.py examples/Telemetry.st examples/Command.st --send Telemetry --receive Command --name Demo --output Demo.xml
```

Import the resulting XML into the application that contains the DUTs. Add `--include-duts` to include the structures and enums in a fresh application. Omit `--receive` to use the same DUT in both directions. Regenerate after changing the DUT declarations. If multiple generated sets use the same DUT, they can share its generated codec POUs.

| Block | Inputs and results |
| --- | --- |
| `Subscription_Demo` | Enable with `subject` and optional `queueGroup`. The receive DUT is available on `data` when `received` is true. `receivedSubject` and `replyTo` belong to that message. `active` means the subscription is queued on the current session. |
| `Publish_Demo` | Pass the send DUT in `data` and pulse `execute`. `done` means the full publish was accepted into the connection's transmit queue. Set optional `replyTo` to attach a reply subject, or use a received message's reply subject as `subject` when sending a response. |
| `Request_Demo` | Pass the send DUT in `data` and pulse `execute`. The block subscribes to a private inbox and waits up to `timeout`. `busy` stays true while waiting. `done` pulses when the receive DUT is available on `response`. |

Call the connection first and each block once per scan in the same task. Pass the same connection instance as `connection := connection` to every call. Assign each PLC a unique `inboxId` such as `assembly-line-2`. Toggle the connection's `enable` input to apply address changes. The connection reconnects automatically while enabled, and enabled subscriptions re-register. In-flight requests finish with `Offline` when their session is lost. A full transmit queue reports `Busy` and a full subscription table reports `NoSlot`. Owners can issue another rising edge when appropriate. On brokers that support headers, a missing responder reports `NoResponders`. A silent responder produces `Timeout`.

The generator always converts STRUCT field names to case-sensitive lower camelCase JSON keys for reading and writing. For example, both `heaterSSR` and `heater_ssr` map to `heaterSsr`. Generation fails if two fields in one STRUCT map to the same key. PLC identifiers and enum values retain their original spelling. Supported fields are `BOOL`, `STRING` (UTF-8 bytes), signed and unsigned integers, IEC bit strings, finite `REAL` and `LREAL`, nested structures, and fixed-bound arrays. Array values appear in IEC index order beginning at the lower bound. Incoming objects require every required field once, accept any field order, and ignore unknown fields. Malformed JSON, incorrect array lengths, overlong fields, and out-of-range values produce `JsonError`. The last decoded DUT remains available after an error. UTF-8 literals in PLC source require the project's UTF-8 STRING setting.

Enums are supported as top-level send/receive DUTs, structure fields, and array elements. Enum values map to case-sensitive JSON strings: `AppCommand.SetTemperature` becomes `"SetTemperature"`. Unknown names, numeric JSON values, and undeclared outgoing enum values produce `JsonError`. Both `ENUM … END_ENUM` and CODESYS parenthesized declarations (`TYPE AppCommand : (Start, Stop, SetTemperature); END_TYPE`) are accepted, including a trailing comma and explicit integer values such as `Start := 10`. Values default to zero and increment from the previous member. An optional integer base type follows the enum, for example `(Start, Stop) USINT`; the default is `INT`. If members share a value, encoding uses the first declared name and decoding accepts either name. With `--include-duts`, the generator writes enums using CODESYS parenthesized syntax.

### Generate with an agent

The repository includes the [generate-nats-duts agent skill](skills/generate-nats-duts/SKILL.md). In Codex, open this repository as your workspace so the skill can be discovered from `skills`, then invoke it with your project path, payload types, and output location:

```text
Use $generate-nats-duts to generate NATS blocks from D:/Projects/Machine.
Send Telemetry, receive Command, name the blocks Machine, and write the
output to D:/Projects/Machine/generated/Machine.xml
```

The agent finds the DUT declarations and their nested dependencies, runs the existing Python generator, and checks the generated XML and CODESYS 4 `Library` sources. Python 3.9 or later is required. For a binary CODESYS project, provide exported DUT declarations or PLCopen XML if the agent cannot export them through CODESYS. Specify whether a V3.5 destination already contains the DUTs so the agent can choose `--include-duts` correctly. Generation writes files; import them using the steps above.

### Optional fields

Mark individual fields with the generator attribute `optional`:

```iecst
TYPE AppCommand :
STRUCT
    Kind : STRING(64);
    {attribute 'optional'}
    Value : REAL;
END_STRUCT
END_TYPE
```

This accepts `{"Kind":"Start"}` as well as `{"Kind":"SetTemperature","Value":22.5}`. `Kind` remains required. An attribute before a declaration with several names applies to all those fields. Optional nested structures and arrays can be omitted as a whole; when supplied, their contents follow their usual validation rules.

Fields are required unless marked optional. An empty object is accepted when every field in its structure is optional.

The `optional` attribute is generator metadata. With `--include-duts`, the generator removes it from imported DUT declarations while using it to build the receive codecs. Keep it in the generator's input file. If you maintain the DUT directly in CODESYS, omit the attribute there to avoid warning C0351; it is only needed in the generator input.

Omitted fields retain their values from the last successfully decoded message (or the output's initial values before the first message). A failed message leaves the output unchanged and cannot contaminate later partial messages. Standalone read functions retain omitted fields in the caller's `data`; callers using them directly should decode into a temporary value and commit only on success. Optional means a key may be absent; `null` is not accepted. Present fields still require valid types and ranges, and duplicate fields are rejected. Publishing always includes every declared field.

## Use without generated DUTs

Install the library as above, then call the methods on `Nats.Connection` directly. No generator or PLCopen XML import is needed. Use the library's `Nats.Payload` and `Nats.Message` types to send and receive bytes; you handle serialization and decoding in your application.

This cyclic ST program publishes a JSON string on a rising edge of `publishExecute` and receives raw messages on `plc.demo.command`. Set the broker address and give each PLC a unique `inboxId`.

```iecst
PROGRAM PLC_PRG
VAR
    connection : Nats.Connection;
    payload : Nats.Payload;
    message : Nats.Message;
    publishEdge : Standard.R_TRIG;
    publishExecute : BOOL;
    subscribeEnable : BOOL := TRUE;
    received : BOOL;
    sid : UDINT;
    session : UDINT;
    dropped : UDINT;
    subscribeError : Nats.ErrorCode;
    publishError : Nats.ErrorCode;
    text : STRING(255) := '{"accepted":true,"detail":"Ready"}';
    source : POINTER TO BYTE;
    index : DINT;
END_VAR

// Call the connection first, once per scan in the same task.
connection(enable := TRUE, address := '127.0.0.1', port := 4222,
           inboxId := 'assembly-line-2');
publishEdge(CLK := publishExecute);
received := FALSE;

// Subscription IDs belong to one connection session only.
IF NOT connection.connected OR (session <> connection.epoch) THEN
    sid := 0;
END_IF;
IF NOT subscribeEnable THEN
    connection.Release(sid := sid, session := session);
    sid := 0;
ELSIF connection.connected THEN
    IF sid = 0 THEN
        subscribeError := connection.Subscribe(
            subject := 'plc.demo.command', queueGroup := '', sid := sid);
        IF subscribeError = Nats.ErrorCode.Ok THEN
            session := connection.epoch;
            dropped := 0;
        END_IF;
    END_IF;
    received := connection.Take(sid := sid, session := session,
                                message := message, dropped := dropped);
END_IF;

IF publishEdge.Q THEN
    payload.length := Standard.LEN(text);
    source := ADR(text);
    FOR index := 0 TO payload.length - 1 DO
        payload.bytes[index] := source[index];
    END_FOR;
    publishError := connection.Publish(subject := 'plc.demo.telemetry',
                                       replyTo := '', payload := payload);
END_IF;
```

`Publish` returns `Ok` when the complete message has entered the transmit queue. Check `publishError` for failures such as `Offline` or `Busy`; pulse `publishExecute` again to retry. Payloads contain up to 4,096 bytes, with the byte count in `length` and no required null terminator. Keep the length within the array bounds when filling a payload. JSON is optional at this level: you can send text or binary data. For hand-written JSON, the library also provides `Nats.JsonWriter` and `Nats.JsonReader`.

When `received` is true, check `message.error` before using `message.payload.bytes[0..message.payload.length - 1]` (an empty payload has length zero). These bytes are not a null-terminated STRING. `message.subject` and `message.replyTo` identify the received message; respond by passing `message.replyTo` as the subject of `Publish`. Monitor `dropped` for mailbox overflow. The example retries subscription registration while connected and registers again after reconnecting. Call `Release(sid, session)` when a subscription is no longer needed.

For request/reply, call `connection.Request(subject, payload, sid)` and, on `Ok`, save `connection.epoch` as the request's session. Poll `Take(sid, session, message, dropped)` each scan for the reply and check `message.error`, including `NoResponders`. Implement your own timeout and detect disconnection or an epoch change while waiting. Call `Release(sid, session)` after a reply, timeout, or cancellation to free the request's local subscription slot; `Request` sets up the private inbox but does not wait for a reply itself.

## Runtime scope and limits

- Core NATS over unauthenticated IPv4 TCP. The target needs the CODESYS SysSocket runtime component. This release uses a single configured broker endpoint.
- Up to 4,096 bytes per JSON payload, capped by the broker's advertised limit for publishing. Subjects and reply subjects are limited to 120 bytes and queue groups to 64 bytes. Subscriptions support `*` and terminal `>` wildcards.
- Eight total subscription slots per connection, including pending requests, with two queued messages per slot. When a mailbox is full, the newest message is dropped and its `dropped` counter increases. Treat Core NATS deliveries as transient.
- Dedicated connection diagnostics are available on `error`, `socketError`, and `serverError`. Callers should observe `error` as well as the successful completion pulses.

The [NATS wire protocol reference](https://docs.nats.io/reference/protocols/client) documents handshake, framing, and heartbeat behavior.

## Build from source

Edit the Structured Text and project metadata in [Nats.fbslib](Nats.fbslib). To build, install the CODESYS 4 CLI and run the following with Python 3.9 or later.

```powershell
python tooling/build.py
```

The script restores the dependencies pinned in `Libraries.lock.json`, checks the library, and writes [dist/Nats.compiled-library-v3](dist/Nats.compiled-library-v3) using the 3.5.19.0 compiler target. Use `--compiler-version` to select a different target. The script looks for `c4-cli` on PATH and in the default Windows installation directory. Use `--cli` to specify another executable. See the [CODESYS library CLI reference](https://content.helpme-codesys.com/en/CODESYS%204/_c4_commandline_c4_cli_library.html).

To compile the demo against the built artifact, run [verify_codesys.py](tooling/verify_codesys.py) with the CODESYS 3 Scripting add-on. It uses Control Win V3 x64 device version 3.5.22.60 by default. Set `NATS_VERIFY_DEVICE_VERSION` to use a different installed version.
