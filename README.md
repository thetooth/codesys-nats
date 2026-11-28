# NATS Client for CODESYS V3.5

The library uses one cyclic `Nats.FB_NatsConnection` for Core NATS publish, subscribe, and request/reply. The DUT generator creates strongly typed Structured Text blocks from your application structures and imports them through PLCopen XML.

## Install and run the example

1. In CODESYS, install [Nats.library](dist/Nats.library) through **Tools → Library Repository**. Add **NATS Client** from **CODESYS NATS Project** in the application's Library Manager. The default namespace is `Nats`.
2. Select the application and use **Project → Import PLCopenXML** to import [NatsDemo.xml](examples/NatsDemo.xml). It includes `ST_Telemetry`, `ST_Command`, the codecs, and all three demo blocks.
3. Put the declaration and implementation from [PLC_PRG.st](examples/PLC_PRG.st) in a cyclic ST program. Set `serverAddress` and `serverPort` to the broker's IPv4 address and port as seen from the PLC. Run the program in a cyclic task.
4. Once `connection.connected` is true, toggle `publishExecute` from false to true to publish `ST_Telemetry` on `plc.demo.telemetry`. Publish the JSON below to `plc.demo.command` to update `lastCommand`. Toggle `requestExecute` to send telemetry on `plc.demo.check`. A service subscribed to that subject can publish an `ST_Command` JSON object to the request's reply subject.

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

Save the declaration of each relevant `TYPE … STRUCT … END_STRUCT END_TYPE` to a text file. Supply the declarations for any nested structures too. Run the generator with Python 3.9 or later.

```powershell
python tools/generate_dut.py examples/Telemetry.st examples/Command.st --send ST_Telemetry --receive ST_Command --name Demo --output Demo.xml
```

Import the resulting XML into the application that contains the DUTs. Add `--include-duts` to include the structures in a fresh application. Omit `--receive` to use the same DUT in both directions. Regenerate after changing the structure declarations. If multiple generated sets use the same DUT, they can share its generated codec POUs.

| Block | Inputs and results |
| --- | --- |
| `FB_NatsSubscription_Demo` | Enable with `subject` and optional `queueGroup`. The receive DUT is available on `data` when `received` is true. `receivedSubject` and `replyTo` belong to that message. `active` means the subscription is queued on the current session. |
| `FB_NatsPublish_Demo` | Pass the send DUT in `data` and pulse `execute`. `done` means the full publish was accepted into the connection's transmit queue. Set optional `replyTo` to attach a reply subject, or use a received message's reply subject as `subject` when sending a response. |
| `FB_NatsRequest_Demo` | Pass the send DUT in `data` and pulse `execute`. The block subscribes to a private inbox and waits up to `timeout`. `busy` stays true while waiting. `done` pulses when the receive DUT is available on `response`. |

Call the connection first and each block once per scan in the same task. Pass the same connection instance as `connection := connection` to every call. Assign each PLC a unique `inboxId` such as `assembly-line-2`. Toggle the connection's `enable` input to apply address changes. The connection reconnects automatically while enabled, and enabled subscriptions re-register. In-flight requests finish with `Offline` when their session is lost. A full transmit queue reports `Busy` and a full subscription table reports `NoSlot`. Owners can issue another rising edge when appropriate. On brokers that support headers, a missing responder reports `NoResponders`. A silent responder produces `Timeout`.

DUT fields map by name to case-sensitive JSON object keys. Supported fields are `BOOL`, `STRING` (UTF-8 bytes), signed and unsigned integers, IEC bit strings, finite `REAL` and `LREAL`, nested structures, and fixed-bound arrays. Array values appear in IEC index order beginning at the lower bound. Incoming objects require every declared field once, accept any field order, and ignore unknown fields. Malformed JSON, incorrect array lengths, overlong fields, and out-of-range values produce `JsonError`. The last decoded DUT remains available after an error. UTF-8 literals in PLC source require the project's UTF-8 STRING setting.

## Runtime scope and limits

- Core NATS over unauthenticated IPv4 TCP. The target needs the CODESYS SysSocket runtime component. This release uses a single configured broker endpoint.
- Up to 4,096 bytes per JSON payload, capped by the broker's advertised limit for publishing. Subjects and reply subjects are limited to 120 bytes and queue groups to 64 bytes. Subscriptions support `*` and terminal `>` wildcards.
- Eight total subscription slots per connection, including pending requests, with two queued messages per slot. When a mailbox is full, the newest message is dropped and its `dropped` counter increases. Treat Core NATS deliveries as transient.
- Dedicated connection diagnostics are available on `error`, `socketError`, and `serverError`. Callers should observe `error` as well as the successful completion pulses.

The [NATS wire protocol reference](https://docs.nats.io/reference/protocols/client) documents handshake, framing, and heartbeat behavior.

## Build from source

[dist/Nats.xml](dist/Nats.xml) is the CODESYS-exported source library in PLCopen XML. For a source import, add the `Standard`, `SysSocket`, `SysTypes2 Interfaces`, and `StringUtils` system libraries to the Library Manager. Generate application blocks with `--namespace ""` when importing the core directly into the application.

The editable Structured Text is in [src](src). With the CODESYS Scripting add-on, run [build_codesys.py](tools/build_codesys.py) in the CODESYS IDE or through its `--runscript` command-line option. It checks the library and produces both distribution files. [verify_codesys.py](tools/verify_codesys.py) installs the built library into a temporary repository and builds the imported demo for Control Win V3 x64.

The installed-library example and an XML source-import build for Control Win V3 x86 passed code generation with CODESYS V3.5 SP22 Patch 4. Live PLC-to-broker messaging remains unverified.
