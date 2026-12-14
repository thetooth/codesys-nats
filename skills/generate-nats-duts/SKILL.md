---
name: generate-nats-duts
description: Generate typed CODESYS NATS codecs and publish, subscription, and request blocks from a user's project DUT declarations, with PLCopen XML and CODESYS 4 source output. Use when asked to generate or regenerate NATS blocks from project structures or enums.
---

# Generate NATS DUT blocks

Use this repository's `tooling/generate_dut.py` with Python 3.9 or later. Locate the repository from this skill's location (three directories above this folder), rather than assuming the user's project is the current directory. Read its README's generation section and the generator's `--help` for current options.

## Find the input declarations

Inspect the project path supplied by the user. CODESYS 4 file-based projects contain textual `.struct` and `.enum` DUT files; `.st` exports may also contain declarations. Select the send type (publish and outgoing requests) and receive type (subscription and request replies), the generated block suffix, and the destination from the request or existing generated configuration. Receive defaults to send. If the intended payload types are ambiguous, ask for that selection after inspecting the available types.

Collect the selected types and every transitively referenced structure or enum, including array element types. Pass each declaration only once; DUT names are resolved case-insensitively and duplicate definitions are rejected. Exclude generated `Library` copies when the original project declarations are available.

Inputs must contain only complete `TYPE ... END_TYPE` structure or enum declarations, comments, and attributes. Pass suitable files directly. For mixed text or PLCopen XML, extract only the selected declarations and their dependencies into UTF-8 staging files, preserving field names, bounds, enum values, and generator attributes. Do not pass XML or whole POUs as declaration text. For a binary `.project` or `.library` with no readable DUT sources, use available CODESYS export capabilities or ask for text/PLCopen XML exports; the generator cannot read the binary container.

Supported payload fields are `BOOL`, IEC signed/unsigned integers and bit strings, `REAL`, `LREAL`, `STRING`, nested structures/enums, and arrays with literal fixed bounds (up to three dimensions per ARRAY). Enums accept CODESYS parenthesized syntax or `ENUM ... END_ENUM`. Aliases, recursive types, `TIME`, `WSTRING`, pointers, references, and variable or symbolic array bounds are not supported payload types. Report unsupported declarations without silently changing the user's schema. Preserve `{attribute 'optional'}` in generator inputs; see the README for its receive semantics. Generated DUT declarations consume this metadata.

## Generate the artifacts

Run the existing generator instead of hand-writing codecs. For example, from the repository root:

```powershell
python tooling/generate_dut.py "path/to/Telemetry.struct" "path/to/Command.struct" --send Telemetry --receive Command --name Machine --output "path/to/generated/Machine.xml"
```

Add all required dependency files as positional inputs. `--name` must be an IEC identifier and names the three blocks `Publish_Machine`, `Subscription_Machine`, and `Request_Machine`. Keep the default namespace `Nats` unless the project's library reference uses another namespace; then pass `--namespace` accordingly.

The command always writes both the requested XML and a sibling `Library/` directory containing `.struct`, `.enum`, `.fn.st`, and `.fb.st` files. Choose a dedicated output directory outside the source DUT directories so generation cannot overwrite original project declarations. Inspect existing output before regenerating: expected generated files are overwritten, while obsolete files are not removed. Identify stale files and naming collisions, and preserve unrelated or hand-edited content. Multiple generated sets sharing a DUT can share its codec POUs.

For CODESYS V3.5, omit `--include-duts` when importing into the application that already declares the DUTs; add it for an application that needs those types included in the XML. CODESYS 4 source output always includes the selected DUTs and dependencies regardless of this flag. Explain which files to copy when the target already has the DUTs so they are not declared twice.

Generate files as requested; importing into an IDE, modifying a live application, downloading, or starting a PLC is a separate task.

## Verify and hand off

Check the command succeeded, parse the XML, and verify that it contains the three named blocks and codecs for the selected types/dependencies. Confirm the sibling `Library` source files exist and that XML DUT inclusion matches the chosen flag. If generation fails, correct input selection or extraction when possible; report unsupported schema features rather than claiming success. Do not claim CODESYS compilation unless it was actually performed.

Report the source DUTs, send/receive mapping, exact generation command, output paths, and any unsupported types or remaining import steps. For V3.5, select the destination application and use **Project > Import PLCopenXML**. For CODESYS 4, copy the generated source files into the application's `Application.iecapp^` directory as described in the README, avoiding duplicate DUTs/codecs. The application needs the Nats library reference. Remind the user to regenerate after changing declarations.
